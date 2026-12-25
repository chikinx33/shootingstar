import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// v15 (user 2026-12-26: "not dot style — dots"): the whole game is drawn on
/// one real [DotScreen.columns]-dot-wide screen and enlarged with hard square
/// dots, like an old handheld.
///
/// Two parts make sure nothing smooth is left:
///  * [DotCanvas] — every widget paints through it. It turns off smoothing,
///    puts text, pictures and shapes on whole dots and drops blurs.
///  * [DotScreen] — lays its child out [width] wide, takes the finished
///    layers as one small picture and lays it over the device screen.
///
/// The app starts with [DotBinding]; tests that want dots use [dotCanvas] in
/// their own binding. Without it widgets paint as Flutter does by default.
abstract final class Dots {
  /// Dots across the screen. Pictures use double dots (135 across), text and
  /// thin lines single ones.
  static const columns = 270;

  /// Logical width every screen is laid out for.
  static const width = 360.0;

  /// Logical size of one dot, and of one picture dot (two by two).
  static const dot = width / columns, cell = dot * 2;

  static double snap(double v) => (v / dot).roundToDouble() * dot;
  static double snapCell(double v) => (v / cell).roundToDouble() * cell;

  /// The biggest dot pictures (a house map); larger images are sheets.
  static const picture = 171.0, tall = 400.0;

  /// How many dots wide and high a [source]-sized dot picture is shown for a
  /// box of [box] dots: whole steps only, up to a third over the box.
  static Size fit(Size source, Size box) {
    final k = math.min(box.width / source.width, box.height / source.height);
    // rooms and maps fill the screen exactly; small icons may lean over
    final long = math.max(source.width, source.height);
    final most =
        k *
        (long >= 100
            ? 1.05
            : long > 27
            ? 1.12
            : 1.34);
    final step = most >= 4 ? (most / 2).floor() * 2 : most.floor();
    return source * math.max(1, step).toDouble();
  }

  static final sharp = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.none;
}

/// The canvas every widget draws on inside the dot screen.
Canvas dotCanvas(Canvas real) => DotCanvas(real);

class DotBinding extends WidgetsFlutterBinding {
  static WidgetsBinding ensureInitialized() {
    if (!_made) {
      _made = true;
      DotBinding();
    }
    return WidgetsBinding.instance;
  }

  static bool _made = false;

  @override
  Canvas createCanvas(ui.PictureRecorder recorder) =>
      dotCanvas(super.createCanvas(recorder));
}

class DotCanvas implements Canvas {
  DotCanvas(this.real);
  final Canvas real;

  /// Debug: lettering whose box was too narrow for it (width, scale, y).
  static final squeezed = <(double, double, double)>[];

  /// Debug: lettering whose glyphs are not whole dots wide (width, y).
  static final offGrid = <(double, double)>[];

  static bool _whole(ui.Paragraph p) {
    for (var i = 0; i < 6; i++) {
      final glyph = p.getGlyphInfoAt(i);
      if (glyph == null) break;
      final w = glyph.graphemeClusterLayoutBounds.width / Dots.dot;
      if ((w - w.round()).abs() > .02) return false;
    }
    return true;
  }

  static final _sizes = Float64List(16);

  /// Where local (0,0) lies and how much is scaled, or null when turned.
  (double x, double y, double sx, double sy)? get _place {
    final m = real.getTransform();
    _sizes.setAll(0, m);
    if (m[1].abs() > 1e-6 || m[4].abs() > 1e-6 || m[0] <= 0 || m[5] <= 0) {
      return null;
    }
    return (m[12], m[13], m[0], m[5]);
  }

  static double _to(double v, double at, double scale) =>
      (Dots.snap(v * scale + at) - at) / scale;

  static Paint _hard(Paint p) {
    if (!p.isAntiAlias &&
        p.maskFilter == null &&
        p.filterQuality == FilterQuality.none) {
      return p;
    }
    return Paint.from(p)
      ..isAntiAlias = false
      ..maskFilter = null
      ..filterQuality = FilterQuality.none;
  }

