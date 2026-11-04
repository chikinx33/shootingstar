import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'pixel_fx.dart';

/// v12.18: the effects whose size is only known in play — rings, beams,
/// lightning, telegraph lines, area discs, shields — drawn straight onto the
/// same [PixelFx.dot] grid as the baked sheets, in the same eight ramps.
/// Every shape is a set of square dots; see-through parts are dithered with a
/// 4x4 Bayer pattern instead of blended, as the sheets are. Glow is light
/// added cell by cell with [BlendMode.plus], like the sheets' light layer.
abstract final class PixelInk {
  static const double d = PixelFx.dot;
  static const _bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

  /// True where a dot at cell (x, y) shows at [alpha] (0..1).
  static bool keep(int x, int y, double alpha) =>
      alpha >= 1 || alpha * 16 > _bayer[(y & 3) * 4 + (x & 3)] + .5;

  /// A ring [width] dots thick: rim, body and (3+ dots) a hot core.
  static void ring(
    Canvas c,
    Offset at,
    double radius,
    Color color, {
    double width = 1,
    double opacity = 1,
    bool glow = true,
    double dash = 0,
    int? tone,
  }) => arc(
    c,
    at,
    radius,
    0,
    math.pi * 2,
    color,
    width: width,
    opacity: opacity,
    glow: glow,
    dash: dash,
    tone: tone,
  );

