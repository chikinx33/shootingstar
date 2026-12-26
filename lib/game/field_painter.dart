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
    final bottom = g.screenOrigin + Offset(210, g.viewportHeight);
    PixelStage.sprite(
      c,
      PixelStage.night ? 'eaves-night' : 'eaves-day',
      bottom - const Offset(0, 5.5 * _dot),
    );
    for (var i = 0; i < g.keeps.length; i++) {
      final k = g.keeps[i], home = g.keepHome(k);
      PixelStage.sprite(c, 'mat-$i', home + const Offset(0, 5 * _dot));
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

  static void _keep(Canvas c, Keep k, Offset at, bool still) =>
      PixelStage.sprite(
        c,
        'keep-${k.name}',
        at,
        time: still ? 0 : PixelStage.clock,
      );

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
            : 'yarn',
        y.position,
        time: still ? 0 : y.age,
      );
    }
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
