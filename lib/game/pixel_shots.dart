import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/pixel_fx.dart';
import '../art/pixel_ink.dart';

/// v12.18 (user 2026-11-04: bullets are pixel dots too, replacing the v12
/// glow shots): every bullet is a baked pixel sprite of its shape, ramp and
/// size from the `fx_v15` sheets; beams, rings, discs and lightning are drawn
/// on the same dot grid by [PixelInk].
enum PixelShape { bean, diamond, oval, orb, crescent, star }

abstract final class PixelShots {
  // Player family: warm gold / cyan. Enemy family: hot pink / violet.
  static const gold = Color(0xFFFFD84A);
  static const cyan = Color(0xFF5BE9FF);
  static const pink = Color(0xFFFF4FA3);
  static const violet = Color(0xFFB45BFF);
  static const orange = Color(0xFFFF8A3D);
  static const green = Color(0xFF7DFF8A);
  static const red = Color(0xFFFF5A5A);

  /// Baked lengths in dots, in step with `SHAPE_SIZES` in the catalog.
  static const sizes = <PixelShape, List<int>>{
    PixelShape.bean: [4, 5, 6, 7, 8, 10, 12],
    PixelShape.oval: [4, 5, 6, 7, 8, 10, 12],
    PixelShape.orb: [4, 5, 6, 7, 8, 10, 12],
    PixelShape.diamond: [4, 5, 6, 7, 8, 10, 12],
    PixelShape.star: [4, 5, 6, 8, 10],
    PixelShape.crescent: [10, 14, 20, 28],
  };

  /// Between [begin] and [end] bullets queue up and are drawn in two atlas
  /// calls; outside they draw at once, so layering stays as written.
  static final _batch = PixelBatch();
  static var _queued = false;
  static void begin() => _queued = true;
  static void end(Canvas canvas) {
    _queued = false;
    _batch.flush(canvas);
  }

  /// The sheet name and extra scale that draw [shape] [size] world units long.
  static (String, double) sprite(PixelShape shape, double size, Color color) {
    final want = size / PixelFx.dot, list = sizes[shape]!;
    final s = PixelFx.nearest(list, want);
    // beyond the biggest bake the dots grow rather than the shape blurring
    final scale = want > list.last ? (want / list.last).roundToDouble() : 1.0;
    return ('${shape.name}-${PixelFx.tone(color)}-$s', scale);
  }

  /// Draws [shape] centred at [at], [size] world units long, pointing along
  /// [angle] (radians, 0 = up the screen).
  static void paint(
    Canvas canvas,
    PixelShape shape,
    Offset at,
    double size,
    Color color, {
    double angle = 0,
    double opacity = 1,
    double time = 0,
  }) {
    final (name, scale) = sprite(shape, size, color);
    _batch.add(
      name,
      at,
      time: time + (at.dx + at.dy) * .002,
      rotation: angle,
      scale: scale,
      opacity: opacity,
    );
    if (!_queued || _batch.length >= 512) _batch.flush(canvas);
  }

  static void beam(
    Canvas canvas,
    Offset from,
    Offset to,
    double width,
    Color color, {
    double opacity = 1,
    double time = 0,
  }) => PixelInk.beam(
    canvas,
    from,
    to,
    width,
    color,
    opacity: opacity,
    time: time,
  );

  static void lightning(
    Canvas canvas,
    Offset from,
    Offset to,
    double width,
    Color color,
    int seed, {
    double opacity = 1,
  }) => PixelInk.lightning(
    canvas,
    from,
    to,
    width,
    color,
    seed,
    opacity: opacity,
  );

  /// A ring [width] world units thick (impacts, area weapons, telegraphs).
  static void ring(
    Canvas canvas,
    Offset at,
    double radius,
    Color color, {
    double width = 4,
    double opacity = 1,
  }) => PixelInk.ring(
    canvas,
    at,
    radius,
    color,
    width: math.max(1, (width / PixelFx.dot).roundToDouble()),
    opacity: opacity,
  );

  /// A filled disc (area weapon bodies, bombs, yarn balls).
  static void disc(
    Canvas canvas,
    Offset at,
    double radius,
    Color color, {
    double opacity = 1,
  }) => PixelInk.disc(
    canvas,
    at,
    radius,
    color,
    opacity: opacity,
    fill: .7,
    core: true,
  );

  /// How strong a laser is [age] seconds into a [duration] burst: a quick
  /// swell, a hold and a short release.
  static double envelope(double age, double duration) {
    if (duration <= 0 || age < 0 || age >= duration) return 0;
    final attack = math.min(.12, duration * .28);
    final release = math.min(.075, duration * .20);
    if (age < attack) {
      final t = age / attack;
      return .015 + .985 * t * t * (3 - 2 * t);
    }
    if (duration - age < release) {
      final t = (duration - age) / release;
      return t * t;
    }
    return 1;
  }

  /// A laser that swells, holds and thins out by [envelope], with a muzzle
  /// flare at [from].
  static void laser(
    Canvas canvas,
    Offset from,
    Offset to,
    double width, {
    required double age,
    required double duration,
    bool hostile = false,
    bool reduced = false,
  }) {
    final power = envelope(age, duration);
    if (power <= 0 || width <= 0 || (to - from).distance < .01) return;
    final color = hostile ? red : cyan;
    PixelInk.beam(canvas, from, to, width * power * .62, color, time: age);
    if (!reduced) {
      PixelFx.draw(
        canvas,
        'spark-${PixelFx.tone(color)}-5',
        from,
        time: age % .4,
        progress: (age % .4) / .4,
        opacity: power,
      );
    }
  }
}
