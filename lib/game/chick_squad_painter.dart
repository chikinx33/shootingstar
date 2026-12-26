import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/menu_art.dart';
import '../art/pixel_ink.dart';
import '../art/pixel_stage.dart';
import '../l10n/app_language.dart';
import 'engine.dart';
import 'pixel_shots.dart';

/// The chicks on the field (chick_squad.dart): those waiting on a cloud
/// parachute with an SOS flag, the tail behind the craft, and what they do
/// to help — always with a hop and a shout, so it is plain who did it.
abstract final class ChickSquadPainter {
  static const _size = 40.0, _dot = PixelStage.cell;
  static const _plate = PixelStage.bandEdge;
  static const _cream = Color(0xFFFFF1D8), _pink = Color(0xFFFF9AA6);

  static void paint(Canvas canvas, GameEngine game, {bool reduced = false}) {
    final s = game.squad;
    if (s.chicks.isEmpty) return;
    for (final n in s.naps) {
      _nap(canvas, n, reduced);
    }
    _sentry(canvas, game, reduced);
    if (s.cheer > 0) _cheer(canvas, game, reduced);
    if (s.bandage > 0) _bandage(canvas, game, reduced);
    for (final g in s.glares) {
      PixelShots.lightning(
        canvas,
        g.from,
        g.to,
        2.2,
        _pink,
        (g.age * 30).floor() + 3,
        opacity: 1 - g.age / ChickGlare.life * .6,
      );
    }
    // the tail, back to front so the leader sits on top
    // (two of them ride the robot while there is one)
    final riding = game.titanActive && PixelStage.active ? 2 : 0;
    for (final c in s.tail.skip(riding).toList().reversed) {
      _helper(canvas, game, c, reduced);
    }
    for (final c in s.chicks) {
      if (c.state == ChickState.waiting) _waiting(canvas, game, c, reduced);
    }
  }

  /// The whole field lit up for a blink.
  static void flash(Canvas canvas, GameEngine game, bool reduced) {
    final glow = game.squad.of(ChickJob.glow);
    if (glow == null || game.squad.flash <= 0) return;
    final t = 1 - glow.cry / ChickSquad.cryTime;
    if (glow.cry <= 0 || t > .35) return;
    canvas.drawRect(
      game.screenRect.inflate(60),
      Paint()
        ..color = const Color(0xFFFFF8C8)
            .withValues(alpha: (reduced ? .15 : .4) * (1 - t / .35)),
    );
  }

  static void _chick(Canvas canvas, Chick c, Offset at) => MenuArt.paint(
    canvas,
    'pet-${c.kind.clamp(0, ChickJob.values.length - 1)}',
    Rect.fromCenter(center: at, width: _size, height: _size),
  );

  static void _helper(Canvas canvas, GameEngine g, Chick c, bool reduced) {
    final k = 1 - c.cry / ChickSquad.cryTime;
    // two quick hops while it shouts
    final hop = reduced || c.cry <= 0 || k > .6
        ? 0.0
        : math.sin(k / .6 * math.pi * 2).abs() * 5 * _dot;
    var at = c.position - Offset(0, hop);
    if (c.fright > 0 && !reduced) {
      final f = c.fright / ChickSquad.frightTime;
      at += Offset((c.fright * 30).floor().isEven ? _dot : -_dot, 0);
      MenuArt.paint(
        canvas,
        'chick-feathers',
        Rect.fromCenter(
          center: at - const Offset(0, 6),
          width: 64 - 30 * f,
          height: 64 - 30 * f,
        ),
        opacity: f,
      );
    }
    _chick(canvas, c, at);
    if (c.job.rest > 0 && c.rest > 0 && c.trip == null) {
      PixelStage.bar(
        canvas,
        c.position + const Offset(0, _size / 2 + 5),
        26,
        1 - c.rest / c.job.rest,
        _cream,
      );
    }
    if (c.cry <= 0) return;
    // beside the chick, the second one's on the other side
    final side = g.squad.tail.indexOf(c).isEven ? -1.0 : 1.0;
    final r = g.screenRect;
    PixelStage.text(
      canvas,
      tr(c.job.cry),
      Offset(
        (at.dx + side * 52).clamp(r.left + 40, r.right - 40),
        at.dy - 6 - (reduced ? 0 : 10 * k),
      ),
      c.job == ChickJob.sleepy
          ? const Color(0xFF8FD8F0)
          : const Color(0xFFFFE86A),
      opacity: k < .85 ? 1 : 0,
    );
  }

  /// Everything in here is drowsy.
  static void _nap(Canvas canvas, ChickNap n, bool reduced) {
    const blue = Color(0xFF8FD8F0);
    final t = n.life / n.total, open = math.min(1.0, (1 - t) * 8);
    PixelInk.disc(
      canvas,
      n.at,
      n.radius * open,
      blue,
      fill: .16 * math.min(1, t * 4),
      rim: false,
    );
    PixelInk.ring(
      canvas,
      n.at,
      n.radius * open,
      blue,
      width: 2,
      opacity: math.min(1, t * 4),
      glow: false,
    );
    if (reduced) return;
    for (var i = 0; i < 3; i++) {
      final up = (n.life * .9 + i / 3) % 1;
      PixelStage.text(
        canvas,
        'z',
        n.at + Offset((i - 1) * 58.0, -30 + 60 * up),
        blue,
        opacity: t < .2 ? 0 : 1,
      );
    }
  }