  /// Line width as whole dots.
  static double _line(double width, double scale) =>
      math.max(1, (width * scale / Dots.dot).round()) * Dots.dot / scale;

  /// [r] with its edges (or, for strokes, the middle of its line) on dots.
  (Rect, Paint) _box(Rect r, Paint paint) {
    final at = _place, p = _hard(paint);
    if (at == null || !r.isFinite) return (r, p);
    final (x, y, sx, sy) = at;
    if (paint.style == PaintingStyle.stroke) {
      final w = _line(paint.strokeWidth, sx), half = paint.strokeWidth / 2;
      final o = r.inflate(half);
      return (
        Rect.fromLTRB(
          _to(o.left, x, sx),
          _to(o.top, y, sy),
          _to(o.right, x, sx),
          _to(o.bottom, y, sy),
        ).deflate(w / 2),
        Paint.from(p)..strokeWidth = w,
      );
    }
    var out = Rect.fromLTRB(
      _to(r.left, x, sx),
      _to(r.top, y, sy),
      _to(r.right, x, sx),
      _to(r.bottom, y, sy),
    );
    // a hairline never disappears
    if (r.width > 0 && out.width <= 0) {
      out = Rect.fromLTWH(out.left, out.top, Dots.dot / sx, out.height);
    }
    if (r.height > 0 && out.height <= 0) {
      out = Rect.fromLTWH(out.left, out.top, out.width, Dots.dot / sy);
    }
    return (out, p);
  }

  // ---------------------------------------------------------------- shapes

  @override
  void drawRect(Rect rect, Paint paint) {
    final (r, p) = _box(rect, paint);
    real.drawRect(r, p);
  }

  /// Rounded corners are cut in steps, never curved: how far each row of a
  /// corner is set in, by the corner's size.
  static const _cuts = [
    <int>[],
    [1],
    [2, 1],
    [3, 1, 1],
    [4, 2, 1, 1],
  ];

  /// The step pattern and step size for a box this big with this rounding.
  static (List<int>, double) _corner(Rect r, double radius) {
    final step = r.shortestSide >= 30 ? Dots.cell : Dots.dot;
    final n = (radius / step * .42).round().clamp(radius > 1 ? 1 : 0, 4);
    return (_cuts[n], step);
  }

  /// [r] with stepped corners as a path; [round] says which corners.
  static Path _stepped(Rect r, RRect round, (List<int>, double) corner) {
    final (cuts, step) = corner;
    final path = Path();
    void side(double cx, double cy, double dx, double dy, bool cut, bool rise) {
      // walks one corner; [rise]: from the vertical edge to the horizontal
      if (!cut || cuts.isEmpty) {
        path.lineTo(cx, cy);
        return;
      }
      final pts = <Offset>[];
      for (var i = cuts.length - 1; i >= 0; i--) {
        final x = cx + dx * cuts[i] * step;
        pts
          ..add(Offset(x, cy + dy * (i + 1) * step))
          ..add(Offset(x, cy + dy * i * step));
      }
      final last = pts.first;
      pts.insert(0, Offset(cx, last.dy));
      for (final p in rise ? pts : pts.reversed) {
        path.lineTo(p.dx, p.dy);
      }
    }

    path.moveTo(r.left, r.center.dy);
    side(r.left, r.top, 1, 1, round.tlRadiusX > 1, true);
    side(r.right, r.top, -1, 1, round.trRadiusX > 1, false);
    side(r.right, r.bottom, -1, -1, round.brRadiusX > 1, true);
    side(r.left, r.bottom, 1, -1, round.blRadiusX > 1, false);
    return path..close();
  }

  static double _radius(RRect r) => math.max(
    math.max(r.tlRadiusX, r.trRadiusX),
    math.max(r.blRadiusX, r.brRadiusX),
  );

  static bool _isDisc(RRect r) =>
      (r.width - r.height).abs() < 2 && _radius(r) >= r.width / 2 - 1.5;

