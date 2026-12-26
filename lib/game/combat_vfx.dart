import '../l10n/app_language.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/pixel_fx.dart';
import '../art/pixel_ink.dart';
import '../art/pixel_stage.dart';
import 'combat_cues.dart';
import 'engine.dart';

/// Layered motion over the shared raster art, as pixel effects since v12.18.
/// All positions are world positions. No blur/saveLayer or random sampling
/// in the per-frame path.
abstract final class CombatVfx {
  static const cyan = Color(0xFF65E7FF), gold = Color(0xFFFFCA61);
  static Color color(String source) {
    if (source.contains('fire') ||
        source.contains('inferno') ||
        source.contains('trail'))
      return const Color(0xFFFF9855);
    if (source.contains('frost') ||
        source.contains('ice') ||
        source.contains('laser'))
      return cyan;
    if (source.contains('poison') ||
        source.contains('heal') ||
        source.contains('repair'))
      return const Color(0xFF95F7AB);
    if (source.contains('missile') ||
        source.contains('mine') ||
        source.contains('shotgun') ||
        source.contains('bomb'))
      return gold;
    return cyan;
  }

  /// A dot ring [width] world units thick (v12.18: effects are pixel art).
  static void ring(
    Canvas c,
    Offset at,
    double r,
    Color color,
    double alpha, {
    double width = 2,
  }) {
    if (r <= 0 || alpha <= 0) return;
    PixelInk.ring(
      c,
      at,
      r,
      color,
      width: math.max(1, (width / PixelFx.dot).roundToDouble()),
      opacity: alpha.clamp(0.0, 1.0),
    );
  }

  static String _tone(Color color) => PixelFx.tone(color);

  static void under(Canvas c, GameEngine g, bool reduced) {
    final t = reduced ? 0.0 : g.combatTime;
    if (!reduced) {
      // v12.9.5 (user 2026-10-25): the cat's craft shows only its painted
      // flame art; the enemies keep a small pixel jet behind them.
      for (final e in g.enemies) {
        if ((e.position - g.position).distance > 650 || e.kind == 3) continue;
        final turn = e.heading - math.pi / 2;
        PixelFx.draw(
          c,
          'jet-cyan-4',
          e.position + Offset(14 * math.sin(turn), -14 * math.cos(turn)),
          time: t + e.phase,
          rotation: turn,
        );
      }
    }
    final shield = g.guardianShieldActive || g.pilotShield > 0;
    if (shield) {
      final r = g.guardianShieldActive
          ? (g.evolved.contains('guardian') ? 95.0 : 62.0) * g.areaFactor
          : 42.0;
      for (var i = 0; i < 3; i++) {
        PixelInk.arc(
          c,
          g.position,
          r,
          t + i * math.pi * 2 / 3,
          math.pi * .42,
          cyan,
          opacity: .8,
        );
      }
    }
    if (g.shieldCounterPending) {
      ring(c, g.position, 40 + 4 * math.sin(t * 12), gold, .95, width: 3);
    }
    if (g.pilotBuff > 0) ring(c, g.position, 34, color(g.pilot), .5);
    if (!reduced) {
      var i = 0;
      for (final x in g.crystals) {
        if (++i > 120) break;
        final delta = g.position - x;
        if (delta.distance < g.collectionRadius && delta.distance > 18) {
          PixelInk.line(
            c,
            x,
            x + delta / delta.distance * 8,
            cyan,
            opacity: .45,
            tone: 3,
          );
        }
      }
    }
  }

  /// A short dot trail behind a moving bullet.
  static void projectile(Canvas c, Shot s, bool reduced) {
    if (reduced || s.velocity.distance < 10 || s.kind == 18 || s.kind == 23) {
      return;
    }
    final direction = s.velocity / s.velocity.distance;
    final explosive = s.kind == 1 || s.kind == 9 || s.kind == 20;
    final tint = s.hostile ? const Color(0xFFFF9778) : color(s.weapon);
    final length = explosive ? 30.0 : 14.0;
    PixelInk.line(
      c,
      s.position - direction * 6,
      s.position - direction * length,
      tint,
      width: explosive ? 2 : 1,
      opacity: .55,
      tone: 3,
    );
  }

