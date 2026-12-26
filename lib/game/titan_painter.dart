import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/pixel_ink.dart';
import '../art/pixel_stage.dart';
import '../art/ship_sprite_art.dart';
import 'engine.dart';
import 'pixel_shots.dart';

/// Draws the grand merge (titan.dart): the scene in which the pieces come
/// together, and the robot on the field.
abstract final class TitanPainter {
  static const _dot = PixelStage.cell;
  static const _night = Color(0xFF0D1036), _deep = Color(0xFF161A50);
  static const _white = Color(0xFFFDFEFF), _lit = Color(0xFFFFE24E);

  /// What the craft carries right now is what the robot carries.
  static Set<String> _hidden(GameEngine g) => {
    ...ShipSpriteArt.hiddenFor(g.moduleLoadout),
    ...g.detachedLayers,
  };

  static int _hull(GameEngine g) => g.shipIndex.clamp(0, 2);

  // ------------------------------------------------------------- the field

  /// The robot in place of the craft [at].
  static void robot(Canvas c, GameEngine g, Offset at, bool still) {
    final t = g.combatTime, hull = _hull(g);
    final left = g.ultimateRemaining;
    if (!still) {
      final bob = (math.sin(t * 5) * 1.4).roundToDouble() * _dot;
      at += Offset(0, bob);
      if (g.crouching) {
        final side = (g.crouch * 11).floor().isEven ? 1.0 : -1.0;
        at += Offset(side, 3) * _dot;
      }
    }
    PixelStage.titan(
      c,
      hull,
      at + const Offset(9, 12) * 1.5,
      time: t,
      look: ShipSpriteArt.look,
      hidden: _hidden(g),
      silhouette: PixelStage.shadowInk,
      shift: (id) =>
          id == 'body' || id == 'legs' || id == 'head' ? Offset.zero : null,
    );
    for (final x in const [-9.0, 9.0]) {
      PixelStage.sprite(
        c,
        'titan-flame',
        at + Offset(x, 33) * _dot,
        time: still ? 0 : t + x,
      );
    }
    final out = {for (final p in g.titanPaws) p.side};
    // the last second and a half it blinks
    final wink = left < 1.5 && !still && (left * 9).floor().isEven;
    PixelStage.titan(
      c,
      hull,
      at,
      time: still ? 0 : t,
      look: ShipSpriteArt.look,
      hidden: _hidden(g),
      bare: g.resolvingBoss
          ? const {}
          : {if (out.contains(-1)) 'arm_l', if (out.contains(1)) 'arm_r'},
      shift: (id) => _lean(id, still ? 0 : g.bank),
      flash: wink ? (_) => .55 : null,
    );
    chicks(c, g, at, still ? 0 : t);
  }

  /// Turning: the head leads, the wings trail.
  static Offset _lean(String id, double bank) {
    final by = switch (id) {
      'head' => 2.0,
      'wings' || 'tail' || 'rear_gun' => -2.0,
      'missile_l' || 'missile_r' || 'legs' => -1.0,
      _ => 0.0,
    };
    return Offset((bank.clamp(-1.0, 1.0) * by).roundToDouble() * _dot, 0);
  }

  /// The two chicks of the flight ride on its shoulders, cheering.
  static void chicks(
    Canvas c,
    GameEngine g,
    Offset at,
    double time, {
    double k = 1,
    double Function(int i)? drop,
  }) {
    final crew = g.squad.tail.take(2).toList();
    for (var i = 0; i < crew.length; i++) {
      final side = i == 0 ? -1.0 : 1.0;
      final hop = ((time * 4 + i * .5) % 1) < .3 ? 2.0 : 0.0;
      PixelStage.sprite(
        c,
        'pet-${crew[i].kind.clamp(0, ChickJob.values.length - 1)}',
        at +
            Offset(side * 28 * k, (-19 - hop) * k + (drop?.call(i) ?? 0)) *
                _dot,
        time: time,
        scale: k,
      );
    }
  }

