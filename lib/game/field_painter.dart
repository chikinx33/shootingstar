import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../art/pixel_ink.dart';
import '../art/pixel_stage.dart';
import 'engine.dart';
import 'pixel_shots.dart';

/// The house at the foot of the screen with its three things on their mats,
/// and all that thieves, yarn, wind, steam and the night do on the field.
abstract final class FieldPainter {
  static const _dot = PixelStage.cell;
  static const _alarm = PixelStage.low, _white = Color(0xFFFFF1D8);

  /// Under every plane: the roof, the mats and the spots that will hurt.
  static void under(Canvas c, GameEngine g, bool still) {
    if (!g.screenMode || !PixelStage.active) return;
    if (g.crouching) {
      c.drawRect(
        g.screenRect.inflate(60),
        Paint()..color = PixelStage.ink.withValues(alpha: .26),
      );
    }
    fork(c, g, still);
    final bottom = g.screenOrigin + Offset(210, g.viewportHeight);
    PixelStage.sprite(
      c,
      PixelStage.night ? 'eaves-night' : 'eaves-day',
      bottom - const Offset(0, 5.5 * _dot),
    );
    for (var i = 0; i < g.keeps.length; i++) {
      final k = g.keeps[i], home = g.keepHome(k);
      PixelStage.sprite(c, 'mat-$i', home + const Offset(0, 5 * _dot));
      // what stands there is a star at the end of the flight
      PixelStage.sprite(
        c,
        k.state == KeepState.home ? 'star-1' : 'star-0',
        home + const Offset(14 * _dot, 8 * _dot),
      );
      if (k.state != KeepState.home) continue;
      final hop = still ? 0.0 : math.sin(k.hop * 2 * math.pi).abs() * 14;
      _keep(c, k.keep, home - Offset(0, hop + 2 * _dot), still);
    }
    for (final z in g.zones) {
      _zone(c, z, still);
    }
    for (final e in g.enemies) {
      if (e.hp <= 0 || e.retired) continue;
      if (e.job == FoeJob.fixer && e.partner != null) {
        final cut = e.act > 0;
        PixelInk.line(
          c,
          e.position,
          e.partner!.position,
          cut ? const Color(0xFF7D86A8) : PixelStage.life,
          width: cut ? 1 : 2,
          dash: cut ? 4 : 0,
          opacity: cut ? .4 : .9,
        );
      }
      if (e.job == FoeJob.thief && e.step == 1 && e.prey != null) {
        // its claw closing on the thing
        final t = (e.act / 1.5).clamp(0.0, 1.0);
        PixelInk.ring(
          c,
          g.keepHome(e.prey!),
          26 + 26 * t,
          _alarm,
          width: 2,
          glow: false,
        );
      }
    }
  }

