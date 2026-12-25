import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pixel_fx.dart';
import 'pixel_stage.dart';

/// v12.18: the effects whose size is only known in play — rings, beams,
/// lightning, telegraph lines, area discs, shields — in the same eight ramps
/// as the baked sheets: a dark rim, a coloured body, a white-hot core and a
/// glow added with [BlendMode.plus] so it shows on daytime streets too.
///
/// v13.1 (user 2026-12-11: the dot effects looked like small pictures blown
/// up and broken): drawn as smooth anti-aliased strokes and fills instead of
/// square dots, with real transparency instead of a dither pattern. Widths
/// passed in dots still count [PixelFx.dot] world units each.
abstract final class PixelInk {
  /// One stroke step: an effect dot, or a whole screen dot on the pixel stage.
  static double get d => PixelStage.active ? PixelStage.cell : PixelFx.dot;

  static final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = true;
  static final _fill = Paint()..isAntiAlias = true;
  static final _glowStroke = Paint()
    ..style = PaintingStyle.stroke
    ..blendMode = BlendMode.plus
    ..isAntiAlias = true;
  static final _glowFill = Paint()
    ..blendMode = BlendMode.plus
    ..isAntiAlias = true;

  static Color _a(Color c, double a) =>
      c.withValues(alpha: (c.a * a).clamp(0.0, 1.0));

  static void _strokePath(
    Canvas c,
    Path path,
    Color color,
    double width,
    double opacity, {
    StrokeCap cap = StrokeCap.round,
  }) {
    if (width <= 0) return;
    c.drawPath(
      path,
      _stroke
        ..isAntiAlias = !PixelStage.active
        ..color = _a(color, opacity)
        ..strokeWidth = width
        ..strokeCap = cap
        ..strokeJoin = StrokeJoin.round,
    );
  }

