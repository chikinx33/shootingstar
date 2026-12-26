import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/pixel_ink.dart';
import '../art/pixel_stage.dart';
import '../art/town_art.dart';
import '../game/engine.dart';
import '../game/pixel_shots.dart';
import '../l10n/app_language.dart';
import 'game_motion.dart';
import 'game_theme.dart';

/// A cat's pounce played over and over in a strip of street: what it does is
/// seen, not read ([CatWay]).
class PounceDemo extends StatefulWidget {
  const PounceDemo({super.key, required this.ship});
  final int ship;

  /// In picture dots.
  static const cells = Size(128, 46);

  @override
  State<PounceDemo> createState() => _PounceDemoState();
}

class _PounceDemoState extends State<PounceDemo>
    with SingleTickerProviderStateMixin {
  static const _names = ['cheese', 'gureum', 'kami'];
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  @override
  void initState() {
    super.initState();
    PixelStage.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!liveMotion(context)) {
      _play.stop();
    } else if (!_play.isAnimating) {
      _run();
    }
  }

  /// A bounded loop, like every other one: screens and tests can settle.
  void _run() => _play
    ..value = 0
    ..repeat(count: 60);

  @override
  void didUpdateWidget(PounceDemo old) {
    super.didUpdateWidget(old);
    if (old.ship != widget.ship && liveMotion(context)) _run();
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final way = CatWay.of(widget.ship);
    return Semantics(
      label: '${tr('덮치기')} ${tr(way.title)}. ${tr(way.line)}',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: PounceDemo.cells * Dots.cell,
          painter: _DemoPainter(
            way,
            'cats_v11/${_names[way.index]}_side',
            _play,
            !liveMotion(context),
          ),
        ),
      ),
    );
  }
}

class _DemoPainter extends CustomPainter {
  _DemoPainter(this.way, this.face, this.play, this.still)
    : super(repaint: Listenable.merge([play, TownArt.revision]));
  final CatWay way;
  final String face;
  final Animation<double> play;
  final bool still;

  static const _mid = 22.0, _wide = 128.0;