  /// The two places at the fork and the wind of the dash there and on.
  static void fork(Canvas c, GameEngine g, bool still) {
    final f = g.fork;
    if (f == null) return;
    final dashing = f.stage == ForkStage.dash || f.stage == ForkStage.leave;
    for (var i = 0; i < 2; i++) {
      final at = g.forkPlace(i), mine = f.taken == i;
      if (at.dy < g.screenRect.top - 90 || at.dy > g.screenRect.bottom + 90) {
        continue;
      }
      final other = f.taken != null && !mine;
      var hop = 0.0;
      if (!still && f.stage == ForkStage.wait) {
        // it drops onto the road, then breathes; the one below the cat jumps
        final t = f.time < .4
            ? math.sin(f.time / .4 * math.pi) * 5
            : f.over == i
            ? math.sin(f.stay * 16).abs() * 3
            : (math.sin(f.time * 3 + i * 2) > .4 ? 1.0 : 0.0);
        hop = t.roundToDouble() * _dot;
      } else if (!still && mine && f.stage == ForkStage.enter && !f.paid) {
        hop = math.sin(f.time / .45 * math.pi).clamp(0.0, 1.0) * 9 * _dot;
      }
      PixelInk.disc(
        c,
        at + const Offset(0, 7 * _dot),
        20 * _dot,
        PixelStage.ink,
        fill: .18,
        rim: false,
      );
      if (f.over == i && f.stage == ForkStage.wait) {
        final full = (f.stay / RoadForks.enterSeconds).clamp(0.0, 1.0);
        PixelInk.ring(c, at, 30 * _dot, _white, width: 2, glow: false);
        PixelInk.arc(
          c,
          at,
          30 * _dot,
          -math.pi / 2,
          math.pi * 2 * full,
          PixelStage.gold,
          width: 4,
        );
      }
      PixelStage.sprite(
        c,
        'road-${f.roads[i].name}',
        at - Offset(0, hop),
        time: still ? 0 : PixelStage.clock * .5,
        opacity: other ? .4 : 1,
        white: mine && f.stage == ForkStage.enter && f.time < .12 ? 1 : 0,
      );
    }
    if (!dashing || still) return;
    final speed = g.thrust.clamp(0.0, 1.0);
    if (speed < .25) return;
    final view = g.screenRect;
    for (var i = 0; i < 16; i++) {
      final x = view.left - 40 + (i * 83 % 500);
      final long = (24 + i * 37 % 40) * speed * _dot;
      final y =
          view.top +
          (g.roadAhead * 1.7 + i * 211) % (view.height + long) -
          long;
      c.drawRect(
        Rect.fromLTWH(x, y, _dot, long),
        Paint()
          ..isAntiAlias = false
          ..color = _white.withValues(alpha: i.isEven ? .7 : .35),
      );
    }
  }

  static void _keep(Canvas c, Keep k, Offset at, bool still) =>
      PixelStage.sprite(
        c,
        'keep-${k.name}',
        at,
        time: still ? 0 : PixelStage.clock,
      );

  /// The arm a boss sends for a thing on the roof: a cable, the claw and
  /// whatever it is carrying off.
  static void arm(Canvas c, GameEngine g, Foe e, bool still) {
    final blink = !still && e.tell > 0 && (e.tell * 12).floor().isEven;
    for (final (color, width) in const [(PixelStage.ink, 4.0), (_white, 2.0)]) {
      PixelInk.line(
        c,
        e.anchor!.position,
        e.position - const Offset(0, 6 * _dot),
        color,
        width: width,
      );
    }
    if (e.step == 0 && e.prey != null) {
      // which one it wants
      final home = g.keepHome(e.prey!);
      PixelInk.ring(
        c,
        home,
        30 + 24 * e.act.clamp(0.0, 1.0),
        _alarm,
        width: 2,
        glow: false,
      );
    }
    if (e.step == 2 && e.prey != null) {
      _keep(c, e.prey!.keep, e.prey!.position, still);
    }
    PixelStage.sprite(
      c,
      e.step >= 2 ? 'claw-1' : 'claw-0',
      e.position,
      white: blink ? .8 : (e.flash / .07).clamp(0.0, 1.0) * .85,
    );
  }

  /// The giant's own display counts what it has been hit for.
  static void panel(Canvas c, GameEngine g, Foe e) {
    final digits = '${math.min(g.told, 999999)}';
    for (var i = 0; i < digits.length; i++) {
      PixelStage.sprite(
        c,
        'led-${digits[i]}',
        e.position + Offset(3 + (i - (digits.length - 1) / 2) * 5, -33) * _dot,
        white: g.giantOpen && !g.giantDone && (g.giantClock * 5).floor().isEven
            ? .8
            : 0,
      );
    }
  }

