import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pixel_stage.dart';

/// v12.18 (user 2026-11-04: every effect remade as retro pixel art): the
/// game's animated effects, baked by `tools/pixelfx_fx` into one atlas pair.
/// The colour sheet is drawn normally; the light sheet holds the glow and is
/// added with [BlendMode.plus], so it still shows on the bright daytime
/// streets.
///
/// v13.1 (user 2026-12-11: bullets and gems looked like small pictures blown
/// up and broken): the sheets are baked several texels per dot with smooth
/// edges, each clip records the world units one texel covers
/// ([PixelClip.unit]), and they are drawn filtered at any scale.
abstract final class PixelFx {
  /// World units per effect dot (chosen 2026-11-04 from the 2/3/4 scale
  /// mock-up): the design grid effect sizes are counted in.
  static const double dot = 3;
  static const root = 'assets/art/fx_v15/';

  static ui.Image? _color, _light;
  static final _clips = <String, PixelClip>{};
  static Future<void>? _loading;
  static bool get ready => _color != null;

  static Future<void> load() => _loading ??= _load();
  static Future<void> _load() async {
    try {
      final json = jsonDecode(
        await rootBundle.loadString('${root}fx_atlas.json'),
      ) as Map<String, dynamic>;
      final images = await Future.wait([
        _image('${root}fx_color.webp'),
        _image('${root}fx_light.webp'),
      ]);
      for (final MapEntry(:key, :value)
          in (json['effects'] as Map<String, dynamic>).entries) {
        _clips[key] = PixelClip._(value as Map<String, dynamic>);
      }
      _color = images[0];
      _light = images[1];
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  static Future<ui.Image> _image(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  }

  static PixelClip? clip(String name) => _clips[name];
  static bool has(String name) => _clips.containsKey(name);

  /// The eight effect ramps, rim to white-hot core, in step with
  /// `tools/pixelfx_fx/fx/_pal.js`. Any colour the game asks for is drawn in
  /// the ramp whose main step ([3]) is nearest.
  static const ramps = <String, List<Color>>{
    'gold': [
      Color(0xFF3A2406),
      Color(0xFF8A5A0C),
      Color(0xFFD89A1C),
      Color(0xFFFFD84A),
      Color(0xFFFFF09A),
      Color(0xFFFFFFFF),
    ],
    'cyan': [
      Color(0xFF06303A),
      Color(0xFF0E6A80),
      Color(0xFF1EB0CC),
      Color(0xFF5BE9FF),
      Color(0xFFC4F8FF),
      Color(0xFFFFFFFF),
    ],
    'sky': [
      Color(0xFF0C2A4A),
      Color(0xFF2A5F94),
      Color(0xFF5FA2DC),
      Color(0xFF9FE2FF),
      Color(0xFFE0F6FF),
      Color(0xFFFFFFFF),
    ],
    'pink': [
      Color(0xFF2A0618),
      Color(0xFF6E1240),
      Color(0xFFC42A78),
      Color(0xFFFF4FA3),
      Color(0xFFFF9CCC),
      Color(0xFFFFFFFF),
    ],
    'violet': [
      Color(0xFF1C0A36),
      Color(0xFF4A1C88),
      Color(0xFF8A3CE0),
      Color(0xFFB45BFF),
      Color(0xFFE0B4FF),
      Color(0xFFFFFFFF),
    ],
    'orange': [
      Color(0xFF3A1206),
      Color(0xFF8A300C),
      Color(0xFFE0601C),
      Color(0xFFFF8A3D),
      Color(0xFFFFC88A),
      Color(0xFFFFFFFF),
    ],
    'green': [
      Color(0xFF0B2A12),
      Color(0xFF1E6A2A),
      Color(0xFF36A844),
      Color(0xFF7DFF8A),
      Color(0xFFC8FFC4),
      Color(0xFFFFFFFF),
    ],
    'red': [
      Color(0xFF2A0608),
      Color(0xFF7A1018),
      Color(0xFFD42A30),
      Color(0xFFFF5A5A),
      Color(0xFFFFB0A0),
      Color(0xFFFFFFFF),
    ],
  };
  static final _tones = <int, String>{};

  /// The ramp name nearest to [color] (by its main step).
  static String tone(Color color) =>
      _tones[color.toARGB32() | 0xFF000000] ??= _nearest(color);
  static String _nearest(Color c) {
    var best = 'gold';
    var bestD = double.infinity;
    for (final MapEntry(:key, :value) in ramps.entries) {
      final m = value[3];
      final d =
          math.pow(m.r - c.r, 2) * 3 +
          math.pow(m.g - c.g, 2) * 4 +
          math.pow(m.b - c.b, 2) * 2;
      if (d < bestD) (best, bestD) = (key, d.toDouble());
    }
    return best;
  }

  static List<Color> ramp(Color color) => ramps[tone(color)]!;

  /// The baked size nearest to [want] in [sizes].
  static int nearest(List<int> sizes, double want) {
    var best = sizes.first;
    for (final s in sizes) {
      if ((s - want).abs() < (best - want).abs()) best = s;
    }
    return best;
  }

  /// Draws [name] once at [at]. Loops play by [time]; one-shots by
  /// [progress] (0..1) or, without it, by [time] from their start, and draw
  /// nothing once over. [rotation] is radians clockwise from the sheet's up.
  static bool draw(
    Canvas canvas,
    String name,
    Offset at, {
    double time = 0,
    double? progress,
    double rotation = 0,
    double scale = 1,
    double opacity = 1,
  }) {
    final b = PixelBatch()
      ..canvasDots = PixelStage.active ? canvas.getTransform() : null
      ..add(
        name,
        at,
        time: time,
        progress: progress,
        rotation: rotation,
        scale: scale,
        opacity: opacity,
      );
    final drew = b.length > 0;
    b.flush(canvas);
    return drew;
  }
}

/// One effect's frames in the atlas.
class PixelClip {
  PixelClip._(Map<String, dynamic> j)
    : fps = (j['fps'] as num).toDouble(),
      loop = j['loop'] as bool,
      unit = (j['unit'] as num?)?.toDouble() ?? PixelFx.dot,
      w = (j['size'] as List)[0] as int,
      h = (j['size'] as List)[1] as int,
      px = (j['pivot'] as List)[0] as int,
      py = (j['pivot'] as List)[1] as int,
      frames = [
        for (final f in j['frames'] as List)
          Offset(((f as List)[0] as int).toDouble(), (f[1] as int).toDouble()),
      ];
  final double fps;

  /// World units one sheet texel covers.
  final double unit;
  final bool loop;
  final int w, h, px, py;
  final List<Offset> frames;
  double get duration => frames.length / fps;

  /// Frame index at this moment, or -1 when a one-shot is over.
  int frameAt(double time, double? progress) {
    final n = frames.length;
    if (loop) return ((time * fps).floor() % n + n) % n;
    final i = progress != null ? (progress * n).floor() : (time * fps).floor();
    return i < 0 || i >= n ? -1 : i;
  }
}

/// Many effect sprites drawn in two `drawAtlas` calls (colour, then light),
/// so hundreds of bullets stay cheap on the web renderer.
class PixelBatch {
  final _xf = <double>[], _rects = <double>[], _colors = <int>[];
  var _faded = false;

  /// The canvas transform, when effects must sit on whole dots.
  Float64List? canvasDots;
  int get length => _colors.length;

  static final _colorPaint = Paint()..filterQuality = FilterQuality.medium;
  static final _lightPaint = Paint()
    ..filterQuality = FilterQuality.medium
    ..blendMode = BlendMode.plus;

  void add(
    String name,
    Offset at, {
    double time = 0,
    double? progress,
    double rotation = 0,
    double scale = 1,
    double opacity = 1,
  }) {
    if (opacity <= 0 || !PixelFx.ready) return;
    final clip = PixelFx._clips[name];
    if (clip == null) return;
    final i = clip.frameAt(time, progress);
    if (i < 0) return;
    var s = clip.unit * scale;
    final f = clip.frames[i];
    if (PixelStage.active) {
      // one design dot = one screen dot, unless the effect is much resized
      if (scale > .72 && scale < 1.4) s = clip.unit;
      final m = canvasDots;
      s *= m == null
          ? PixelStage.cell / PixelFx.dot
          : 1 / PixelFx.dot / math.sqrt(m[0] * m[0] + m[1] * m[1]);
      if (m != null && m[1] == 0 && m[4] == 0) {
        at = Offset(
          ((at.dx * m[0] + m[12]).roundToDouble() - m[12]) / m[0],
          ((at.dy * m[5] + m[13]).roundToDouble() - m[13]) / m[5],
        );
      }
    }
    final sc = math.cos(rotation) * s, ss = math.sin(rotation) * s;
    // RSTransform with the pivot as anchor
    final tx = at.dx, ty = at.dy;
    _xf.addAll([
      sc,
      ss,
      tx - sc * clip.px + ss * clip.py,
      ty - ss * clip.px - sc * clip.py,
    ]);
    _rects.addAll([f.dx, f.dy, f.dx + clip.w, f.dy + clip.h]);
    final a = (opacity.clamp(0.0, 1.0) * 255).round();
    if (a < 255) _faded = true;
    _colors.add(a << 24 | 0xFFFFFF);
  }

  void flush(Canvas canvas) {
    if (_colors.isEmpty) return;
    final xf = Float32List.fromList(_xf), rects = Float32List.fromList(_rects);
    final colors = _faded ? Int32List.fromList(_colors) : null;
    final quality = PixelStage.active
        ? FilterQuality.none
        : FilterQuality.medium;
    _colorPaint.filterQuality = _lightPaint.filterQuality = quality;
    canvas.drawRawAtlas(
      PixelFx._color!,
      xf,
      rects,
      colors,
      colors == null ? null : BlendMode.modulate,
      null,
      _colorPaint,
    );
    canvas.drawRawAtlas(
      PixelFx._light!,
      xf,
      rects,
      colors,
      colors == null ? null : BlendMode.modulate,
      null,
      _lightPaint,
    );
    _xf.clear();
    _rects.clear();
    _colors.clear();
    _faded = false;
  }
}
