import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/pixel_fx.dart';
import '../art/pixel_ink.dart';
import 'engine.dart';
import 'world_art.dart';
import 'combat_vfx.dart';

abstract final class ResolutionVfx {
  static void absorption(
    Canvas c,
    GameEngine g,
    bool reduced, {
    required void Function(Canvas, Offset, double) crystal,
  }) {
    // Every XP-bearing crystal remains visible; only duplicate trails are reduced.
    var index = 0;
    for (final mote in g.absorbingCrystals) {
      final p = (mote.age / mote.duration).clamp(0.0, 1.0);
      if (!reduced && index++ % 3 == 0) {
        final direction = g.position - mote.position;
        final tail =
            direction / math.max(1, direction.distance) * (12 + p * 18);
        PixelInk.line(
          c,
          mote.position - tail,
          mote.position,
          CombatVfx.cyan,
          opacity: .6,
          tone: 3,
        );
      }
      crystal(c, ExperienceCrystal.at(mote.position, mote.value), 0);
    }
    if (g.collectingMagnet) {
      CombatVfx.ring(
        c,
        g.position,
        26 + math.sin(g.atmosphereTime * 12) * 4,
        CombatVfx.cyan,
        .8,
        width: 3,
      );
    }
  }

  static void boss(Canvas c, GameEngine g, bool reduced) {
    final scene = g.bossResolution;
    if (scene == null) return;
    final t = scene.time, foe = scene.foe;
    for (var n = 0; n < scene.bursts; n++) {
      final phase = (t - (n + 1) * .145) / .55;
      if (phase < 0 || phase > 1) continue;
      final angle = n * 2.39996;
      final at =
          foe.position +
          Offset(math.cos(angle), math.sin(angle)) *
              foe.radius *
              (.2 + (n % 4) * .23);
      final size = const [9.0, 13.0, 20.0, 13.0][n % 4];
      PixelFx.draw(
        c,
        size > 9 ? 'boom-fire-20' : 'boom-fire-9',
        at,
        progress: phase,
        scale: size / (size > 9 ? 20 : 9),
      );
    }
    if (t < BossResolution.breakupAt) {
      final strength = reduced ? 0.0 : 2 + t * 2;
      final shake = Offset(
        math.sin(t * 87) * strength,
        math.cos(t * 63) * strength,
      );
      c.save();
      c.translate(foe.position.dx + shake.dx, foe.position.dy + shake.dy);
      c.rotate(scene.rotation + (reduced ? 0 : math.sin(t * 27) * .035));
      WorldArt.boss(c, foe, g.worldIndex, g.atmosphereTime);
      c.restore();
      CombatVfx.ring(
        c,
        foe.position,
        foe.radius * (1.1 + t * .3),
        CombatVfx.gold,
        .65,
        width: 3,
      );
    } else {
      final age = t - BossResolution.breakupAt;
      if (age < .65) {
        PixelFx.draw(c, 'boom-fire-42', foe.position, progress: age / .65);
        PixelFx.draw(c, 'boom-plasma-20', foe.position, progress: age / .8);
      }
      final fade = (1 - age / 1.7).clamp(0.0, 1.0);
      if (fade <= 0) return;
      final diameter = foe.radius * 2.7;
      // The boss's own raster artwork breaks into twelve independent pieces.
      // Each clip paints the same source at native aspect, never generic debris.
      for (var i = 0; i < 12; i++) {
        final tile = Rect.fromLTWH(
          -diameter / 2 + i % 4 * diameter / 4,
          -diameter / 2 + i ~/ 4 * diameter / 3,
          diameter / 4,
          diameter / 3,
        );
        final direction = tile.center / math.max(1, tile.center.distance);
        final distance = age * (85 + i % 4 * 28);
        c.save();
        c.translate(
          foe.position.dx + direction.dx * distance,
          foe.position.dy + direction.dy * distance + age * age * 35,
        );
        c.rotate(scene.rotation);
        c.translate(tile.center.dx, tile.center.dy);
        c.rotate((i.isEven ? 1 : -1) * age * (reduced ? .2 : 1.8));
        c.scale(.6 + fade * .4);
        c.translate(-tile.center.dx, -tile.center.dy);
        c.clipRect(tile);
        WorldArt.boss(c, foe, g.worldIndex, g.atmosphereTime);
        c.restore();
        if (!reduced) {
          PixelInk.line(
            c,
            foe.position + direction * distance,
            foe.position + direction * math.max(0, distance - 28),
            CombatVfx.gold,
            opacity: fade * .6,
            tone: 3,
          );
        }
      }
    }
  }

  static Offset heroPosition(GameEngine g) {
    final progress = g.bossResolution?.departure ?? 0;
    final distance = g.position.dy - g.camera.dy + 100;
    return g.position - Offset(0, distance * progress * progress);
  }

  static void flash(Canvas c, GameEngine g, bool reduced) {
    final t = g.bossResolution?.time;
    if (t == null || reduced) return;
    final p = t - BossResolution.breakupAt;
    if (p >= 0 && p < .26) {
      c.drawRect(
        Rect.fromLTWH(g.camera.dx, g.camera.dy, 420, g.viewportHeight),
        Paint()
          ..color = const Color(0xFFFFF6D8)
              .withValues(alpha: (1 - p / .26) * .6),
      );
    }
  }
}