  static void over(Canvas c, GameEngine g, bool reduced) {
    var numbers = 0;
    for (final v in g.visuals.active) {
      final t = v.progress, fade = 1 - t, at = v.at, col = color(v.source);
      switch (v.kind) {
        case CombatCueKind.muzzle:
          if (reduced) continue;
          if (g.unifiedModules &&
              (v.source.startsWith('part:') || v.source == 'module-main')) {
            final delta = at - (v.from ?? at + const Offset(0, 1));
            PixelFx.draw(
              c,
              'muzzle-${v.source.contains('missile') ? 'orange' : 'gold'}',
              at,
              progress: t,
              rotation: math.atan2(delta.dx, -delta.dy),
            );
            continue;
          }
          PixelFx.draw(
            c,
            'muzzle-${_tone(col)}',
            at + const Offset(0, -30),
            progress: t,
          );
        case CombatCueKind.impact:
          if (v.source == 'hit') {
            PixelFx.draw(c, 'spark-red-5', at, progress: t);
            ring(c, at, 22 + 24 * t, const Color(0xFFFF8D77), fade, width: 3);
          } else {
            if (!reduced) {
              PixelFx.draw(c, 'spark-${_tone(col)}-3', at, progress: t);
            }
            if (v.amount >= 1 && numbers++ < (reduced ? 3 : 14)) {
              _label(
                c,
                v.amount >= 1000
                    ? '${(v.amount / 1000).toStringAsFixed(1)}K'
                    : '${v.amount.round()}',
                at - Offset(0, 16 + t * 25),
                fade,
                col,
                size: 14,
              );
            }
          }
        case CombatCueKind.lightning:
          PixelInk.lightning(
            c,
            v.from ?? at,
            at,
            3,
            cyan,
            (v.age * 24).floor(),
            opacity: fade,
          );
          PixelFx.draw(c, 'zap-cyan', at, progress: t);
        case CombatCueKind.explosion:
        case CombatCueKind.bossExplosion:
          final big = v.kind == CombatCueKind.bossExplosion;
          final want = v.radius / PixelFx.dot / 1.3;
          final r = PixelFx.nearest(const [9, 20, 42], want);
          PixelFx.draw(c, 'boom-fire-$r', at, progress: t, scale: want / r);
          if (big) PixelFx.draw(c, 'boom-plasma-20', at, progress: t * 1.2);
        case CombatCueKind.area:
          ring(c, at, v.radius * (.7 + .3 * t), col, fade * .45, width: 3);
        case CombatCueKind.shield:
          ring(c, at, v.radius * (.9 + .3 * t), cyan, fade, width: 3);
          if (!reduced) _hex(c, at, v.radius, cyan, fade * .6);
        case CombatCueKind.pickup:
          PixelFx.draw(c, 'collect-cyan', at, progress: t);
        case CombatCueKind.heal:
          PixelFx.draw(c, 'heal', at, progress: t);
          ring(c, at, 24 + v.radius * t, color('heal'), fade * .6);
        case CombatCueKind.magnet:
          ring(c, at, 20 + 250 * fade, cyan, t * .5, width: 3);
        case CombatCueKind.bomb:
          ring(c, at, 20 + v.radius * t, gold, fade, width: 6);
        case CombatCueKind.level:
        case CombatCueKind.evolution:
        case CombatCueKind.synergy:
        case CombatCueKind.ultimate:
        case CombatCueKind.pilot:
        case CombatCueKind.bossPhase:
        case CombatCueKind.victory:
        case CombatCueKind.defeat:
          final boss = v.kind == CombatCueKind.bossPhase && v.source != 'open';
          final tone = boss
              ? const Color(0xFFFF9D7B)
              : v.kind == CombatCueKind.evolution
              ? const Color(0xFFE1BBFF)
              : gold;
          final sheet = boss || v.kind == CombatCueKind.defeat
              ? 'red'
              : v.kind == CombatCueKind.evolution
              ? 'violet'
              : v.kind == CombatCueKind.synergy
              ? 'cyan'
              : 'gold';
          if (!reduced) PixelFx.draw(c, 'levelup-$sheet', at, progress: t);
          ring(c, at, 18 + v.radius * t, tone, fade * .8, width: 3);
          final text = switch (v.kind) {
            CombatCueKind.evolution => 'EVOLUTION',
            CombatCueKind.level => 'LEVEL UP',
            CombatCueKind.synergy => 'SYNERGY',
            // the banner and the notice line say these
            CombatCueKind.ultimate => '',
            CombatCueKind.victory => '항로 확보',
            CombatCueKind.defeat => '비행 종료',
            CombatCueKind.pilot => '능력 발동',
            _ => v.source == 'open' ? 'CORE OPEN' : '',
          };
          if (text.isNotEmpty) {
            _label(c, text, at - Offset(0, 55 + t * 12), fade, tone);
          }
      }
    }
  }

  static void _hex(Canvas c, Offset at, double r, Color color, double alpha) {
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3, b = a + math.pi / 3;
      PixelInk.line(
        c,
        at + Offset(math.cos(a), math.sin(a)) * r,
        at + Offset(math.cos(b), math.sin(b)) * r,
        color,
        opacity: alpha,
      );
    }
  }

  static void _label(
    Canvas c,
    String text,
    Offset at,
    double alpha,
    Color color, {
    double size = 18,
  }) {
    if (PixelStage.active) {
      // no half-clear lettering in dots: it blinks out at the end
      PixelStage.text(
        c,
        tr(text),
        at,
        Color.lerp(color, Colors.white, .35)!,
        opacity: alpha > .3 ? 1 : 0,
      );
      return;
    }
    final painter = TextPainter(
      text: TextSpan(
        text: tr(text),
        style: TextStyle(
          fontFamily: 'Mulmaru',
          fontSize: size,
          color: color.withValues(alpha: alpha),
          shadows: const [
            Shadow(color: Color(0xFF091421), offset: Offset(0, 2)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(c, at - Offset(painter.width / 2, painter.height / 2));
  }
}