  /// The paws in the air, over the planes.
  static void paws(Canvas c, GameEngine g, bool still) {
    if (!g.titanUp || g.resolvingBoss) return;
    for (final p in g.titanPaws) {
      final from = g.titanShoulder(p.side), way = p.goal - from;
      final a = p.age < TitanPaw.out
          ? p.age / TitanPaw.out
          : 1 - (p.age - TitanPaw.out) / TitanPaw.back;
      final far = a.clamp(0.0, 1.0);
      final tip = Offset.lerp(from, p.goal, p.landed ? far * far : far)!;
      final unit = way.distance < 1 ? const Offset(0, -1) : way / way.distance;
      if (!still) {
        // its rocket burns behind it on the way out, puffs on the way back
        for (var i = 1; i < 6; i++) {
          final at = tip - unit * (18.0 + i * 11);
          if ((at - from).distance > (tip - from).distance) break;
          PixelInk.disc(
            c,
            at,
            (p.landed ? 5.0 : 13.0) - i * (p.landed ? .6 : 1.8),
            p.landed ? _white : (i < 3 ? _lit : PixelShots.orange),
            fill: .95,
            rim: false,
            glow: 0,
          );
        }
      }
      final turn = math.atan2(unit.dx, -unit.dy);
      final w = ((turn / (math.pi / 8)).round() % 16 + 16) % 16;
      PixelStage.sprite(
        c,
        'titan-fist-$w',
        tip,
        white: p.landed && p.age < TitanPaw.out + .05 ? .7 : 0,
      );
    }
  }

  /// The rings of a stomp.
  static void marks(Canvas c, GameEngine g, bool still) {
    for (final m in g.titanMarks) {
      final t = (m.age / TitanMark.life).clamp(0.0, 1.0);
      final open = still ? 1.0 : 1 - (1 - t) * (1 - t) * (1 - t);
      for (final (q, color, w) in const [
        (1.0, _lit, 5.0),
        (.82, _white, 3.0),
        (.6, PixelShots.orange, 2.0),
      ]) {
        final width = (w * (1 - t)).ceilToDouble();
        PixelInk.ring(c, m.position, m.radius * q * open, color, width: width);
      }
      if (still) continue;
      // clods thrown up all round
      for (var i = 0; i < 14; i++) {
        final a = i * math.pi / 7 + .2;
        final far = m.radius * (.35 + .75 * open) * (i.isEven ? 1 : .8);
        final up = math.sin(t * math.pi) * (i.isEven ? 30 : 18);
        final side = ((1 - t) * (i.isEven ? 5 : 3)).ceil() * _dot;
        c.drawRect(
          Rect.fromCenter(
            center:
                m.position +
                Offset(math.cos(a) * far, math.sin(a) * far * .8 - up),
            width: side,
            height: side,
          ),
          Paint()
            ..isAntiAlias = false
            ..color = i % 3 == 0 ? _lit : const Color(0xFFE6CDBC),
        );
      }
    }
  }

  /// Falling apart: the pieces fly off and the craft is itself again.
  static void leaving(Canvas c, GameEngine g, Offset at, bool still) {
    if (g.titanLeave <= 0 || still) return;
    final t = 1 - g.titanLeave / TitanCat.titanLeaveSeconds;
    // dots do not fade: they flicker out
    if (t > .5 && (t * 24).floor().isEven) return;
    PixelStage.titan(
      c,
      _hull(g),
      at,
      time: g.combatTime,
      look: ShipSpriteArt.look,
      hidden: _hidden(g),
      shift: (id) => id == 'body'
          ? (t < .18 ? Offset.zero : null)
          : _from(id) * (150 * (1 - (1 - t) * (1 - t))),
      flash: (_) => t < .18 ? 1 : 0,
    );
  }