  /// The moment that says the most, for those who want no motion.
  static const _telling = [1.0, .82, 1.45];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    _box(canvas, 1, 0, _wide - 2, 46, GameColors.outline);
    _box(canvas, 0, 1, _wide, 44, GameColors.outline);
    _box(canvas, 1, 1, _wide - 2, 44, GameColors.steel);
    _box(canvas, 1, 40, _wide - 2, 5, GameColors.raised);
    for (var x = 5.0; x < _wide - 6; x += 14) {
      _box(canvas, x, 42, 7, 1, GameColors.butter);
    }
    final t = still || play.isCompleted ? _telling[way.index] : play.value * 2.8;
    switch (way) {
      case CatWay.fling:
        _fling(canvas, t);
      case CatWay.fetch:
        _fetch(canvas, t);
      case CatWay.shade:
        _shade(canvas, t);
    }
  }

  void _fling(Canvas c, double t) {
    final leap = _part(t, .5, .66), throwing = _part(t, .95, 1.2);
    final x = 22 + 28 * leap;
    final hit = t > 1.2;
    _sprite(
      c,
      FoeJob.robot.sprite,
      112 + (hit && t < 1.5 ? ((t * 24).floor().isEven ? 2 : -1) : 0),
      _mid,
      white: hit && t < 1.3 ? .8 : 0,
    );
    if (hit && t < 2.5) _stars(c, 112, _mid - 13, t);
    if (leap > 0 && leap < 1) _streak(c, 2, x - 16);
    _cat(c, x, up: 7 * math.sin(leap * math.pi));
    if (leap < 1) {
      _sprite(c, FoeJob.dust.sprite, 72, _mid);
    } else if (throwing < 1) {
      _sprite(
        c,
        FoeJob.dust.sprite,
        72 + 30 * throwing,
        _mid - 5 * math.sin(throwing * math.pi),
        turn: (throwing * 6).floor() * math.pi / 4,
      );
    }
  }

  void _fetch(Canvas c, double t) {
    final out = _part(t, .5, .62), back = _part(t, .75, 1.05);
    final tip = 44 + 64 * (out - back);
    if (out < 1) {
      _sprite(c, FoeJob.thief.sprite, 112, _mid - 6);
      _sprite(c, 'keep-teddy', 112, _mid + 10);
    } else if (t < .95) {
      _ring(c, 114, 5 + 24 * (t - .62));
    }
    if (out > 0 && back < 1) {
      _box(c, 32, _mid + 4, tip - 32, 9, PixelStage.ink);
      _box(c, 32, _mid + 5, tip - 32, 7, PixelStage.catGrey);
      _sprite(c, 'long-paw-4', tip, _mid + 8);
    }
    if (out >= 1 && t < 2.6) {
      _sprite(c, 'keep-teddy', back < 1 ? tip + 2 : 50, _mid + 8);
    }
    _cat(c, 22);
  }

  void _shade(Canvas c, double t) {
    final leap = _part(t, .4, .56);
    const from = 66.0;
    final x = from - 43 * leap;
    _sprite(c, FoeJob.sprayer.sprite, 114, _mid);
    final burst = _part(t, 1.95, 2.25);
    if (leap > 0 && burst == 0) _cat(c, from, dark: true, blink: t);
    if (burst > 0 && burst < 1) {
      _ring(c, from, 5 + 16 * burst);
      _ring(c, from, 3 + 10 * burst);
    }
    for (var i = 0; i < 3; i++) {
      final fly = _part(t, .55 + i * .3, 1.05 + i * .3);
      if (fly <= 0 || fly >= 1) continue;
      final at = Offset(104 - 20 * fly, _mid + (i - 1) * 4) * Dots.cell;
      PixelInk.disc(c, at, 7, GameColors.danger, fill: 1);
    }
    if (leap > 0 && leap < 1) _streak(c, x + 16, from + 14);
    _cat(c, x, up: 7 * math.sin(leap * math.pi));
  }

  double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  /// It sits on the street; [up] dots above it in the middle of a leap.
  void _cat(
    Canvas c,
    double x, {
    double up = 0,
    bool dark = false,
    double blink = 0,
  }) {
    final ui.Image? im = TownArt.picture(face);
    if (im == null) return;
    final left = (x - im.width / 2).roundToDouble();
    final top = (43 - im.height - up).roundToDouble();
    void put(double dx, double dy, Color? tint) => c.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, im.width * 1.0, im.height * 1.0),
      Offset((left + dx) * Dots.cell, (top + dy) * Dots.cell) &
          Size(im.width * Dots.cell, im.height * Dots.cell),
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false
        ..colorFilter = tint == null
            ? null
            : ColorFilter.mode(tint, BlendMode.srcIn),
    );
    if (!dark) return put(0, 0, null);
    for (final (dx, dy) in const [
      (-1.0, .0),
      (1.0, .0),
      (.0, -1.0),
      (.0, 1.0),
    ]) {
      put(dx, dy, PixelShots.violet);
    }
    put(0, 0, PixelStage.ink);
    final shut = (blink * 1.1) % 1 < .1;
    // eyes sit where the cat's own are, a little right of the middle
    for (final dx in const [-4.0, 7.0]) {
      _box(c, x + dx, top + 15, 3, shut ? 1 : 4, PixelStage.gold);
    }
  }

  void _streak(Canvas c, double a, double b) {
    if (b - a < 8) return;
    for (final (y, short) in const [(-7.0, 4.0), (0.0, 0.0), (7.0, 6.0)]) {
      final wide = (b - a - short).abs();
      _box(c, math.min(a, b), _mid + y, wide, 1, GameColors.text);
    }
  }

  void _stars(Canvas c, double x, double y, double t) {
    for (var i = 0; i < 3; i++) {
      final a = t * 5 + i * math.pi * 2 / 3;
      _box(
        c,
        (x + math.cos(a) * 9).roundToDouble(),
        (y + math.sin(a) * 2).roundToDouble(),
        2,
        2,
        PixelStage.gold,
      );
    }
  }

  void _ring(Canvas c, double x, double radius) => PixelInk.ring(
    c,
    Offset(x, _mid) * Dots.cell,
    radius * Dots.cell,
    way == CatWay.shade ? PixelShots.violet : PixelStage.gold,
    width: 2,
    glow: false,
  );

  void _sprite(
    Canvas c,
    String name,
    double x,
    double y, {
    double turn = 0,
    double white = 0,
  }) => PixelStage.sprite(
    c,
    name,
    Offset(x.roundToDouble(), y.roundToDouble()) * Dots.cell,
    scale: 2,
    turn: turn,
    white: white,
  );

  void _box(Canvas c, double x, double y, double w, double h, Color color) =>
      c.drawRect(
        Rect.fromLTWH(
          x.roundToDouble() * Dots.cell,
          y.roundToDouble() * Dots.cell,
          w.roundToDouble() * Dots.cell,
          h * Dots.cell,
        ),
        _flat(color),
      );

  Paint _flat(Color color) => Paint()
    ..isAntiAlias = false
    ..color = color;

  @override
  bool shouldRepaint(_DemoPainter old) => old.way != way || old.still != still;
}