  /// The mad dash: the night flies past on both sides.
  static void _zoom(Canvas c, GameEngine g, bool still) {
    final r = g.screenRect;
    // grows in, holds, and thins out over the last second
    final most = (g.zoomies * 14).clamp(0, 14).round();
    for (var i = 0; i < most; i++) {
      final left = i.isEven, near = i ~/ 2;
      final run = still
          ? .5
          : (PixelStage.clock * (2.2 + i % 3 * .5) + i * .37) % 1;
      final long = (16 + i % 4 * 7) * _dot;
      final x = left
          ? r.left + (1 + near * 3 + near % 2) * _dot
          : r.right - (2 + near * 3 + near % 2) * _dot;
      c.drawRect(
        Rect.fromLTWH(
          x,
          r.top +
              (((r.height + long) * run - long) / _dot).roundToDouble() * _dot,
          _dot,
          long,
        ),
        Paint()
          ..isAntiAlias = false
          ..color = near < 2 ? _white : PixelStage.gold,
      );
    }
  }

  static void _zone(Canvas c, DangerZone z, bool still) {
    if (!z.live) {
      final t = 1 - z.warn / z.warnTotal;
      final blink = still || (z.warn * 8).floor().isEven;
      PixelInk.disc(
        c,
        z.position,
        z.radius * t,
        PixelShots.red,
        fill: .28,
        rim: false,
      );
      PixelInk.ring(
        c,
        z.position,
        z.radius,
        PixelShots.red,
        width: 2,
        opacity: blink ? 1 : .55,
        glow: false,
      );
      return;
    }
    switch (z.kind) {
      case ZoneKind.steam:
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3 + z.life * 2;
          PixelInk.disc(
            c,
            z.position + Offset(math.cos(a), math.sin(a)) * z.radius * .6,
            z.radius * .36,
            _white,
            fill: .85,
            rim: false,
          );
        }
        PixelInk.disc(c, z.position, z.radius * .5, _white, rim: false);
      case ZoneKind.vine:
        PixelStage.sprite(
          c,
          'vine',
          z.position,
          time: still ? 0 : PixelStage.clock,
        );
      case ZoneKind.lid:
        PixelStage.sprite(c, 'lid', z.position);
    }
  }

  /// Dark shapes with two lit eyes, until the cat is near or hits them.
  static bool hidden(GameEngine g, Foe e) =>
      g.challenge &&
      e.job != null &&
      e.flash <= -.5 &&
      e.tell <= 0 &&
      !(e.job == FoeJob.thief && e.step == 2) &&
      (e.position - g.position).distance > g.nightSight + e.radius;

  /// A dark shape with a thin rim of moonlight, so two never melt into one.
  static void shade(Canvas c, GameEngine g, Foe e) {
    final name = foe(g, e);
    for (final d in const [
      Offset(-_dot, 0),
      Offset(_dot, 0),
      Offset(0, -_dot),
      Offset.zero,
    ]) {
      PixelStage.sprite(
        c,
        name,
        e.position + d,
        time: e.phase,
        silhouette: d == Offset.zero ? PixelStage.ink : const Color(0xFF6A66B4),
      );
    }
    for (final side in const [-1, 1]) {
      PixelInk.line(
        c,
        e.position + Offset(side * 7.0, -4),
        e.position + Offset(side * 7.0, 4),
        PixelStage.gold,
      );
    }
  }

  static String foe(GameEngine g, Foe e) =>
      e.shut ? 'thief-shut' : e.job!.sprite;

  /// What a foe wears or does, drawn over its picture.
  static void dress(Canvas c, GameEngine g, Foe e, bool still) {
    final at = e.position, time = still ? 0.0 : PixelStage.clock;
    if (e.habit != null) {
      if (e.habit == NightHabit.quilt && e.habitHits > 0) {
        PixelStage.sprite(c, 'keep-quilt', at + Offset(0, e.radius * .7));
      }
    }
    if (e.stun > 0) {
      for (var i = 0; i < 3; i++) {
        final a = time * 5 + i * math.pi * 2 / 3;
        PixelInk.disc(
          c,
          at + Offset(math.cos(a) * 28, -e.radius - 18 + math.sin(a) * 7),
          4,
          PixelStage.gold,
          fill: 1,
          rim: false,
        );
      }
      return;
    }
    switch (e.job!) {
      case FoeJob.thief:
        if (e.step == 2 && e.prey != null) {
          _keep(c, e.prey!.keep, e.prey!.position, still);
        }
        if (e.step > 0 && (still || (time * 5).floor().isEven)) {
          PixelStage.text(c, '!', at - Offset(0, e.radius + 34), _alarm);
        }
      case FoeJob.robot when e.step == 1:
        // everything in front of its mouth is being swallowed
        for (var i = 0; i < 5; i++) {
          final t = 1 - (time * 1.6 + i * .37) % 1;
          final x = (i - 2) * 20.0 * t;
          final from = at + Offset(x, 34 + 62 * t);
          PixelInk.line(
            c,
            from,
            from - Offset(x * .16, 12),
            PixelStage.growth,
            width: 2,
            opacity: .3 + .6 * (1 - t),
          );
        }
      case FoeJob.robot:
        for (final side in const [-1, 1]) {
          final t = (time * 1.4) % 1;
          PixelInk.disc(
            c,
            at + Offset(side * (34 + 14 * t), -6 - 10 * t),
            5 + 5 * t,
            _white,
            opacity: 1 - t,
            fill: .8,
            rim: false,
          );
        }
      case FoeJob.alarm when e.step == 1:
        final left = e.act.ceil().clamp(1, 5);
        PixelInk.ring(
          c,
          at,
          34 + 10 * (e.act % 1),
          _alarm,
          width: 2,
          opacity: 1 - e.act % 1 * .7,
          glow: false,
        );
        PixelStage.text(c, '$left', at - Offset(0, e.radius + 34), _alarm);
      default:
        break;
    }
  }

  /// What each cat adds to its pounce ([CatWays]).
  static void ways(Canvas c, GameEngine g, bool still) {
    if (!g.screenMode || !PixelStage.active || g.resolvingBoss) return;
    if (g.crouching && g.catWay == CatWay.fetch && g.pounces >= 1) {
      final bob = still ? 0 : (PixelStage.clock * 5).floor() % 2;
      for (final at in g.fetchable) {
        PixelInk.ring(c, at, 34, _white, width: 2, glow: false);
        PixelStage.sprite(c, 'pounce-1', at - Offset(0, (15.0 + bob) * _dot));
      }
    }
    for (final f in g.flung) {
      final way = f.velocity / f.velocity.distance;
      if (!still) {
        for (var i = 1; i < 4; i++) {
          PixelInk.disc(
            c,
            f.position - way * (18.0 * i),
            13 - i * 3.0,
            _white,
            fill: .85 - i * .2,
            rim: false,
          );
        }
      }
      PixelStage.sprite(
        c,
        f.job.sprite,
        f.position,
        turn: still ? 0 : (f.age * 16).floor() * math.pi / 4,
      );
    }
    for (var i = 0; i < g.mouthful.length; i++) {
      // held by the scruff until the cat lands
      PixelStage.sprite(
        c,
        g.mouthful[i].sprite,
        g.position + Offset((i - (g.mouthful.length - 1) / 2) * 30, -62),
      );
    }
    final paw = g.longPaw;
    if (paw == null) return;
    final to = paw.tip - g.position;
    if (to.distance < 52) return;
    final way = to / to.distance;
    void arm(double wide, Color color, [Offset by = Offset.zero]) => c.drawLine(
      g.position + way * 44 + by,
      paw.tip - way * 8 + by,
      Paint()
        ..isAntiAlias = false
        ..strokeWidth = wide * _dot
        ..color = color,
    );
    arm(9, PixelStage.ink);
    arm(7, PixelStage.catGrey);
    arm(2, const Color(0xFFB4C6C0), Offset(way.dy, -way.dx) * 2 * _dot);
    final turn = math.atan2(way.dy, way.dx) + math.pi / 2;
    final step = (turn / (math.pi / 8)).round() % 16;
    PixelStage.sprite(c, 'long-paw-$step', paw.tip);
    for (final k in paw.held) {
      if (k.state == KeepState.falling) _keep(c, k.keep, paw.tip, still);
    }
  }

  /// The eyes of 까미's shadow, and how long it will still be there.
  static void shadeEyes(Canvas c, ShadeCat s, Offset face, bool still) {
    final last = s.left < .6;
    final on = still || !last || (s.left * 14).floor().isEven;
    if (!on) return;
    final blink = !still && (s.left * 1.3) % 1 < .1;
    for (final side in const [-1.0, 1.0]) {
      c.drawRect(
        Rect.fromCenter(
          center: face + Offset(side * 4.5 * _dot, 0),
          width: 3 * _dot,
          height: (blink ? 1 : 4) * _dot,
        ),
        Paint()
          ..isAntiAlias = false
          ..color = PixelStage.gold,
      );
    }
  }

  /// The parts that have joined this flight, small, round the craft. The
  /// newest one flies in while it merges; foes tied with yarn hang together.
  static void parts(Canvas canvas, GameEngine game, Offset hero) {
    final deck = game.deck;
    if (deck == null) return;
    const k = PixelStage.cell;
    const seats = [
      Offset(-17, 1),
      Offset(17, 1),
      Offset(-13, 12),
      Offset(13, 12),
      Offset(0, -17),
    ];
    final tied = deck.tied.keys.toList();
    for (var i = 1; i < tied.length; i++) {
      final from = tied[i - 1].position, to = tied[i].position;
      if ((to - from).distance > 260) continue;
      PixelShots.beam(canvas, from, to, 2, const Color(0xFFFF6FB5));
    }
    final merging = game.mergingPart != null;
    final spread = merging ? game.mergeScale : 1.0;
    for (var i = 0; i < deck.parts.length && i < seats.length; i++) {
      final p = deck.parts[i];
      var at = hero + seats[i] * k * spread;
      if (merging && i == deck.parts.length - 1) {
        at += Offset(seats[i].dx.sign * 70, 150) * (1 - game.mergeAttach);
      }
      if (p.merged) {
        PixelStage.picture(
          canvas,
          'seat-${p.effect.name}',
          at + const Offset(3, 2) * k,
          k,
        );
      }
      PixelStage.picture(
        canvas,
        'seat-${p.travel.name}',
        p.merged ? at - const Offset(2, 1) * k : at,
        k,
      );
    }
  }

  /// What the cat's own move shows: how far it can pounce while it crouches
  /// (the dots go out as its patience does), the paws it has left, and the
  /// scratches it leaves.
  static void pounce(Canvas c, GameEngine g, bool still, bool mirrored) {
    if (!g.screenMode || !PixelStage.active || g.resolvingBoss) return;
    final at = g.position, r = g.screenRect;
    if (g.crouching) {
      const dots = 36;
      final can = g.pounces >= 1;
      final edge = Paint()
        ..isAntiAlias = false
        ..color = PixelStage.ink.withValues(alpha: .75);
      final lamp = Paint()
        ..isAntiAlias = false
        ..color = can ? PixelStage.gold : const Color(0xFFA094B0);
      for (var i = 0; i < (dots * g.crouch).ceil(); i++) {
        final a = -math.pi / 2 + i * 2 * math.pi / dots;
        final spot = at + Offset(math.cos(a), math.sin(a)) * CatPounce.reach;
        c.drawRect(
          Rect.fromCenter(center: spot, width: 4 * _dot, height: 4 * _dot),
          edge,
        );
        c.drawRect(
          Rect.fromCenter(center: spot, width: 2 * _dot, height: 2 * _dot),
          lamp,
        );
      }
    }
    for (final m in g.pounceMarks) {
      final t = m.age / PounceTrace.life;
      if (m.mark == PounceMark.puff) {
        PixelInk.ring(c, m.position, 8 + 14 * t, PixelShots.violet, width: 2);
      } else if (m.mark == PounceMark.burst) {
        for (final q in const [1.0, .7]) {
          PixelInk.ring(
            c,
            m.position,
            ShadeCat.blast * q * (still ? 1 : math.sqrt(t)),
            PixelShots.violet,
            width: 4 - 2 * t,
          );
        }
      } else if (m.mark == PounceMark.land) {
        PixelInk.ring(c, m.position, 26 + 34 * t, _white, width: 2);
      } else if (m.mark == PounceMark.claw) {
        // three claws, raked down from the right
        final from = still ? 0.0 : math.max(0.0, t * 1.6 - .6);
        final to = still ? 1.0 : math.min(1.0, t * 2.5);
        for (var i = -1; i < 2; i++) {
          final top = m.position + Offset(24.0 + i * 15, -30.0 + i * 5);
          const way = Offset(-44, 58);
          PixelInk.line(
            c,
            top + way * from,
            top + way * to,
            _white,
            width: i == 0 ? 4 : 3,
          );
        }
      }
    }
    // the robot pounces as often as it likes
    if (g.titanActive) return;
    final left = g.pounces, whole = left.floor();
    // just about to be ready again: it winks
    final wink = !still && left - whole > .9;
    // clear of the parts on the craft
    final aside = g.deck == null ? 23 : 28;
    final x = (at.dx + (mirrored ? 1 : -1) * aside * _dot).clamp(
      r.left + 5 * _dot,
      r.right - 5 * _dot,
    );
    for (var i = 0; i < g.pounceMax; i++) {
      PixelStage.sprite(
        c,
        i < whole
            ? const ['pounce', 'pounce-1', 'pounce-2'][g.catWay.index]
            : i == whole && wink
            ? 'pounce-lit'
            : 'pounce-empty',
        Offset(x, at.dy + (10 - i * 9.0) * _dot),
      );
    }
  }

  /// Over the planes: falling things, yarn and the wind.
  static void over(Canvas c, GameEngine g, bool still) {
    if (!g.screenMode || !PixelStage.active) return;
    for (final k in g.keeps) {
      if (k.state != KeepState.falling) continue;
      _keep(c, k.keep, k.position, still);
      if (still || (PixelStage.clock * 4).floor().isEven) {
        PixelInk.ring(
          c,
          k.position,
          40,
          PixelStage.gold,
          width: 2,
          glow: false,
        );
      }
    }
    for (final y in g.yarns) {
      if (y.back && !still) {
        final v = y.velocity / math.max(1, y.velocity.distance);
        for (var i = 1; i < 4; i++) {
          PixelInk.disc(
            c,
            y.position - v * (15.0 * i),
            11 - i * 2.5,
            PixelStage.growth,
            fill: .8 - i * .2,
            rim: false,
          );
        }
      }
      PixelStage.sprite(
        c,
        y.football
            ? 'keep-ball'
            : y.back
            ? 'yarn-back'
            : y.toy
            ? 'yarn-toy'
            : 'yarn',
        y.position,
        time: still ? 0 : y.age,
      );
    }
    if (g.zoomies > 0) _zoom(c, g, still);
    if (g.gust.distance > 8 && !still) {
      final way = g.gust.dx.sign;
      final strong = (g.gust.distance / 100).clamp(0.0, 1.0);
      final r = g.screenRect;
      for (var i = 0; i < 12; i++) {
        final run = (PixelStage.clock * (1.1 + i % 3 * .3) + i * .29) % 1;
        final x = way > 0 ? r.left + r.width * run : r.right - r.width * run;
        final y = r.top + r.height * ((i * 7 % 12 + .5) / 12);
        PixelInk.line(
          c,
          Offset(x, y),
          Offset(x + way * (34 + i % 4 * 12), y),
          _white,
          opacity: .55 * strong * math.sin(run * math.pi),
        );
      }
    }
  }
}