  /// Sparks on their way to the gauge.
  static void motes(Canvas c, GameEngine g, bool still) {
    if (still) return;
    for (final m in g.chargeMotes) {
      if (m.age < 0) continue;
      final t = m.age / ChargeMote.life;
      for (var i = 0; i < 4; i++) {
        final k = (t - i * .06).clamp(0.0, 1.0);
        final bend = Offset(math.sin(k * math.pi) * 46, 0);
        final at = Offset.lerp(m.from, g.position, k * k)! + bend;
        final size = (i == 0 ? 4 : 3 - i * .5).ceil() * _dot;
        c.drawRect(
          Rect.fromCenter(center: at, width: size, height: size),
          Paint()
            ..isAntiAlias = false
            ..color = i == 0 ? _white : _lit,
        );
      }
    }
  }

  // ------------------------------------------------------------- the scene

  /// Where a piece comes from.
  static Offset _from(String id) => switch (id) {
    'legs' => const Offset(0, 1),
    'wings' => const Offset(0, -1),
    'tail' || 'rear_gun' => const Offset(.8, .7),
    'missile_l' => const Offset(-.8, -.7),
    'missile_r' => const Offset(.8, -.7),
    'arm_l' || 'gun_l' => const Offset(-1, 0),
    'arm_r' || 'gun_r' => const Offset(1, 0),
    'head' => const Offset(0, -1),
    _ => Offset.zero,
  };

  static double _lock(TitanScene s, String id) => switch (id) {
    'legs' => s.legs,
    'wings' || 'tail' || 'rear_gun' || 'missile_l' || 'missile_r' => s.back,
    'arm_l' || 'gun_l' => s.left,
    'arm_r' || 'gun_r' => s.right,
    'head' => s.head,
    _ => s.rise,
  };

  /// Over everything, in screen coordinates ([size] is the visible field).
  static void scene(Canvas c, GameEngine g, Size size, bool still) {
    final s = g.titanScene;
    if (s == null) return;
    final a = s.age, hull = _hull(g);
    final home = g.position - g.camera;
    final middle = Offset(size.width / 2, size.height * .5);
    if (a >= s.fall) {
      // down it comes, its shadow growing under it
      final t = ((a - s.fall) / (s.slam - s.fall)).clamp(0.0, 1.0);
      c.drawRect(
        Offset.zero & size,
        Paint()..color = _night.withValues(alpha: .5 * (1 - t * t)),
      );
      c.drawOval(
        Rect.fromCenter(
          center: home + const Offset(0, 100),
          width: 60 + 130 * t,
          height: 24 + 44 * t,
        ),
        Paint()
          ..isAntiAlias = false
          ..color = _night.withValues(alpha: .6),
      );
      final from = Offset(home.dx, -170);
      final at = still ? home : Offset.lerp(from, home, t * t)!;
      for (final x in still ? const <double>[] : const [-26.0, -9.0, 9, 26]) {
        _rain(c, at + Offset(x * _dot, -58 * _dot), 60 + x.abs() * 2, _white);
      }
      PixelStage.titan(
        c,
        hull,
        at,
        time: a,
        look: ShipSpriteArt.look,
        hidden: _hidden(g),
      );
      return;
    }
    // night falls over the battle
    final veil = a >= s.leap
        ? 1 - .42 * (a - s.leap) / (s.fall - s.leap)
        : math.min(1.0, a / .16);
    c.drawRect(
      Offset.zero & size,
      Paint()..color = _night.withValues(alpha: .86 * veil),
    );
    final lit = a >= s.eyes;
    if (lit && a < s.leap) _rays(c, middle, size, a - s.eyes, hull, still);
    if (!still) _wind(c, size, a, veil);
    if (a < s.rise) {
      _rise(c, g, home, middle, a / s.rise, still);
      return;
    }
    // out through the top of the picture
    final leap = ((a - s.leap) / (s.fall - s.leap)).clamp(0.0, 1.0);
    final crouch = a > s.leap - .12 && a < s.leap ? 5 * _dot : 0.0;
    final hit = _kick(s, a);
    final at =
        middle +
        Offset(0, crouch + hit * _dot - leap * leap * (size.height + 200));
    if (leap > 0 && !still) {
      for (final x in const [-40.0, -16.0, 16, 40]) {
        _rain(c, at + Offset(x * _dot, 200), 170 - x.abs() * 2, _lit);
      }
    }
    if (a >= s.legs) {
      for (final x in const [-18.0, 18.0]) {
        PixelStage.sprite(
          c,
          'titan-flame',
          at + Offset(x, 66) * _dot,
          time: still ? 0 : a + x,
          scale: 2,
        );
      }
    }
    PixelStage.titan(
      c,
      hull,
      at,
      big: true,
      time: still ? 0 : a,
      look: ShipSpriteArt.look,
      hidden: _hidden(g),
      shift: (id) {
        final way = s.way(_lock(s, id));
        if (way <= 0) return null;
        if (way >= 1 || still) return Offset.zero;
        // slow off the mark, slamming home
        return _from(id) * ((1 - way * way * way) * size.height * .75);
      },
      flash: (id) {
        final since = a - _lock(s, id);
        if (since >= 0 && since < .1) return 1;
        return a >= s.head && a < s.eyes ? .35 : 0;
      },
    );
    if (!still) {
      for (final id in const ['legs', 'wings', 'arm_l', 'arm_r', 'head']) {
        _sparks(c, at + _joint(id) * _dot, a - _lock(s, id), _from(id));
      }
    }
    if (lit) {
      _glint(c, at, a - s.eyes, still);
      chicks(
        c,
        g,
        at,
        still ? 0 : a,
        k: 2,
        // up from below, one after the other
        drop: (i) {
          final t = ((a - s.eyes - .06 - i * .1) / .22).clamp(0.0, 1.0);
          return still ? 0 : (1 - t) * 190 - math.sin(t * math.pi) * 26;
        },
      );
    }
  }