  /// Who is about to come: its face on a little sign that points the way
  /// in. Without the sign it would read as one already here.
  static void _sentry(Canvas canvas, GameEngine g, bool reduced) {
    final r = g.screenRect;
    final paint = Paint()..isAntiAlias = false;
    double snap(double v) => (v / _dot).round() * _dot;
    for (final m in g.sentryMarks) {
      final thief = m.job == FoeJob.thief;
      final hop = reduced ? 0 : (g.combatTime * (3 + 5 * m.near)).floor() % 2;
      final x = snap(r.left + m.x), y = snap(r.top + 152) + hop * _dot;
      final color = thief ? PixelStage.low : PixelStage.gold;
      void box(num left, num top, num width, num height, Color c) =>
          canvas.drawRect(
            Rect.fromLTWH(
              x + left * _dot,
              y + top * _dot,
              width * _dot,
              height * _dot,
            ),
            paint..color = c,
          );

      // the sign with cut corners, a rim, and the arrow under it
      box(-15, -11, 30, 22, PixelStage.ink);
      box(-14, -12, 28, 24, PixelStage.ink);
      box(-14, -10, 28, 20, color);
      box(-13, -11, 26, 22, color);
      box(-13, -10, 26, 20, _plate);
      for (var i = 0; i < 5; i++) {
        box(i - 6, 12 + i, 12 - i * 2, 1, PixelStage.ink);
        if (i < 4) box(i - 4, 11 + i, 8 - i * 2, 1, color);
      }
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(x - 13 * _dot, y - 10 * _dot, 26 * _dot, 17 * _dot),
        doAntiAlias: false,
      );
      PixelStage.sprite(canvas, m.job.sprite, Offset(x, y - 1.5 * _dot));
      canvas.restore();
      // the time left runs out along the bottom
      box(-11, 8, math.max(1, (22 * (1 - m.near)).round()), 1, color);
    }
  }

  /// Little arrows rising round the craft while it is cheered on.
  static void _cheer(Canvas canvas, GameEngine g, bool reduced) {
    final fade = math.min(1.0, g.squad.cheer * 2);
    for (var i = 0; i < 4; i++) {
      final t = reduced ? .5 : (g.combatTime * 1.5 + i * .27) % 1;
      final at =
          g.position + Offset(const [-46.0, 40.0, -34.0, 50.0][i], 34 - 70 * t);
      final a = fade * (t < .15 ? t / .15 : 1 - (t - .15) / .85);
      for (final side in const [-8.0, 8.0]) {
        PixelInk.line(
          canvas,
          at + Offset(side, 8),
          at,
          PixelStage.gold,
          width: 3,
          opacity: a,
        );
      }
    }
  }

  static void _bandage(Canvas canvas, GameEngine g, bool reduced) {
    final last = g.squad.bandage < .4;
    if (last && !reduced && (g.squad.bandage * 16).floor().isEven) return;
    PixelInk.ring(canvas, g.position, 50, _pink, width: 3, glow: false);
    PixelInk.ring(canvas, g.position, 46, _cream, width: 1, glow: false);
    PixelStage.sprite(canvas, 'item-plus', g.position + const Offset(0, -50));
  }

  static void _waiting(Canvas canvas, GameEngine game, Chick c, bool reduced) {
    final t = game.combatTime;
    final bob = reduced ? 0.0 : math.sin(t * 2.4 + c.kind) * 4;
    final at = c.position + Offset(0, bob);
    // the cloud parachute (its strings meet just above the chick)
    MenuArt.paint(
      canvas,
      'chick-chute',
      Rect.fromCenter(center: at + const Offset(0, -42), width: 46, height: 42),
    );
    // the tether line and the donut gauge while the craft is in reach
    if (c.inReach) {
      PixelInk.line(
        canvas,
        game.position,
        at,
        const Color(0xFFFFE07A),
        opacity: .85,
      );
    }
    _chick(canvas, c, at);
    // SOS flag beside it
    MenuArt.paint(
      canvas,
      'chick-sos',
      Rect.fromCenter(center: at + const Offset(37, -8), width: 22, height: 22),
    );
    if (!c.inReach && c.rescue <= 0) return;
    PixelInk.ring(
      canvas,
      at,
      27,
      const Color(0xFF9FE2FF),
      opacity: .45,
      glow: false,
    );
    PixelInk.arc(
      canvas,
      at,
      27,
      -math.pi / 2,
      math.pi * 2 * c.rescue,
      const Color(0xFFFFD447),
      width: 2,
      opacity: c.inReach ? 1 : .6,
    );
  }
}