  static void _glowPath(
    Canvas c,
    Path path,
    Color color,
    double width,
    double k, {
    StrokeCap cap = StrokeCap.round,
  }) {
    if (width <= 0 || k <= 0) return;
    c.drawPath(
      path,
      _glowStroke
        ..isAntiAlias = !PixelStage.active
        ..color = _a(color, k)
        ..strokeWidth = width
        ..strokeCap = cap
        ..strokeJoin = StrokeJoin.round,
    );
  }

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
    final ramp = PixelFx.ramp(color);
    final dots = math.max(1.0, width), w = dots * d;
    final rect = Rect.fromCircle(center: at, radius: radius);
    final path = Path();
    if (dash > 0) {
      final step = dash * d / radius; // one dash or gap, in radians
      final total = sweep.abs(), dir = sweep.sign;
      for (var a = 0.0; a < total; a += step * 2) {
        path.addArc(rect, start + a * dir, math.min(step, total - a) * dir);
      }
    } else if (sweep.abs() >= math.pi * 2 - 1e-6) {
      path.addOval(rect);
    } else {
      path.addArc(rect, start, sweep);
    }
    final cap = dash > 0 ? StrokeCap.butt : StrokeCap.round;
    final o = opacity.clamp(0.0, 1.0);
    if (glow) _glowPath(c, path, ramp[3], w * 2.2, .22 * o, cap: cap);
    if (tone != null || dots < 2) {
      _strokePath(c, path, tone != null ? ramp[tone] : ramp[4], w, o, cap: cap);
      return;
    }
    _strokePath(c, path, ramp[1], w, o, cap: cap);
    _strokePath(c, path, ramp[3], w * .62, o, cap: cap);
    if (dots >= 3) _strokePath(c, path, ramp[5], w * .26, o, cap: cap);
  }

  /// A straight line [width] dots wide; [dash] > 0 makes it dashed.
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
    final ramp = PixelFx.ramp(color);
    final dots = math.max(1.0, width), w = dots * d;
    final path = Path();
    final delta = b - a, len = delta.distance;
    if (len < .01) return;
    if (dash > 0) {
      final unit = delta / len, step = dash * d;
      for (var s = 0.0; s < len; s += step * 2) {
        path
          ..moveTo(a.dx + unit.dx * s, a.dy + unit.dy * s)
          ..lineTo(
            a.dx + unit.dx * math.min(len, s + step),
            a.dy + unit.dy * math.min(len, s + step),
          );
      }
    } else {
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    final cap = dash > 0 ? StrokeCap.butt : StrokeCap.round;
    final o = opacity.clamp(0.0, 1.0);
    if (glow) _glowPath(c, path, ramp[3], w * 2.2, .22 * o, cap: cap);
    if (dots < 2) {
      _strokePath(c, path, ramp[tone], w, o, cap: cap);
      return;
    }
    _strokePath(c, path, ramp[1], w, o, cap: cap);
    _strokePath(c, path, ramp[3], w * .62, o, cap: cap);
    _strokePath(c, path, ramp[5], w * .26, o, cap: cap);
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
    if ((to - from).distance < .01) return;
    final ramp = PixelFx.ramp(color);
    final w = math.max(d, width), o = opacity.clamp(0.0, 1.0);
    // a gentle shimmer instead of the old dot flicker
    final shimmer = 1 + .06 * math.sin(time * 40);
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..lineTo(to.dx, to.dy);
    _glowPath(c, path, ramp[2], w * 1.9 + d * 2, .26 * o);
    _strokePath(c, path, ramp[1], w * shimmer, o);
    _strokePath(c, path, ramp[3], w * .8, o);
    _strokePath(c, path, ramp[4], w * .56, o);
    _strokePath(c, path, ramp[5], w * .32, o);
    _glowPath(c, path, ramp[3], w * .9, .3 * o);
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
    final path = Path()..moveTo(from.dx, from.dy);
    for (var i = 1; i < steps; i++) {
      final jitter = (rng.nextDouble() - .5) * math.min(26, len * .22);
      final p = from + delta * (i / steps) + n * jitter;
      path.lineTo(p.dx, p.dy);
    }
    path.lineTo(to.dx, to.dy);
    final ramp = PixelFx.ramp(color), o = opacity.clamp(0.0, 1.0);
    final w = ((width >= 5 ? 2.0 : 1.0) + 1.2) * d;
    _glowPath(c, path, ramp[3], w * 2.4, .3 * o);
    _strokePath(c, path, ramp[1], w * 1.15, o);
    _strokePath(c, path, ramp[2], w * .85, o);
    _strokePath(c, path, ramp[5], w * .4, o);
  }

  /// A filled disc: see-through body at [fill], a solid rim, a bright edge.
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
    final ramp = PixelFx.ramp(color), o = opacity.clamp(0.0, 1.0);
    final smooth = !PixelStage.active;
    _fill.isAntiAlias = _glowFill.isAntiAlias = _stroke.isAntiAlias = smooth;
    if (glow > 0) {
      c.drawCircle(at, radius, _glowFill..color = _a(ramp[3], glow * .22 * o));
    }
    c.drawCircle(
      at,
      radius,
      _fill
        ..shader = RadialGradient(
          colors: [_a(ramp[4], fill * o), _a(ramp[3], fill * .7 * o)],
        ).createShader(Rect.fromCircle(center: at, radius: radius)),
    );
    _fill.shader = null;
    if (rim) {
      final rw = math.min(d, radius * .5);
      c.drawCircle(
        at,
        radius - rw / 2,
        _stroke
          ..color = _a(ramp[2], o)
          ..strokeWidth = rw
          ..strokeCap = StrokeCap.butt,
      );
    }
    if (core) {
      c.drawCircle(at, radius * .45, _fill..color = _a(ramp[4], o));
      c.drawCircle(at, radius * .25, _fill..color = _a(ramp[5], o));
    }
  }

  /// A filled polygon (fan sectors, lane warnings), see-through at [fill].
  static void poly(
    Canvas c,
    List<Offset> points,
    Color color, {
    double opacity = 1,
    double fill = .3,
  }) {
    if (opacity <= 0 || points.length < 3) return;
    final ramp = PixelFx.ramp(color);
    final path = Path()..addPolygon(points, true);
    c.drawPath(
      path,
      _fill..color = _a(ramp[3], (opacity * fill).clamp(0.0, 1.0)),
    );
    _strokePath(c, path, ramp[4], d, opacity.clamp(0.0, 1.0));
  }
}