  /// The craft climbs to the middle, doubles, and goes white.
  static void _rise(
    Canvas c,
    GameEngine g,
    Offset home,
    Offset middle,
    double t,
    bool still,
  ) {
    final k = 1 - (1 - t) * (1 - t);
    final at = Offset.lerp(home, middle, k)!;
    final twice = t > .45;
    if (!still) {
      for (var i = 0; i < 3; i++) {
        final r = (1 - (t + i / 3) % 1) * 150 + 30;
        PixelInk.ring(c, at, r, i.isEven ? _lit : _white, width: 2);
      }
    }
    c.save();
    c.translate(at.dx, at.dy);
    ShipSpriteArt.paint(
      c,
      ShipSpriteArt.shipFor(g.shipIndex),
      Offset.zero,
      shipCombatSide * (twice ? 2 : 1),
      time: g.atmosphereTime,
      hidden: _hidden(g),
      look: ShipSpriteArt.look,
      flash: t > .7
          ? 1
          : (t * 14).floor().isEven
          ? .5
          : 0,
    );
    c.restore();
  }

  /// A lock pushes the whole robot a little.
  static double _kick(TitanScene s, double a) {
    for (final (at, by) in [
      (s.legs, -4.0),
      (s.back, 3.0),
      (s.left, 2.0),
      (s.right, 2.0),
      (s.head, 6.0),
    ]) {
      final since = a - at;
      if (since < 0 || since > .12) continue;
      return (by * (1 - since / .12)).roundToDouble();
    }
    return 0;
  }

  /// Where a piece meets the chest, in dots of the big picture.
  static Offset _joint(String id) => switch (id) {
    'legs' => const Offset(0, 28),
    'wings' => const Offset(0, -22),
    'arm_l' => const Offset(-32, -10),
    'arm_r' => const Offset(32, -10),
    _ => const Offset(0, -26),
  };

