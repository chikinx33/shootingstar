import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'dots.dart';
import 'noise.dart';
import 'rules.dart';
import 'trial.dart';
import 'trial_painter.dart';

/// The rebuild trial on screen: finger in, dots and sound out.
class TrialScreen extends StatefulWidget {
  const TrialScreen({super.key, this.seed});
  final int? seed;
  @override
  State<TrialScreen> createState() => TrialScreenState();
}

class TrialScreenState extends State<TrialScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier(0);
  final noise = Noise();
  DotArt? art;
  Trial? trial;
  TrialPainter? painter;
  Duration _last = Duration.zero;
  double _hold = 0;
  Rect _view = Rect.zero;
  int? _finger;

  // What the cat has already been told.
  bool _flew = false, _pounced = false, _metThief = false, _metYarn = false;
  double _hintLeft = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DotArt.load().then((a) {
      if (!mounted) return;
      setState(() => art = a);
      _ticker.start();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    noise.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && (trial?.playing ?? false)) {
      _rest(true);
    }
  }

  void _rest(bool on) {
    painter?.paused = on;
    trial?.release();
    noise.hush(on);
  }

  void begin(double height) {
    final t = Trial(
      seed: widget.seed ?? DateTime.now().millisecondsSinceEpoch,
      height: height,
    );
    trial = t;
    painter = TrialPainter(art!, t);
    _finger = null;
    _hintLeft = 0;
    noise.music('battle-drive');
    noise.play('launch', volume: .4);
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    advance(dt);
    _frame.value++;
  }

  /// One frame of [dt] real seconds. The trial test drives this too.
  void advance(double dt) {
    final t = trial, p = painter;
    if (t == null || p == null || p.paused) return;
    // A hit holds the world for a moment; the rules themselves never know.
    var go = dt;
    if (_hold > 0) {
      final still = math.min(_hold, dt);
      _hold -= still;
      go -= still;
    }
    if (go > 0) t.step(go);
    for (final c in t.takeCues()) {
      _show(c);
    }
    p.advance(dt, t.crouching ? go * Rules.crouchPace : go);
    if (t.pouncing) p.bits.add(Bit('ghost', t.x, t.y, .16));
    _guide(t, p, dt);
  }

  // ------------------------------------------------------------- the words

  void _guide(Trial t, TrialPainter p, double dt) {
    if (_hintLeft > 0) {
      _hintLeft -= dt;
      if (_hintLeft <= 0) p.hint = '';
    }
    if (!t.playing) {
      p.hint = '';
      return;
    }
    if (!_flew) {
      p.hint = '누르고 끌면 난다냥';
      if (t.holding && t.record.seconds > .8) {
        _flew = true;
        p.hint = '';
      }
      return;
    }
    if (!_metThief && t.foes.any((f) => f.kind == FoeKind.thief && f.y > 10)) {
      _metThief = true;
      _tell('도둑이다! 살림을 지켜라냥', 3.2);
    } else if (!_metYarn && t.yarns.isNotEmpty) {
      _metYarn = true;
      _tell('털실은 덮쳐서 쳐낸다냥', 3.6);
    } else if (!_pounced && _hintLeft <= 0 && t.wave < 3 && t.record.seconds > 4) {
      p.hint = '손 떼고 다른 곳을 콕!';
    }
    if (!_pounced && t.record.pounces > 0) {
      _pounced = true;
      if (p.hint.startsWith('손')) p.hint = '';
    }
  }

  void _tell(String s, double seconds) {
    painter!.hint = s;
    _hintLeft = seconds;
  }

  // ------------------------------------------------------------- the cues

  void _show(Cue c) {
    final p = painter!;
    void stop(double s) => _hold = math.max(_hold, s);
    void shake(double s) => p.shake = math.max(p.shake, s);
    const warm = [Color(0xFFFFF8C8), Color(0xFFFFC45A), Color(0xFFFF9F2A)];
    switch (c.kind) {
      case 'spark':
        p.burst(c.x, c.y, 2, warm, speed: 50, size: 1, life: .2);
        noise.play('impact', volume: .1, gapMs: 90);
      case 'guard':
        p.burst(c.x, c.y, 2, const [Color(0xFF8FD8F0), Kraft.white], speed: 60, size: 1, life: .25);
      case 'pop':
        p.burst(c.x, c.y, 4, const [Color(0xFF8FD8F0), Kraft.white], speed: 60);
      case 'boom':
        p.puff(c.x, c.y, c.size * .6);
        noise.play('explosion', volume: .22, gapMs: 90);
      case 'down':
        p.puff(c.x, c.y, c.size);
        p.burst(c.x, c.y, 8, const [Color(0xFFE4EFDC), Color(0xFF7D86A8), Color(0xFFFFC45A)]);
        if (c.size >= 9) {
          stop(.045);
          shake(2.2);
        }
        noise.play('explosion', volume: c.size >= 9 ? .4 : .24, gapMs: 50);
      case 'boss-down':
        for (var i = 0; i < 9; i++) {
          // From the middle outwards, one after another.
          final far = i == 0 ? 0.0 : 24.0, a = i * 2.4;
          p.puff(c.x + math.cos(a) * far, c.y + math.sin(a) * far, i == 0 ? 22 : 14, late: i * .07);
        }
        p.burst(c.x, c.y, 50, const [Kraft.white, Color(0xFF38C8F4), Color(0xFFFF2484), Color(0xFFFFC45A)], speed: 170, size: 3, life: .9);
        p.flash = 1;
        stop(.28);
        shake(7);
        noise.play('boss-explosion', volume: .7);
      case 'pounce':
        noise.play('skill-blade', volume: .45);
        p.burst(c.x, c.y + 8, 7, const [Kraft.white, Color(0xFFFFC45A)], speed: 80);
      case 'land':
        p.bits.add(Bit('ring', c.x, c.y, .2, size: 14));
      case 'bat':
        stop(.06);
        shake(2.5);
        p.bits.add(Bit('star', c.x, c.y, .3, size: 24));
        p.bits.add(Bit('claw', c.x, c.y, .2));
        p.burst(c.x, c.y, 10, const [Kraft.white, Color(0xFFFFE24E), Color(0xFF38C8F4)], speed: 120);
        p.word('냥!', c.x + 24, c.y - 22, color: const Color(0xFFFFE24E), big: true);
        noise.play('synergy', volume: .5);
      case 'bite':
        stop(.05);
        shake(2);
        p.bits.add(Bit('claw', c.x, c.y, .18));
        p.burst(c.x, c.y, 6, warm, speed: 90);
        noise.play('hit', volume: .5);
      case 'tip':
        p.word('발라당!', c.x, c.y - 14, color: const Color(0xFFFFE24E));
      case 'grab':
        noise.play('warning', volume: .4, gapMs: 400);
      case 'taken':
        p.word('훔쳤다!', c.x, c.y - 18, color: const Color(0xFFFF8078));
        noise.play('error', volume: .5);
      case 'drop':
        noise.play('pickup', volume: .5);
      case 'caught':
        p.bits.add(Bit('ring', c.x, c.y, .35, size: 26, color: const Color(0xFFFFE24E)));
        p.burst(c.x, c.y, 14, const [Color(0xFFFF9AA6), Color(0xFFFFE24E), Kraft.white], speed: 100);
        p.word('받았다냥!', c.x, c.y - 14, color: const Color(0xFFFFE24E));
        stop(.05);
        noise.play('reward', volume: .55);
      case 'thud':
        p.burst(c.x, c.y + 6, 6, const [Color(0xFFEEDDC4), Color(0xFFC2AB9C)], speed: 40);
        noise.play('pick', volume: .3);
      case 'stolen':
        _tell('${c.text}, 보스가 달고 온다!', 3);
        noise.play('defeat', volume: .3);
      case 'ouch':
        shake(5);
        stop(.09);
        p.burst(c.x, c.y, 12, const [Kraft.tomato, Kraft.white], speed: 110);
        noise.play('hit', volume: .7);
      case 'spray':
        noise.play('enemy-fire', volume: .22, gapMs: 120);
      case 'roll':
        noise.play('enemy-charge', volume: .25, gapMs: 150);
      case 'warn':
        noise.play('warning', volume: .5);
      case 'jet':
        shake(4);
        noise.play('skill-beam', volume: .45);
      case 'wind':
        noise.play('skill-field', volume: .3);
      case 'rod':
        noise.play('weapon-pulse', volume: .22, gapMs: 100);
      case 'bell':
        noise.play('weapon-revolver', volume: .2, gapMs: 100);
      case 'fish':
        noise.play('missile', volume: .2, gapMs: 100);
      case 'yarn':
        noise.play('shoot', volume: .22, gapMs: 100);
      case 'clear' || 'box':
        noise.play(c.kind == 'box' ? 'chest' : 'level', volume: .45);
      case 'chose':
        noise.play('select', volume: .5);
        _clicked = false;
      case 'boss':
        noise.play('boss', volume: .6);
        shake(3);
      case 'music-boss':
        noise.music('boss-theme');
      case 'won':
        noise.play('victory', volume: .7);
      case 'lost':
        noise.play('defeat', volume: .6);
    }
  }

  bool _clicked = true;

  /// The click of a part joining, on the frame the two pieces meet.
  void _joinSound(Trial t, TrialPainter p) {
    final k = t.chosen;
    if (_clicked || t.phase != Phase.merging || k == null || t.phaseTime < Trial.meets(k)) return;
    _clicked = true;
    final merge = k.kind == CardKind.merge;
    noise.play(merge ? 'evolution' : (k.kind == CardKind.attach ? 'equip' : 'upgrade'), volume: .7);
    if (merge) p.flash = 1;
    final cy = t.height * .36;
    p.burst(67, cy, merge ? 40 : 16, const [Kraft.white, Color(0xFFFFE24E), Color(0xFFFF9F2A)], speed: merge ? 170 : 110, size: 3);
  }

  // ------------------------------------------------------------ the finger

  Offset _dot(Offset at) => Offset(
    (at.dx - _view.left) / _view.width * Rules.width,
    (at.dy - _view.top) / _view.height * trial!.height,
  );

  /// The cat flies above the finger, but can still reach the yard.
  Offset _goal(Offset d, bool mouse) {
    final room = ((trial!.height - d.dy) / 52).clamp(0.0, 1.0);
    return Offset(d.dx, d.dy - (mouse ? 0 : 33 * room));
  }

  void _down(PointerDownEvent e) {
    final t = trial, p = painter;
    if (t == null || p == null) return;
    if (!noise.awake) {
      noise.awake = true;
      noise.music(t.boss == null ? 'battle-drive' : 'boss-theme');
    }
    final d = _dot(e.localPosition);
    if (p.paused) {
      _rest(false);
      return;
    }
    switch (t.phase) {
      case Phase.fight:
        if (d.dx > Rules.width - 22 && d.dy < 26) {
          _rest(true);
          return;
        }
        if (_finger != null) return;
        _finger = e.pointer;
        final g = _goal(d, e.kind == PointerDeviceKind.mouse);
        t.press(g.dx, g.dy);
      case Phase.picking:
        if (t.phaseTime < .45) return;
        for (final (i, k) in t.cards.indexed) {
          if (!p.cardAt(i).inflate(3).contains(d)) continue;
          if (p.held == k) {
            p.held = null;
            t.choose(k);
          } else {
            p.held = k;
            noise.play('click', volume: .5);
          }
          return;
        }
        if (p.redrawAt.inflate(5).contains(d) && t.canRedraw) {
          p.held = null;
          t.redraw();
          noise.play('reroll', volume: .5);
        }
      case Phase.won || Phase.lost:
        if (t.phaseTime > 1.8 && p.againAt.inflate(4).contains(d)) begin(t.height);
      case _:
        break;
    }
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _finger) return;
    final g = _goal(_dot(e.localPosition), e.kind == PointerDeviceKind.mouse);
    trial?.drag(g.dx, g.dy);
  }

  void _up(PointerEvent e) {
    if (e.pointer != _finger) return;
    _finger = null;
    trial?.release();
  }

  @override
  Widget build(BuildContext context) {
    if (art == null) return const ColoredBox(color: Kraft.shade);
    return LayoutBuilder(
      builder: (context, box) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final size = box.biggest;
        if (trial == null) {
          final tall = (size.height / math.min(size.width, size.height * .5) * Rules.width);
          begin(tall.clamp(240.0, 300.0).roundToDouble());
        }
        final h = trial!.height;
        // One letter dot is a whole number of screen pixels.
        final fit = math.min(size.width / (Rules.width * 2), size.height / (h * 2)) * dpr;
        final k = (fit >= 2 ? fit.floorToDouble() : fit) / dpr * 2;
        _view = Rect.fromLTWH(
          ((size.width - Rules.width * k) / 2 * dpr).floorToDouble() / dpr,
          ((size.height - h * k) / 2 * dpr).floorToDouble() / dpr,
          Rules.width * k,
          h * k,
        );
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          child: CustomPaint(size: size, painter: _Glass(this)),
        );
      },
    );
  }
}

class _Glass extends CustomPainter {
  _Glass(this.state) : super(repaint: state._frame);
  final TrialScreenState state;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFB9824E));
    final p = state.painter, t = state.trial;
    if (p == null || t == null) return;
    state._joinSound(t, p);
    final wide = Rules.width.toInt() * 2, tall = t.height.toInt() * 2;
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder, Rect.fromLTWH(0, 0, wide * 1.0, tall * 1.0));
    p.paint(c);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(wide, tall);
    picture.dispose();
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, wide * 1.0, tall * 1.0),
      state._view,
      Paint()..filterQuality = FilterQuality.none,
    );
    image.dispose();
  }

  @override
  bool shouldRepaint(_Glass old) => true;
}