  /// Part of a ring from [start] through [sweep] (radians, 0 = right,
  /// clockwise). [dash] > 0 leaves gaps of that many dots between as many.
  static void arc(
    Canvas c,
    Offset at,
    double radius,
    double start,
    double sweep,
    Color color, {
    double width = 1,
    double opacity = 1,
    bool glow = true,
    double dash = 0,
    int? tone,
  }) {
    if (opacity <= 0 || radius <= 0) return;
    final ramp = PixelFx.ramp(color), ink = _Ink();
    final w = math.max(1.0, width), r = radius / d;
    final cx = at.dx / d, cy = at.dy / d;
    final x0 = (cx - r - w).floor(), x1 = (cx + r + w).ceil();
    final y0 = (cy - r - w).floor(), y1 = (cy + r + w).ceil();
    final full = sweep.abs() >= math.pi * 2 - 1e-6;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final dx = x + .5 - cx, dy = y + .5 - cy;
        final e = math.sqrt(dx * dx + dy * dy) - r; // -w/2 .. w/2 is the band
        if (e.abs() > w / 2) continue;
        if (!full || dash > 0) {
          var a = math.atan2(dy, dx) - start;
          if (sweep < 0) a = -a;
          a %= math.pi * 2;
          if (!full && a > sweep.abs()) continue;
          if (dash > 0 && ((a * r) / dash).floor().isOdd) continue;
        }
        if (!keep(x, y, opacity)) continue;
        final u = (e / w + .5); // 0 inner .. 1 outer
        final ink0 = tone != null
            ? ramp[tone]
            : w < 2
            ? ramp[4]
            : u > .78
            ? ramp[1]
            : (w >= 3 && (u - .5).abs() < .2)
            ? ramp[5]
            : ramp[3];
        ink.dot(x, y, ink0);
        if (glow && (x + y) & 1 == 0) ink.light(x, y, ramp[3]);
      }
    }
    ink.flush(c, opacity);
  }

  /// A straight dot line [width] dots wide; [dash] > 0 makes it dashed.
  static void line(
    Canvas c,
    Offset a,
    Offset b,
    Color color, {
    double width = 1,
    double opacity = 1,
    double dash = 0,
    bool glow = false,
    int tone = 4,
  }) {
    if (opacity <= 0) return;
    final ramp = PixelFx.ramp(color), ink = _Ink();
    _stroke(a, b, width, (x, y, u, v, along) {
      if (dash > 0 && (along / dash).floor().isOdd) return;
      if (!keep(x, y, opacity)) return;
      final t = width < 2
          ? ramp[tone]
          : v > .7
          ? ramp[1]
          : v < .3
          ? ramp[5]
          : ramp[3];
      ink.dot(x, y, t);
      if (glow && (x + y) & 1 == 0) ink.light(x, y, ramp[3]);
    });
    ink.flush(c, opacity);
  }

  /// A laser beam [width] world units wide: dark rim, coloured body,
  /// white-hot core, and a glow that shows on daytime streets too.
  static void beam(
    Canvas c,
    Offset from,
    Offset to,
    double width,
    Color color, {
    double opacity = 1,
    double time = 0,
  }) {
    if (opacity <= 0 || width <= 0) return;
    final ramp = PixelFx.ramp(color), ink = _Ink();
    final w = math.max(1.0, width / d);
    final beat = (time * 24).floor();
    _stroke(
      from,
      to,
      w,
      (x, y, u, v, along) {
        if (!keep(x, y, opacity)) return;
        final flick = ((along + beat) / 3).floor().isEven;
        final t = w < 2
            ? ramp[5]
            : v > .78
            ? ramp[flick ? 2 : 1]
            : v < .34
            ? ramp[5]
            : v < .55
            ? ramp[4]
            : ramp[3];
        ink.dot(x, y, t);
        ink.light(x, y, ramp[3]);
      },
      halo: w * .5 + 1,
      onHalo: (x, y) => ink.light(x, y, ramp[2], .5),
    );
    ink.flush(c, opacity);
  }

  /// A jagged bolt from [from] to [to] that re-strikes with [seed].
  static void lightning(
    Canvas c,
    Offset from,
    Offset to,
    double width,
    Color color,
    int seed, {
    double opacity = 1,
  }) {
    final delta = to - from, len = delta.distance;
    if (len < 1 || opacity <= 0) return;
    final rng = math.Random(seed), n = Offset(-delta.dy, delta.dx) / len;
    final steps = math.max(3, (len / 18).round());
    final pts = [from];
    for (var i = 1; i < steps; i++) {
      final jitter = (rng.nextDouble() - .5) * math.min(26, len * .22);
      pts.add(from + delta * (i / steps) + n * jitter);
    }
    pts.add(to);
    final ramp = PixelFx.ramp(color), ink = _Ink();
    final w = width >= 5 ? 2.0 : 1.0;
    for (var i = 1; i < pts.length; i++) {
      _stroke(pts[i - 1], pts[i], w + 1.2, (x, y, u, v, along) {
        if (!keep(x, y, opacity)) return;
        ink.dot(x, y, v < .45 ? ramp[5] : ramp[2]);
        ink.light(x, y, ramp[3]);
      });
    }
    ink.flush(c, opacity);
  }

  /// A filled disc: dithered body at [fill], a solid rim, a bright edge.
  static void disc(
    Canvas c,
    Offset at,
    double radius,
    Color color, {
    double opacity = 1,
    double fill = .45,
    bool rim = true,
    bool core = false,
    double glow = .35,
  }) {
    if (opacity <= 0 || radius <= 0) return;
    final ramp = PixelFx.ramp(color), ink = _Ink();
    final r = radius / d, cx = at.dx / d, cy = at.dy / d;
    for (var y = (cy - r).floor(); y <= (cy + r).ceil(); y++) {
      for (var x = (cx - r).floor(); x <= (cx + r).ceil(); x++) {
        final dx = x + .5 - cx, dy = y + .5 - cy;
        final e = math.sqrt(dx * dx + dy * dy) / r;
        if (e > 1) continue;
        final edge = rim && e * r > r - 1;
        if (edge) {
          if (keep(x, y, opacity)) ink.dot(x, y, ramp[2]);
          continue;
        }
        if (core && e < .45) {
          if (keep(x, y, opacity)) ink.dot(x, y, e < .25 ? ramp[5] : ramp[4]);
          continue;
        }
        if (keep(x, y, opacity * fill * (1 - e * .4))) {
          ink.dot(x, y, e > .7 ? ramp[3] : ramp[4]);
        }
        if (glow > 0 && (x + y) & 1 == 0) ink.light(x, y, ramp[3], glow);
      }
    }
    ink.flush(c, opacity);
  }

  /// A filled polygon (fan sectors, lane warnings), dithered at [fill].
  static void poly(
    Canvas c,
    List<Offset> points,
    Color color, {
    double opacity = 1,
    double fill = .3,
  }) {
    if (opacity <= 0 || points.length < 3) return;
    final ramp = PixelFx.ramp(color), ink = _Ink();
    final ps = [for (final p in points) p / d];
    var y0 = ps.first.dy, y1 = y0, x0 = ps.first.dx, x1 = x0;
    for (final p in ps) {
      y0 = math.min(y0, p.dy);
      y1 = math.max(y1, p.dy);
      x0 = math.min(x0, p.dx);
      x1 = math.max(x1, p.dx);
    }
    for (var y = y0.floor(); y <= y1.ceil(); y++) {
      for (var x = x0.floor(); x <= x1.ceil(); x++) {
        if (!_inside(ps, x + .5, y + .5)) continue;
        if (keep(x, y, opacity * fill)) ink.dot(x, y, ramp[3]);
      }
    }
    ink.flush(c, 1);
    for (var i = 0; i < points.length; i++) {
      line(
        c,
        points[i],
        points[(i + 1) % points.length],
        color,
        opacity: opacity,
      );
    }
  }

  static bool _inside(List<Offset> ps, double x, double y) {
    var inside = false;
    for (var i = 0, j = ps.length - 1; i < ps.length; j = i++) {
      final a = ps[i], b = ps[j];
      if ((a.dy > y) != (b.dy > y) &&
          x < (b.dx - a.dx) * (y - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }

  /// Visits the dots of a segment [width] dots wide: fn(x, y, u along 0..1,
  /// v across 0 centre..1 edge, distance along in dots). [halo] widens a
  /// second band reported to [onHalo].
  static void _stroke(
    Offset a,
    Offset b,
    double width,
    void Function(int x, int y, double u, double v, double along) fn, {
    double halo = 0,
    void Function(int x, int y)? onHalo,
  }) {
    final ax = a.dx / d, ay = a.dy / d, bx = b.dx / d, by = b.dy / d;
    final vx = bx - ax, vy = by - ay, l2 = vx * vx + vy * vy;
    final len = math.sqrt(l2);
    final r = width / 2, reach = math.max(r, r + halo);
    for (
      var y = (math.min(ay, by) - reach).floor();
      y <= (math.max(ay, by) + reach).ceil();
      y++
    ) {
      for (
        var x = (math.min(ax, bx) - reach).floor();
        x <= (math.max(ax, bx) + reach).ceil();
        x++
      ) {
        final px = x + .5 - ax, py = y + .5 - ay;
        final u = l2 == 0 ? 0.0 : ((px * vx + py * vy) / l2).clamp(0.0, 1.0);
        final qx = px - vx * u, qy = py - vy * u;
        final e = math.sqrt(qx * qx + qy * qy);
        if (e <= math.max(.5, r)) {
          fn(x, y, u, r <= .5 ? 0 : e / r, u * len);
        } else if (onHalo != null && e <= reach) {
          onHalo(x, y);
        }
      }
    }
  }
}

/// Dots gathered per colour, drawn as square points in one call each.
class _Ink {
  final _dots = <int, List<double>>{};
  final _light = <int, List<double>>{};

  void dot(int x, int y, Color c) => (_dots[c.toARGB32()] ??= []).addAll([
    (x + .5) * PixelInk.d,
    (y + .5) * PixelInk.d,
  ]);

  void light(int x, int y, Color c, [double k = 1]) {
    final a = (k.clamp(0.0, 1.0) * 110).round();
    (_light[(c.toARGB32() & 0xFFFFFF) | a << 24] ??= []).addAll([
      (x + .5) * PixelInk.d,
      (y + .5) * PixelInk.d,
    ]);
  }

  static final _paint = Paint()
    ..strokeCap = StrokeCap.square
    ..strokeWidth = PixelInk.d
    ..isAntiAlias = false;
  static final _glow = Paint()
    ..strokeCap = StrokeCap.square
    ..strokeWidth = PixelInk.d
    ..blendMode = BlendMode.plus;

  void flush(Canvas c, double opacity) {
    for (final MapEntry(:key, :value) in _dots.entries) {
      c.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(value),
        _paint..color = Color(key),
      );
    }
    final k = opacity.clamp(0.0, 1.0);
    for (final MapEntry(:key, :value) in _light.entries) {
      c.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(value),
        _glow..color = Color(key).withValues(alpha: Color(key).a * k),
      );
    }
    _dots.clear();
    _light.clear();
  }
}