  @override
  void drawRRect(RRect rrect, Paint paint) {
    if (_isDisc(rrect)) return drawOval(rrect.outerRect, paint);
    final (r, p) = _box(rrect.outerRect, paint);
    if (_place == null) return real.drawRRect(rrect, p);
    if (paint.style == PaintingStyle.stroke) {
      final half = p.strokeWidth / 2, outer = r.inflate(half);
      final corner = _corner(outer, _radius(rrect) + half);
      real.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addPath(_stepped(outer, rrect, corner), Offset.zero)
          ..addPath(_stepped(r.deflate(half), rrect, corner), Offset.zero),
        Paint.from(p)..style = PaintingStyle.fill,
      );
      return;
    }
    real.drawPath(_stepped(r, rrect, _corner(r, _radius(rrect))), p);
  }

  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) {
    final (o, p) = _box(outer.outerRect, paint);
    final (i, _) = _box(inner.outerRect, paint);
    if (_place == null) return real.drawDRRect(outer, inner, p);
    if (_isDisc(outer)) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(o)
        ..addOval(i);
      return real.drawPath(path, p);
    }
    final corner = _corner(o, _radius(outer));
    real.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addPath(_stepped(o, outer, corner), Offset.zero)
        ..addPath(_stepped(i, outer, corner), Offset.zero),
      p,
    );
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      drawOval(Rect.fromCircle(center: c, radius: radius), paint);

  @override
  void drawOval(Rect rect, Paint paint) {
    final (r, p) = _box(rect, paint);
    real.drawOval(r, p);
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    final at = _place;
    final p = Paint.from(_hard(paint));
    if (at != null) p.strokeWidth = _line(paint.strokeWidth, at.$3);
    if (at != null && (p1.dx == p2.dx || p1.dy == p2.dy)) {
      // straight lines are boxes: the same whole dots along their length
      drawRect(
        Rect.fromPoints(p1, p2).inflate(p.strokeWidth / 2),
        Paint.from(p)..style = PaintingStyle.fill,
      );
      return;
    }
    real.drawLine(p1, p2, p);
  }

  @override
  void drawPath(Path path, Paint paint) {
    final p = Paint.from(_hard(paint));
    final at = _place;
    if (at != null && paint.style == PaintingStyle.stroke) {
      p.strokeWidth = _line(paint.strokeWidth, at.$3);
    }
    real.drawPath(path, p);
  }

  @override
  void drawShadow(Path path, Color color, double elevation, bool occluder) {}

  // --------------------------------------------------------------- pictures

  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) => drawImageRect(
    image,
    Offset.zero & Size(image.width * 1.0, image.height * 1.0),
    offset & Size(image.width * 1.0, image.height * 1.0),
    paint,
  );

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    final at = _place;
    if (at != null && src.width <= Dots.picture && src.height <= Dots.tall) {
      // a dot picture: never stretched, only shown in whole steps
      final (x, y, sx, sy) = at;
      final want = Dots.fit(
        src.size,
        Size(dst.width * sx / Dots.dot, dst.height * sy / Dots.dot),
      );
      final w = want.width * Dots.dot / sx, h = want.height * Dots.dot / sy;
      real.drawImageRect(
        image,
        src,
        Rect.fromLTWH(
          _to(dst.center.dx - w / 2, x, sx),
          _to(dst.center.dy - h / 2, y, sy),
          w,
          h,
        ),
        _hard(paint),
      );
      return;
    }
    final (r, p) = _box(dst, paint);
    real.drawImageRect(image, src, r, p);
  }

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    final at = _place;
    if (at == null) return real.drawParagraph(paragraph, offset);
    final (x, y, sx, sy) = at;
    final step = math.max(1, sx.round()).toDouble();
    if ((sx - step).abs() > 1e-3 || (sy - step).abs() > 1e-3) {
      // Letters have whole dots only: inside a shrunk or popping box they
      // keep their size round the same centre.
      assert(() {
        if (sx < .95) squeezed.add((paragraph.longestLine, sx, y));
        return true;
      }());
      // a single unbroken line is laid out in an endless box
      final w = paragraph.width.isFinite
          ? paragraph.width
          : paragraph.longestLine;
      final h = paragraph.height;
      final cx = (offset.dx + w / 2) * sx + x;
      final cy = (offset.dy + h / 2) * sy + y;
      real.save();
      real.translate(
        (cx - w * step / 2 - x) / sx,
        (cy - h * step / 2 - y) / sy,
      );
      real.scale(step / sx, step / sy);
      drawParagraph(paragraph, Offset.zero);
      real.restore();
      return;
    }
    assert(() {
      if (!_whole(paragraph))
        offGrid.add((paragraph.longestLine, offset.dy + y));
      return true;
    }());
    final lines = paragraph.computeLineMetrics();
    for (final line in lines) {
      final left = offset.dx + line.left, base = offset.dy + line.baseline;
      final move = Offset(_to(left, x, sx) - left, _to(base, y, sy) - base);
      if (lines.length == 1) {
        real.drawParagraph(paragraph, offset + move);
        return;
      }
      real
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            left - 40,
            base + move.dy - line.ascent - .5,
            left + line.width + 40,
            base + move.dy + line.descent + .5,
          ),
          doAntiAlias: false,
        )
        ..drawParagraph(paragraph, offset + move)
        ..restore();
    }
  }

  // ----------------------------------------------------------------- clips

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) => real.clipRect(rect, clipOp: clipOp, doAntiAlias: false);

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _place == null || _isDisc(rrect)
      ? real.clipRRect(rrect, doAntiAlias: false)
      : real.clipPath(
          _stepped(
            rrect.outerRect,
            rrect,
            _corner(rrect.outerRect, _radius(rrect)),
          ),
          doAntiAlias: false,
        );

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      real.clipPath(path, doAntiAlias: false);

  // ------------------------------------------------------------ as they are

  @override
  void save() => real.save();
  @override
  void restore() => real.restore();
  @override
  void restoreToCount(int count) => real.restoreToCount(count);
  @override
  int getSaveCount() => real.getSaveCount();
  @override
  void saveLayer(Rect? bounds, Paint paint) =>
      real.saveLayer(bounds, _hard(paint));
  @override
  void translate(double dx, double dy) => real.translate(dx, dy);
  @override
  void scale(double sx, [double? sy]) => real.scale(sx, sy);
  @override
  void rotate(double radians) => real.rotate(radians);
  @override
  void skew(double sx, double sy) => real.skew(sx, sy);
  @override
  void transform(Float64List matrix4) => real.transform(matrix4);
  @override
  Float64List getTransform() => real.getTransform();
  @override
  Rect getLocalClipBounds() => real.getLocalClipBounds();
  @override
  Rect getDestinationClipBounds() => real.getDestinationClipBounds();
  @override
  void drawColor(Color color, BlendMode blendMode) =>
      real.drawColor(color, blendMode);
  @override
  void drawPaint(Paint paint) => real.drawPaint(_hard(paint));
  @override
  void drawPicture(ui.Picture picture) => real.drawPicture(picture);
  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) => real.drawArc(rect, startAngle, sweepAngle, useCenter, _hard(paint));
  @override
  void drawPoints(ui.PointMode mode, List<Offset> points, Paint paint) =>
      real.drawPoints(mode, points, _hard(paint));
  @override
  void drawRawPoints(ui.PointMode mode, Float32List points, Paint paint) =>
      real.drawRawPoints(mode, points, _hard(paint));
  @override
  void drawVertices(ui.Vertices vertices, BlendMode blend, Paint paint) =>
      real.drawVertices(vertices, blend, _hard(paint));
  @override
  void drawImageNine(ui.Image image, Rect center, Rect dst, Paint paint) =>
      real.drawImageNine(image, center, dst, _hard(paint));
  @override
  void drawAtlas(
    ui.Image atlas,
    List<ui.RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => real.drawAtlas(
    atlas,
    transforms,
    rects,
    colors,
    blendMode,
    cullRect,
    _hard(paint),
  );
  @override
  void drawRawAtlas(
    ui.Image atlas,
    Float32List transforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => real.drawRawAtlas(
    atlas,
    transforms,
    rects,
    colors,
    blendMode,
    cullRect,
    _hard(paint),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Lays [child] out [Dots.width] wide and shows it in hard square dots.
class DotScreen extends StatelessWidget {
  const DotScreen({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final media = MediaQuery.of(context), k = box.maxWidth / Dots.width;
      return MediaQuery(
        data: media.copyWith(
          size: Size(Dots.width, box.maxHeight / k),
          devicePixelRatio: Dots.columns / Dots.width,
          // letters have one size of dot; bigger text is a bigger font step
          textScaler: TextScaler.noScaling,
          // the phone's bold-text setting would thicken the dots smoothly
          boldText: false,
          padding: media.padding / k,
          viewPadding: media.viewPadding / k,
          viewInsets: media.viewInsets / k,
        ),
        child: _DotScreen(deviceRatio: media.devicePixelRatio, child: child),
      );
    },
  );
}

class _DotScreen extends SingleChildRenderObjectWidget {
  const _DotScreen({required this.deviceRatio, required super.child});
  final double deviceRatio;
  @override
  RenderDotScreen createRenderObject(BuildContext context) =>
      RenderDotScreen(deviceRatio);
  @override
  void updateRenderObject(BuildContext context, RenderDotScreen object) =>
      object.deviceRatio = deviceRatio;
}

class RenderDotScreen extends RenderProxyBox {
  RenderDotScreen(this._deviceRatio);
  double _deviceRatio;
  set deviceRatio(double v) {
    if (v == _deviceRatio) return;
    _deviceRatio = v;
    markNeedsPaint();
  }

  double get _scale => size.width / Dots.width;

  @override
  bool get isRepaintBoundary => true;
  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() {
    size = constraints.biggest;
    child?.layout(BoxConstraints.tight(Size(Dots.width, size.height / _scale)));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: Matrix4.diagonal3Values(_scale, _scale, 1),
        position: position,
        hitTest: (result, at) => child?.hitTest(result, position: at) ?? false,
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.scaleByDouble(_scale, _scale, 1, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || size.isEmpty) return;
    context.pushLayer(
      DotLayer(size: size, offset: offset, deviceRatio: _deviceRatio),
      (context, _) => context.paintChild(child!, Offset.zero),
      Offset.zero,
      childPaintBounds: Offset.zero & Size(Dots.width, size.height / _scale),
    );
  }
}

/// Collects its children's layers into one small picture every frame.
class DotLayer extends ContainerLayer {
  DotLayer({
    required this.size,
    required this.offset,
    required this.deviceRatio,
  });
  final Size size;
  final Offset offset;
  final double deviceRatio;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void applyTransform(Layer? child, Matrix4 transform) {
    final k = size.width / Dots.width;
    transform
      ..translateByDouble(offset.dx, offset.dy, 0, 1)
      ..scaleByDouble(k, k, 1, 1);
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    const w = Dots.columns;
    final dot = size.width / w, h = (size.height / dot).ceil();
    final inner = DotSceneBuilder(ui.SceneBuilder())
      ..pushTransform(
        Matrix4.diagonal3Values(1 / Dots.dot, 1 / Dots.dot, 1).storage,
      );
    addChildrenToScene(inner);
    inner.pop();
    final scene = inner.build();
    final small = scene.toImageSync(w, h);
    scene.dispose();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final whole = Rect.fromLTWH(0, 0, w * 1.0, h * 1.0);
    final to = Rect.fromLTWH(offset.dx, offset.dy, size.width, h * dot);
    final step = dot * deviceRatio;
    if ((step - step.round()).abs() < .02 || step > 5) {
      canvas.drawImageRect(small, whole, to, Dots.sharp);
    } else {
      // Dots that do not fit whole device pixels: enlarge in whole steps
      // first, then fit, so that every dot keeps the same size.
      final k = step.ceil() + 1;
      final r = ui.PictureRecorder();
      final big = whole.width * k, tall = whole.height * k;
      Canvas(
        r,
      ).drawImageRect(small, whole, Rect.fromLTWH(0, 0, big, tall), Dots.sharp);
      final p = r.endRecording();
      final image = p.toImageSync(big.round(), tall.round());
      p.dispose();
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, big, tall),
        to,
        Paint()..filterQuality = FilterQuality.medium,
      );
      image.dispose();
    }
    final picture = recorder.endRecording();
    builder.addPicture(Offset.zero, picture);
    small.dispose();
    picture.dispose();
  }
}

/// Puts moved layers on whole dots, too.
class DotSceneBuilder implements ui.SceneBuilder {
  DotSceneBuilder(this.real);
  final ui.SceneBuilder real;

  @override
  ui.OffsetEngineLayer pushOffset(
    double dx,
    double dy, {
    ui.OffsetEngineLayer? oldLayer,
  }) => real.pushOffset(Dots.snap(dx), Dots.snap(dy), oldLayer: oldLayer);
  @override
  void addPicture(
    Offset offset,
    ui.Picture picture, {
    bool isComplexHint = false,
    bool willChangeHint = false,
  }) => real.addPicture(
    Offset(Dots.snap(offset.dx), Dots.snap(offset.dy)),
    picture,
    isComplexHint: isComplexHint,
    willChangeHint: willChangeHint,
  );
  @override
  ui.TransformEngineLayer pushTransform(
    Float64List matrix4, {
    ui.TransformEngineLayer? oldLayer,
  }) => real.pushTransform(matrix4, oldLayer: oldLayer);
  @override
  ui.ClipRectEngineLayer pushClipRect(
    Rect rect, {
    Clip clipBehavior = Clip.antiAlias,
    ui.ClipRectEngineLayer? oldLayer,
  }) =>
      real.pushClipRect(rect, clipBehavior: Clip.hardEdge, oldLayer: oldLayer);
  @override
  ui.ClipRRectEngineLayer pushClipRRect(
    RRect rrect, {
    Clip clipBehavior = Clip.antiAlias,
    ui.ClipRRectEngineLayer? oldLayer,
  }) => real.pushClipRRect(
    rrect,
    clipBehavior: Clip.hardEdge,
    oldLayer: oldLayer,
  );
  @override
  ui.ClipPathEngineLayer pushClipPath(
    Path path, {
    Clip clipBehavior = Clip.antiAlias,
    ui.ClipPathEngineLayer? oldLayer,
  }) =>
      real.pushClipPath(path, clipBehavior: Clip.hardEdge, oldLayer: oldLayer);
  @override
  ui.OpacityEngineLayer pushOpacity(
    int alpha, {
    Offset? offset = Offset.zero,
    ui.OpacityEngineLayer? oldLayer,
  }) => real.pushOpacity(
    alpha,
    offset: offset ?? Offset.zero,
    oldLayer: oldLayer,
  );
  @override
  ui.ColorFilterEngineLayer pushColorFilter(
    ui.ColorFilter filter, {
    ui.ColorFilterEngineLayer? oldLayer,
  }) => real.pushColorFilter(filter, oldLayer: oldLayer);
  @override
  ui.ImageFilterEngineLayer pushImageFilter(
    ui.ImageFilter filter, {
    Offset offset = Offset.zero,
    ui.ImageFilterEngineLayer? oldLayer,
  }) => real.pushImageFilter(filter, offset: offset, oldLayer: oldLayer);
  @override
  ui.ShaderMaskEngineLayer pushShaderMask(
    ui.Shader shader,
    Rect maskRect,
    BlendMode blendMode, {
    ui.ShaderMaskEngineLayer? oldLayer,
    FilterQuality filterQuality = FilterQuality.low,
  }) => real.pushShaderMask(
    shader,
    maskRect,
    blendMode,
    oldLayer: oldLayer,
    filterQuality: FilterQuality.none,
  );
  @override
  void addRetained(ui.EngineLayer retainedLayer) =>
      real.addRetained(retainedLayer);
  @override
  void pop() => real.pop();
  @override
  ui.Scene build() => real.build();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