  static void _sparks(Canvas c, Offset at, double since, Offset from) {
    if (since < 0 || since > .34) return;
    final t = since / .34;
    PixelInk.ring(c, at, 24 + 110 * t, _white, width: (4 * (1 - t)).ceil() * 1);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + .26;
      final far = (30 + (i % 3) * 26) + 130 * (1 - (1 - t) * (1 - t));
      final side = ((1 - t) * (i.isEven ? 6 : 4)).ceil() * _dot;
      c.drawRect(
        Rect.fromCenter(
          center: at + Offset(math.cos(a), math.sin(a)) * far,
          width: side,
          height: side,
        ),
        Paint()
          ..isAntiAlias = false
          ..color = i % 3 == 0 ? _white : (i.isEven ? _lit : PixelShots.orange),
      );
    }
  }

  /// Light behind the robot, turning slowly.
  static void _rays(
    Canvas c,
    Offset at,
    Size size,
    double t,
    int hull,
    bool still,
  ) {
    final reach = size.height * math.min(1.0, .3 + t * 5);
    final spin = still ? 0.0 : t * .5;
    // colors the cat itself does not wear
    final (dim, bright) = const [
      (Color(0xFF23408C), Color(0xFF2F9FC4)),
      (Color(0xFF8C2F5E), Color(0xFFF08A4B)),
      (Color(0xFF7A3A9C), Color(0xFFE2609A)),
    ][hull];
    for (final (from, color) in [(0.0, dim), (.09, bright)]) {
      final path = Path();
      for (var i = 0; i < 12; i++) {
        final a = spin + i * math.pi / 6;
        path
          ..moveTo(at.dx, at.dy)
          ..lineTo(
            at.dx + math.cos(a + from) * reach,
            at.dy + math.sin(a + from) * reach,
          )
          ..lineTo(
            at.dx + math.cos(a + .32 - from) * reach,
            at.dy + math.sin(a + .32 - from) * reach,
          )
          ..close();
      }
      c.drawPath(
        path,
        Paint()
          ..isAntiAlias = false
          ..color = color,
      );
    }
  }

  /// Streaks rushing down past the climbing robot.
  static void _wind(Canvas c, Size size, double a, double veil) {
    if (veil <= .3) return;
    final rows = size.height / _dot;
    for (var i = 0; i < 26; i++) {
      final x = (i * 53 % PixelStage.columns).toDouble();
      final long = 10.0 + i % 5 * 7;
      final y = (i * 97 + a * (420 + i % 4 * 130)) % (rows + long * 2) - long;
      c.drawRect(
        Rect.fromLTWH(x * _dot, y * _dot, _dot, long * _dot),
        Paint()
          ..isAntiAlias = false
          ..color = i % 4 == 0 ? const Color(0xFF8FD8F0) : _deep,
      );
    }
  }

  static void _rain(Canvas c, Offset top, double long, Color color) =>
      c.drawRect(
        Rect.fromLTWH(top.dx, top.dy - long, _dot * 2, long),
        Paint()
          ..isAntiAlias = false
          ..color = color,
      );

  /// The eyes come on: a star over each.
  static void _glint(Canvas c, Offset at, double t, bool still) {
    if (still || t > .4) return;
    final arm = (math.sin(t / .4 * math.pi) * 15).roundToDouble();
    final paint = Paint()
      ..isAntiAlias = false
      ..color = _white;
    for (final x in const [-15.0, 15.0]) {
      final eye = at + Offset(x, -46) * _dot;
      for (final (w, h) in [
        (arm * 2 + 1, 1.0),
        (1.0, arm * 2 + 1),
        (arm * .8 + 1, 3.0),
        (3.0, arm * .8 + 1),
      ]) {
        c.drawRect(
          Rect.fromCenter(center: eye, width: w * _dot, height: h * _dot),
          paint,
        );
      }
    }
  }
}
