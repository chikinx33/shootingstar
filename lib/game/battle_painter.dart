import '../art/flight_scene_art.dart';
import '../l10n/app_language.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../art/ship_sprite_art.dart';
import 'pixel_shots.dart';
import '../art/pixel_fx.dart';
import '../art/pixel_ink.dart';
import '../art/pixel_stage.dart';
import '../art/menu_art.dart';

import '../art/raster_assets.dart';
import '../data/ship_modules.dart';
import '../data/aircraft_assembly.dart';
import '../data/aircraft_geometry.dart';
import '../data/content.dart' as content;
import 'engine.dart';
import 'world_art.dart';
import 'chick_squad_painter.dart';
import 'combat_vfx.dart';
import 'resolution_vfx.dart';

class BattlePainter extends CustomPainter {
  final GameEngine game;
  final bool reducedEffects;

  /// The sortie intro draws the cat's craft itself until it lands in place.
  final bool hideHero;

  /// v12.19 S2: shows the cat's small hit core while a finger steers.
  final bool showHitCore;
  BattlePainter(
    this.game, {
    this.reducedEffects = false,
    this.hideHero = false,
    this.showHitCore = false,
  }) : super(repaint: RasterAssets.revision);

  static const _booms = [9, 20, 42];

  /// v12.18 (user 2026-11-04: every effect is retro pixel art now): the old
  /// effect cells on the pixel sheets. 0-2 and 15 explode, 3/4/7/14 spark,
  /// the band cells are dot auras of their colour. One-shots play by
  /// [progress] (0..1).
  void _fx(
    Canvas canvas,
    int index,
    Offset at,
    double diameter, {
    double opacity = 1,
    double rotation = 0,
    double progress = .25,
  }) {
    switch (index) {
      case 0 || 1 || 2 || 15:
        final want = diameter / 2 / PixelFx.dot / 1.3;
        final r = PixelFx.nearest(_booms, want);
        PixelFx.draw(
          canvas,
          'boom-fire-$r',
          at,
          progress: progress,
          opacity: opacity,
          scale: want / r,
        );
      case 3 || 4 || 7 || 14:
        PixelFx.draw(
          canvas,
          'spark-gold-${diameter > 30 ? 5 : 3}',
          at,
          progress: progress,
          opacity: opacity,
        );
      default:
        final aura = switch (index) {
          6 => const Color(0xFF5FE8E0),
          8 => const Color(0xFF6CC8FF),
          9 => const Color(0xFFBE8EFF),
          10 => const Color(0xFFFF9A3D),
          11 => const Color(0xFF9FE4FF),
          12 => const Color(0xFFFFB04A),
          13 => const Color(0xFFFF6B57),
          _ => null,
        };
        if (aura != null) {
          _aura(
            canvas,
            at,
            diameter,
            aura,
            opacity,
            reducedEffects ? 0 : rotation + game.atmosphereTime * 1.4,
          );
        }
    }
  }

  /// A dot aura of [color]: a thin dithered body (left out on very big
  /// ones), a rim and three turning bright arcs.
  void _aura(
    Canvas canvas,
    Offset at,
    double diameter,
    Color color,
    double opacity,
    double spin,
  ) {
    final r = diameter / 2;
    final a = opacity.clamp(0.0, 1.0);
    if (r <= 0 || a <= 0) return;
    if (r < 150) {
      PixelInk.disc(canvas, at, r, color, opacity: a, fill: .4, rim: false);
    }
    final edge = r - PixelFx.dot;
    PixelInk.ring(
      canvas,
      at,
      edge,
      color,
      width: r > 60 ? 2 : 1,
      opacity: math.min(1, a * 2),
    );
    for (var i = 0; i < 3; i++) {
      PixelInk.arc(
        canvas,
        at,
        edge,
        spin + i * math.pi * 2 / 3,
        .55,
        color,
        opacity: math.min(1, a * 2.4),
        glow: false,
        tone: 5,
      );
    }
  }

  /// v12.9.8 telegraphs: a blinking warning line before a snipe, a wider
  /// glowing lane before a beam (dots since v12.18).
  void _dangerLines(Canvas canvas) {
    for (final l in game.dangerLines) {
      final t = (1 - l.time / l.total).clamp(0.0, 1.0);
      final blink = reducedEffects ? 1.0 : .6 + .4 * math.sin(l.time * 30);
      final end = l.origin + Offset(math.cos(l.angle), math.sin(l.angle)) * 900;
      if (l.beam) {
        PixelInk.line(
          canvas,
          l.origin,
          end,
          PixelShots.red,
          width: ((6 + 10 * t) / PixelFx.dot).roundToDouble(),
          opacity: .25 + .3 * t,
        );
      }
      PixelInk.line(
        canvas,
        l.origin,
        end,
        PixelShots.red,
        opacity: .85 * blink,
        dash: l.beam ? 0 : 3,
      );
    }
  }

  /// A dot beam: red for the empire, cyan for the cats.
  void _beam(
    Canvas canvas,
    Offset from,
    Offset to,
    double width, {
    bool hostile = false,
    double opacity = 1,
  }) {
    if ((to - from).distance < .01) return;
    PixelInk.beam(
      canvas,
      from,
      to,
      width,
      hostile ? PixelShots.red : PixelShots.cyan,
      opacity: opacity.clamp(0.0, 1.0),
      time: game.atmosphereTime,
    );
  }

  /// A thin health bar: dark track, coloured fill, outline on top.
  /// (v13.1.3 user 2026-12-18: the mid-boss bar showed nothing; the
  /// 4 px sticker panels were all outline, so the fill never showed.)
  void _gauge(
    Canvas canvas,
    Offset at,
    double width,
    double value, {
    double height = 5,
    Color fill = const Color(0xFFFF6B7A),
  }) {
    if (PixelStage.active) {
      PixelStage.bar(canvas, at, width, value, fill, thick: height > 6 ? 2 : 1);
      return;
    }
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(at.dx - width / 2, at.dy, width, height),
      Radius.circular(height / 2),
    );
    canvas.drawRRect(track, Paint()..color = const Color(0xCC1B1530));
    final v = value.clamp(0.0, 1.0);
    if (v > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            at.dx - width / 2,
            at.dy,
            math.max(width * v, height),
            height,
          ),
          Radius.circular(height / 2),
        ),
        Paint()..color = fill,
      );
    }
    canvas.drawRRect(
      track,
      Paint()
        ..color = const Color(0xFF2A1F3D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  /// An experience gem from the pixel sheets; the house stages draw the big
  /// set (v12.4.2 user: house-stage gems read too small on a phone).
  String _gem(Offset at) {
    final grade = ExperienceCrystal.grade(ExperienceCrystal.valueOf(at));
    return game.screenMode ? 'gem-$grade-big' : 'gem-$grade';
  }

  double _gemTime(Offset at) =>
      reducedEffects ? 0 : game.combatTime + at.dx * .013;

  void _crystal(Canvas canvas, Offset at, double rotation) => PixelFx.draw(
    canvas,
    _gem(at),
    at,
    time: _gemTime(at),
    rotation: rotation,
  );

  static final _gems = PixelBatch();

  void _crystalField(Canvas canvas, bool Function(Offset, double) onScreen) {
    _gems.canvasDots = PixelStage.active ? canvas.getTransform() : null;
    for (final crystal in game.crystals) {
      if (!onScreen(crystal, 12)) continue;
      _gems.add(_gem(crystal), crystal, time: _gemTime(crystal));
    }
    _gems.flush(canvas);
  }

  void _shot(Canvas canvas, Shot shot) {
    // v12.18: every ordinary projectile is a pixel sprite (PixelShots).
    if (_pixelShot(canvas, shot)) return;
    _specialShot(canvas, shot);
  }

  void _sprite(
    Canvas canvas,
    String name,
    Offset at,
    double size, {
    double angle = 0,
    double opacity = 1,
  }) {
    if (PixelStage.active) {
      PixelStage.sprite(
        canvas,
        'gear-$name',
        at,
        opacity: opacity,
        turn: angle,
      );
      return;
    }
    final image = FlightSceneArt.sprite(name);
    if (image == null || opacity <= 0) return;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    if (angle != 0) canvas.rotate(angle);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: size, height: size),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0)),
    );
    canvas.restore();
  }

  /// Vulcan ultimate: two free-aiming turrets ride on the wing tips.
  void _wingTurrets(Canvas canvas) {
    if (!game.unifiedModules || !game.ult('part:W1')) return;
    for (final side in [0, 1]) {
      final at = game.moduleWorldAnchor('W1', side);
      Foe? near;
      var best = double.infinity;
      for (final e in game.enemies) {
        if (e.hp <= 0) continue;
        final d = (e.position - at).distanceSquared;
        if (d < best) {
          best = d;
          near = e;
        }
      }
      final to = near == null ? const Offset(0, -1) : near.position - at;
      _sprite(
        canvas,
        'turret',
        at,
        30,
        angle: math.atan2(to.dy, to.dx) + math.pi / 2,
      );
    }
  }

  /// v12 paw weapons: all light, no pictures (see lib/game/paw_weapons.dart).
  void _pawWeapons(Canvas canvas) {
    const laserRed = Color(0xFFFF3B5C), yarnPink = Color(0xFFFF6FB5);
    for (final fx in game.pawFx) {
      final fade = fx.life.isFinite
          ? (1 - fx.age / fx.life).clamp(0.0, 1.0)
          : 1.0;
      switch (fx.kind) {
        case 'orbit':
          // a glowing paw: pad plus three toe beans
          final dir = fx.position - game.position;
          final a = math.atan2(dir.dy, dir.dx) + math.pi / 2;
          PixelShots.paint(
            canvas,
            PixelShape.orb,
            fx.position,
            fx.radius * 2.1,
            PixelShots.gold,
          );
          for (var i = -1; i <= 1; i++) {
            final t = a + i * .62;
            PixelShots.paint(
              canvas,
              PixelShape.orb,
              fx.position +
                  Offset(math.sin(t), -math.cos(t)) * fx.radius * 1.15,
              fx.radius * .95,
              PixelShots.orange,
            );
          }
        case 'yarn':
          PixelShots.disc(canvas, fx.position, fx.radius, yarnPink);
          PixelShots.ring(
            canvas,
            fx.position,
            fx.radius * .62,
            Colors.white,
            width: 2,
            opacity: .7,
          );
          PixelShots.paint(
            canvas,
            PixelShape.star,
            fx.position +
                Offset(math.cos(fx.spin), math.sin(fx.spin)) * fx.radius,
            10,
            PixelShots.gold,
          );
        case 'blast':
          final k = (fx.age / fx.life).clamp(0.0, 1.0);
          PixelShots.disc(
            canvas,
            fx.position,
            fx.radius * (.35 + k * .65),
            yarnPink,
            opacity: (1 - k) * .55,
          );
          PixelShots.ring(
            canvas,
            fx.position,
            fx.radius * (.5 + k * .5),
            PixelShots.orange,
            width: 5,
            opacity: 1 - k,
          );
        case 'laser':
          final pulse = .85 + math.sin(fx.age * 40) * .15;
          PixelShots.beam(
            canvas,
            fx.position,
            fx.origin,
            fx.radius * pulse,
            laserRed,
            opacity: math.min(1, fade * 4),
          );
          PixelShots.disc(canvas, fx.origin, fx.radius * 1.6, laserRed);
        case 'crescent':
          PixelShots.paint(
            canvas,
            PixelShape.crescent,
            fx.position,
            fx.radius * 2.2,
            PixelShots.cyan,
            angle: fx.spin,
          );
        case 'ball':
          PixelShots.disc(
            canvas,
            fx.position,
            fx.radius,
            PixelShots.gold,
            opacity: math.min(1, fade * 3),
          );
          PixelShots.ring(
            canvas,
            fx.position,
            fx.radius * .7,
            PixelShots.cyan,
            width: 3,
            opacity: math.min(1, fade * 3),
          );
        case 'giantpaw':
          // the paw drops from the sky, slams, then lifts away
          final k = (fx.age / .45).clamp(0.0, 1.0);
          PixelShots.ring(
            canvas,
            fx.position,
            fx.radius * (.4 + .6 * k),
            PixelShots.orange,
            width: 4,
            opacity: fx.returning ? fade : .6,
          );
          _sprite(
            canvas,
            'paw',
            fx.position,
            fx.radius * 1.6 * (2 - k),
            opacity: fx.returning ? fade : k,
          );
        case 'yarnstorm':
          PixelShots.disc(canvas, fx.position, fx.radius, yarnPink);
          for (var i = 0; i < 3; i++) {
            final a = fx.spin + i * math.pi * 2 / 3;
            PixelShots.paint(
              canvas,
              PixelShape.star,
              fx.position + Offset(math.cos(a), math.sin(a)) * fx.radius,
              12,
              PixelShots.gold,
            );
          }
        case 'net':
        case 'goo':
          PixelInk.disc(
            canvas,
            fx.position,
            fx.radius,
            fx.kind == 'net' ? yarnPink : PixelShots.green,
            opacity: fade,
            fill: .3,
            rim: false,
          );
          PixelShots.ring(
            canvas,
            fx.position,
            fx.radius,
            fx.kind == 'net' ? yarnPink : PixelShots.green,
            width: 2,
            opacity: .6 * fade,
          );
        case 'satellite':
          if (fx.target != null) {
            PixelShots.beam(
              canvas,
              fx.position,
              fx.origin,
              14 + math.sin(game.combatTime * 30) * 2,
              laserRed,
            );
            PixelShots.disc(canvas, fx.origin, 20, laserRed);
          }
          _sprite(canvas, 'satellite', fx.position, 58);
        case 'typhoon':
          PixelShots.paint(
            canvas,
            PixelShape.crescent,
            fx.position,
            fx.radius * 2.4,
            PixelShots.cyan,
            angle: game.combatTime * 9,
          );
        case 'pinball':
          PixelShots.disc(canvas, fx.position, fx.radius, PixelShots.gold);
          PixelShots.ring(
            canvas,
            fx.position,
            fx.radius * .72,
            PixelShots.pink,
            width: 4,
          );
        case 'cloud':
          _sprite(canvas, 'cloud', fx.position, 74);
        case 'shell':
          if (fx.age < 0) break;
          PixelShots.ring(
            canvas,
            fx.origin,
            fx.radius * .9,
            PixelShots.orange,
            width: 2,
            opacity: .5,
          );
          PixelShots.paint(
            canvas,
            PixelShape.orb,
            fx.position,
            18,
            PixelShots.orange,
          );
        case 'mothership':
          _sprite(
            canvas,
            'mothership',
            fx.position + Offset(0, math.sin(fx.spin * 2) * 4),
            74,
          );
        case 'para':
          if (fx.age < 0) break;
          _sprite(canvas, 'para', fx.position, 22);
        case 'sunbeam':
          final wobble = 1 + math.sin(game.combatTime * 40) * .08;
          PixelShots.beam(
            canvas,
            fx.position,
            Offset(fx.position.dx, game.viewRect.top),
            fx.radius * 1.4 * wobble,
            PixelShots.gold,
            opacity: math.min(1, fade * 4),
          );
        case 'rail':
          PixelShots.beam(
            canvas,
            fx.position,
            Offset(fx.position.dx, game.viewRect.top),
            fx.radius * fade,
            PixelShots.cyan,
          );
        case 'claw':
          for (var i = -1; i <= 1; i++) {
            PixelShots.paint(
              canvas,
              PixelShape.crescent,
              fx.position + Offset(i * fx.radius * .55, 0),
              fx.radius * 1.6,
              PixelShots.violet,
              angle: fx.spin,
              opacity: math.min(1, fade * 2),
            );
          }
        case 'zap':
          final seed = (fx.spin + fx.age * 30).floor();
          for (var i = 0; i + 1 < fx.chain.length; i++) {
            PixelShots.lightning(
              canvas,
              fx.chain[i],
              fx.chain[i + 1],
              3,
              const Color(0xFFFFF27A),
              seed + i,
              opacity: fade,
            );
          }
      }
    }
  }

  /// A missile is an object, not a beam (user 2026-10-24): the cats fire
  /// mackerel missiles (5), the empire fires spray-can rockets (6), each with
  /// a small flickering exhaust flame.
  bool _missile(
    Canvas canvas,
    Offset at,
    double angle,
    int art,
    double length, {
    String? sprite,
  }) {
    final image = sprite != null
        ? FlightSceneArt.sprite(sprite)
        : FlightSceneArt.partArt(art);
    if (image == null) return false;
    final dir = Offset(math.sin(angle), -math.cos(angle));
    final width = length * image.width / image.height;
    final dots = PixelStage.active;
    if (!reducedEffects) {
      PixelFx.draw(
        canvas,
        'jet-${art == 5 ? 'orange' : 'pink'}-4',
        at - dir * (length * .5),
        time: game.atmosphereTime + at.dx * .01,
        rotation: angle,
      );
    }
    if (dots) {
      return PixelStage.sprite(
        canvas,
        'gear-${sprite ?? (art == 5 ? 'fish' : 'spray')}',
        at,
        turn: angle == 0 ? 1e-6 : angle,
      );
    }
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: width, height: length),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    return true;
  }

  /// Floating vacuum mine: a hot core inside a slowly turning danger ring
  /// that marks exactly where it hurts; it blinks fast just before it fades.
  void _mine(Canvas canvas, Shot shot) {
    final at = shot.position;
    final grow = (shot.age / .25).clamp(0.0, 1.0);
    final r = shot.radius * grow;
    final ending = shot.life < 1.2;
    final blink = ending ? (math.sin(shot.age * 26) > 0 ? 1.0 : .35) : 1.0;
    PixelInk.disc(
      canvas,
      at,
      r,
      PixelShots.pink,
      opacity: blink,
      fill: .2,
      rim: false,
    );
    final spin = reducedEffects ? 0.0 : shot.age * 1.6;
    for (var i = 0; i < 8; i++) {
      PixelInk.arc(
        canvas,
        at,
        r,
        spin + i * math.pi / 4,
        math.pi / 7,
        PixelShots.pink,
        opacity: blink,
        tone: ending ? 5 : 3,
      );
    }
    PixelShots.paint(
      canvas,
      PixelShape.star,
      at,
      22 * grow,
      PixelShots.pink,
      angle: spin * .5,
      opacity: blink,
    );
  }

  static final _shadowInk = Paint()
    ..filterQuality = FilterQuality.low
    ..colorFilter = const ColorFilter.mode(Color(0x4D000814), BlendMode.srcIn);

  /// v12.16 (user 2026-10-27): every enemy casts its silhouette on the
  /// ground, offset down-right as if lit from the top-left and a little
  /// smaller (it flies above the street). One tinted image draw each.
  void _shadow(
    Canvas canvas,
    Offset at,
    double side,
    double turn, {
    String? name,
    ui.Image? image,
  }) {
    if (side <= 0) return;
    final ground = at + Offset(side * .16, side * .26);
    canvas.save();
    canvas.translate(ground.dx, ground.dy);
    if (turn != 0) canvas.rotate(turn);
    final box = Rect.fromCenter(
      center: Offset.zero,
      width: side * .86,
      height: side * .86,
    );
    if (image != null) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        box,
        _shadowInk,
      );
    } else if (name != null) {
      MenuArt.paint(canvas, name, box, opacity: .3, tint: Colors.black);
    }
    canvas.restore();
  }

  /// v12.18: what an enemy suffers, upright around it in pixels — flames
  /// for burning (status 3), ice shards for frozen or slowed (2), bubbles
  /// for every other damage over time; a gold ring while it is exposed and
  /// the bulwark's dithered bubble while it is up.
  void _status(Canvas canvas, Foe e) {
    final r = e.radius;
    if (e.statusTime > 0) {
      final kind = switch (e.status) {
        2 => 'frozen',
        3 => 'burning',
        _ => 'poisoned',
      };
      PixelFx.draw(
        canvas,
        'status-$kind-${r > 24 ? 10 : 6}',
        e.position,
        time: reducedEffects ? 0 : game.combatTime + e.phase,
        scale: r > 45 ? 2 : 1,
      );
    }
    if (e.vulnerable > 0) {
      PixelInk.ring(
        canvas,
        e.position,
        r + 7,
        const Color(0xFFFFD96F),
        opacity: .85,
      );
    }
    if (e.role == content.EnemyRole.bulwark && e.phase % 6 < 4) {
      PixelInk.disc(
        canvas,
        e.position,
        !PixelStage.active
            ? r + 5
            : e.elite
            ? 62
            : 42,
        const Color(0xFF9DCAEF),
        fill: .12,
        glow: 0,
      );
    }
  }

  /// v12.16 까미's invincible charge: a golden paw shield around the craft
  /// (drawn at combat scale; turning dashes, a pulsing rim).
  void _invincibleBubble(Canvas canvas, Offset at) {
    final t = game.combatTime;
    final left = game.invincibleUntil - t;
    final blink = left < 1.5 && !reducedEffects
        ? (math.sin(t * 24) > 0 ? 1.0 : .45)
        : 1.0;
    final r =
        (118.0 + (reducedEffects ? 0 : math.sin(t * 6) * 5)) *
        AircraftGeometry.combatScale;
    const gold = Color(0xFFFFD447);
    PixelInk.disc(canvas, at, r, gold, opacity: blink, fill: .22, rim: false);
    PixelInk.ring(canvas, at, r, gold, width: 2, opacity: blink);
    final spin = reducedEffects ? 0.0 : t * 2.2;
    for (var i = 0; i < 6; i++) {
      PixelInk.arc(
        canvas,
        at,
        r + 7,
        spin + i * math.pi / 3,
        .45,
        gold,
        width: 2,
        opacity: blink,
        tone: 5,
      );
    }
  }

  /// Pixel projectiles by family. Returns false for special shots (shells
  /// with fuses, lasers, area cues) that keep their own drawing.
  bool _pixelShot(Canvas canvas, Shot shot) {
    if (shot.weapon == 'ult-missile' && shot.velocity.distance > 1) {
      // v12.16 치즈's storm: fish missiles with their own exhaust
      return _missile(
        canvas,
        shot.position,
        math.atan2(shot.velocity.dx, -shot.velocity.dy),
        5,
        26,
      );
    }
    if (shot.kind == 17) {
      _mine(canvas, shot);
      return true;
    }
    if (shot.kind == 21 || shot.kind == 22) {
      // lobbed shell: its landing spot glows on the ground, the shell arcs
      final center = shot.anchor ?? shot.position;
      final arc = shot.kind == 22 && shot.fuse > 0
          ? math.sin((shot.age / shot.fuse).clamp(0, 1) * math.pi) * 24
          : 0.0;
      PixelShots.ring(
        canvas,
        center,
        shot.radius * 1.1,
        PixelShots.orange,
        width: 2,
        opacity: .55,
      );
      PixelShots.paint(
        canvas,
        PixelShape.orb,
        shot.position - Offset(0, arc),
        shot.kind == 22 ? 16 : 20,
        PixelShots.orange,
      );
      return true;
    }
    if (shot.velocity.distance <= 10) return false;
    final angle = math.atan2(shot.velocity.dx, -shot.velocity.dy);
    final part = shot.weapon.startsWith('part:');
    if (part && (shot.age < 0 || shot.life <= 0)) return true;
    final at = part
        ? game.partShotVisualPosition(shot, reduced: reducedEffects)
        : shot.position;
    switch (shot.kind) {
      case 4:
        // v12.9.7 (user 2026-10-25): spreading volleys are round orbs,
        // aimed shots stay long bars
        if (shot.weapon == 'enemy-orb' ||
            shot.weapon == 'boss-volley' ||
            shot.weapon == 'enemy-big') {
          PixelShots.paint(
            canvas,
            PixelShape.orb,
            at,
            shot.weapon == 'enemy-big' ? 26 : math.max(14, shot.radius * 3.6),
            PixelShots.pink,
          );
          return true;
        }
        if (shot.weapon == 'enemy-needle') {
          // v12.9.8: long thin needle for fast snipes and needle trains
          PixelShots.paint(
            canvas,
            PixelShape.bean,
            at,
            24,
            PixelShots.violet,
            angle: angle,
          );
          return true;
        }
        PixelShots.paint(
          canvas,
          PixelShape.bean,
          at,
          math.max(13, shot.radius * 4.2),
          PixelShots.pink,
          angle: angle,
        );
        return true;
      case 19:
        PixelShots.paint(
          canvas,
          PixelShape.diamond,
          at,
          math.max(16, shot.radius * 4.6),
          PixelShots.violet,
          angle: angle,
        );
        return true;
      case 20:
        if (_missile(canvas, at, angle, 6, 28)) return true;
        if (!reducedEffects) {
          PixelShots.beam(
            canvas,
            at,
            at - shot.velocity / shot.velocity.distance * 22,
            4,
            PixelShots.orange,
            opacity: .55,
          );
        }
        PixelShots.paint(
          canvas,
          PixelShape.oval,
          at,
          18,
          PixelShots.orange,
          angle: angle,
        );
        return true;
    }
    if (shot.hostile) return false;
    if (part) {
      final missile = shot.kind == 1;
      final tuna = shot.weapon.endsWith(':tuna');
      if (missile &&
          _missile(
            canvas,
            at,
            angle,
            5,
            tuna
                ? 58
                : shot.weapon.endsWith(':mini')
                ? 20
                : shot.weapon.contains(':W2:')
                ? 34
                : 30,
            sprite: tuna ? 'tuna' : null,
          )) {
        return true;
      }
      if (missile) {
        if (!reducedEffects) {
          PixelShots.beam(
            canvas,
            at,
            at - shot.velocity / shot.velocity.distance * 20,
            4,
            PixelShots.cyan,
            opacity: .5,
          );
        }
        PixelShots.paint(
          canvas,
          PixelShape.oval,
          at,
          shot.weapon.contains(':W2:') ? 22 : 17,
          PixelShots.cyan,
          angle: angle,
        );
      } else {
        PixelShots.paint(
          canvas,
          shot.weapon.contains('drone') ? PixelShape.diamond : PixelShape.bean,
          at,
          15,
          shot.weapon.contains('drone') ? PixelShots.green : PixelShots.gold,
          angle: angle,
        );
      }
      return true;
    }
    if (shot.weapon == 'module-main') {
      // the airframe's own main gun (user 2026-10-24): a glowing oval with a
      // short light trail, tinted per cat — no bullet pictures
      final tint = switch (game.shipIndex) {
        1 => const Color(0xFF9FE2FF),
        2 => PixelShots.violet,
        _ => PixelShots.cyan,
      };
      final size = math.max(17.0, shot.radius * 3.6);
      // v12.19 S1: the faster rounds leave a longer streak, so the stream
      // reads as one bright line of fire
      PixelShots.beam(
        canvas,
        at,
        at -
            shot.velocity /
                shot.velocity.distance *
                math.max(size * .9, shot.velocity.distance * .032),
        size * .34,
        tint,
        opacity: reducedEffects ? .45 : .8,
      );
      PixelShots.paint(canvas, PixelShape.oval, at, size, tint, angle: angle);
      return true;
    }
    if (shot.weapon == 'pet') {
      // the chick's round pellets keep the old orb look, now as light
      PixelShots.paint(canvas, PixelShape.orb, at, 15, PixelShots.orange);
      return true;
    }
    if (shot.kind == 0) {
      // the cat's own nose cannon
      PixelShots.paint(
        canvas,
        PixelShape.bean,
        at,
        16 + math.max(0, shot.radius - 3) * 2.4,
        game.shipIndex == 2 ? PixelShots.orange : PixelShots.gold,
        angle: angle,
      );
      return true;
    }
    return false;
  }

  void _specialShot(Canvas canvas, Shot shot) {
    final angle = shot.velocity.distance > 1
        ? math.atan2(shot.velocity.dx, -shot.velocity.dy)
        : 0.0;
    if (shot.kind == 28) {
      PixelShots.paint(
        canvas,
        PixelShape.bean,
        shot.position,
        18,
        PixelShots.gold,
        angle: angle,
      );
      return;
    }
    if (shot.kind == 27) {
      PixelShots.paint(
        canvas,
        PixelShape.orb,
        shot.position,
        20,
        PixelShots.violet,
      );
      return;
    }
    if (shot.kind == 26) {
      final to = shot.anchor ?? shot.position;
      final progress = (shot.age / .45).clamp(0.0, 1.0);
      final at = Offset.lerp(shot.position, to, progress)!;
      PixelInk.disc(
        canvas,
        to,
        shot.radius,
        PixelShots.gold,
        fill: .25,
        rim: false,
      );
      PixelShots.ring(canvas, to, shot.radius, PixelShots.gold, width: 3);
      PixelShots.paint(
        canvas,
        PixelShape.orb,
        at,
        15 * (1 - progress * .45),
        PixelShots.gold,
      );
      return;
    }
    CombatVfx.projectile(canvas, shot, reducedEffects);
    if (shot.kind == 23) {
      PixelShots.laser(
        canvas,
        shot.position,
        shot.position + shot.velocity,
        shot.radius * 2,
        hostile: true,
        age: shot.age,
        duration: shot.age + shot.life,
        reduced: reducedEffects,
      );
      return;
    }
    if (shot.kind == 24) {
      _fx(
        canvas,
        0,
        shot.position,
        shot.radius * 2.3,
        progress: shot.age / .4,
        opacity: (shot.life / .4).clamp(0, 1),
      );
      return;
    }
    if (shot.kind == 21 || shot.kind == 22) {
      final center = shot.anchor ?? shot.position;
      _fx(canvas, 12, center, shot.radius * 2.2, opacity: .75);
      final arc = shot.kind == 22 && shot.fuse > 0
          ? math.sin((shot.age / shot.fuse).clamp(0, 1) * math.pi) * 24
          : 0.0;
      PixelShots.paint(
        canvas,
        PixelShape.orb,
        shot.position - Offset(0, arc),
        20,
        PixelShots.orange,
      );
      return;
    }
    if (shot.kind == 19 || shot.kind == 20) {
      PixelShots.paint(
        canvas,
        shot.kind == 20 ? PixelShape.oval : PixelShape.diamond,
        shot.position,
        shot.kind == 20 ? 24 : 18,
        shot.kind == 20 ? PixelShots.orange : PixelShots.violet,
        angle: angle,
      );
      return;
    }
    if (shot.kind == 18) {
      PixelShots.laser(
        canvas,
        shot.position,
        shot.position + shot.velocity,
        shot.radius * 2 + 5,
        age: shot.age,
        duration: shot.age + shot.life,
        reduced: reducedEffects,
      );
      return;
    }
    if (shot.kind == 13 || shot.kind == 3 || shot.kind == 5) {
      final effect = shot.weapon == 'inferno' || shot.weapon == 'trail'
          ? 10
          : shot.kind == 3
          ? 11
          : 6;
      _fx(
        canvas,
        effect,
        shot.position,
        shot.radius *
            2 *
            (reducedEffects ? 1 : .96 + .04 * math.sin(shot.age * 10)),
        opacity: reducedEffects ? .22 : .4,
        rotation: reducedEffects ? 0 : shot.age * .5,
      );
      return;
    }
    // anything else the empire or the cats fire: a bean of its family colour
    final long = shot.kind == 1 || shot.kind == 9;
    PixelShots.paint(
      canvas,
      long ? PixelShape.oval : PixelShape.bean,
      shot.position,
      long ? 24 : 18,
      shot.hostile ? PixelShots.pink : CombatVfx.color(shot.weapon),
      angle: angle,
    );
  }

  /// The house-stage ground, painted across the whole side-scrolling field
  /// and shifted by the camera pan.
  bool _houseGround(Canvas canvas, double viewHeight) {
    canvas.save();
    canvas.translate(-sideReach - game.screenPan, 0);
    final painted = FlightSceneArt.paintHouse(
      canvas,
      Size(420 + sideReach * 2, viewHeight),
      game.stageIndex,
      scroll: game.mapScroll,
      houseMap: game.houseMapShown,
      time: reducedEffects ? 0 : game.atmosphereTime,
    );
    canvas.restore();
    return painted;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!game.pixelStage || !PixelStage.ready) {
      _paintField(canvas, size);
      return;
    }
    PixelStage.clock = reducedEffects ? 0 : game.combatTime;
    PixelStage.render(
      canvas,
      size,
      night: game.nightStage,
      body: (small) => _paintField(small, size),
    );
  }

  void _paintField(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 420);
    final viewHeight = game.viewportHeight;
    if (!game.screenMode || !_houseGround(canvas, viewHeight))
      WorldArt.background(
        canvas,
        Size(420, viewHeight),
        game.worldIndex,
        reducedEffects ? 0 : game.atmosphereTime,
        // Center the scenic origin at the initial world position. Both camera
        // axes then move scenery opposite to flight, independently per depth.
        reducedEffects
            ? Offset.zero
            : game.position -
                  const Offset(
                    GameEngine.worldWidth / 2,
                    GameEngine.worldHeight / 2,
                  ),
      );
    // v12.19 S6: the busy daytime street sits a step back from the fight,
    // so bullets and planes stand out against it
    if (game.screenMode && !PixelStage.active) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, 420, viewHeight),
        Paint()..color = const Color(0x2A0B1026),
      );
    }
    if (!reducedEffects && game.hurtFlash > .4) {
      canvas.translate(
        math.sin(game.combatTime * 80) * 1.8,
        math.cos(game.combatTime * 65) * 1.2,
      );
    }
    // v12.19 S4: heavy kills, elites and boss phase breaks shake the field
    if (!reducedEffects && game.shake > 0) {
      final amp = math.min(6.0, game.shake * 16);
      final t = game.atmosphereTime + game.shake;
      canvas.translate(math.sin(t * 97) * amp, math.cos(t * 71) * amp * .7);
    }
    if (game.hazardVisible) {
      canvas.save();
      canvas.translate(-game.camera.dx, -game.camera.dy);
      final active = game.hazardActive;
      final ink = active ? const Color(0xFFFF746E) : const Color(0xFFFFD56A);
      final fill = active ? .45 : .2;
      final outside = Paint()
        ..color = ink.withValues(alpha: active ? .25 : .10);
      for (final f in game.fields) {
        switch (f.shape) {
          case FieldShape.disc:
            PixelInk.disc(canvas, f.a, f.radius, ink, fill: fill);
          case FieldShape.ring:
            PixelInk.ring(
              canvas,
              f.a,
              f.radius,
              ink,
              width: 12,
              opacity: fill,
              glow: false,
            );
            PixelInk.ring(canvas, f.a, f.radius - 18, ink);
            PixelInk.ring(canvas, f.a, f.radius + 18, ink);
            if (game.worldIndex == 7 && !active) {
              PixelInk.ring(canvas, f.a, 72, const Color(0xFF7DE5CA));
            }
          case FieldShape.beam:
            PixelInk.line(
              canvas,
              f.a,
              f.b!,
              ink,
              width: (f.radius * 2 / PixelFx.dot).roundToDouble(),
              opacity: fill,
              tone: 3,
            );
            final delta = f.b! - f.a;
            final normal =
                Offset(-delta.dy, delta.dx) / delta.distance * f.radius;
            PixelInk.line(canvas, f.a + normal, f.b! + normal, ink);
            PixelInk.line(canvas, f.a - normal, f.b! - normal, ink);
          case FieldShape.outside:
            final area = Rect.fromLTWH(
              game.camera.dx,
              game.camera.dy,
              420,
              viewHeight,
            );
            canvas.drawPath(
              Path.combine(
                PathOperation.difference,
                Path()..addRect(area),
                Path()..addOval(Rect.fromCircle(center: f.a, radius: f.radius)),
              ),
              outside,
            );
            PixelInk.ring(canvas, f.a, f.radius, const Color(0xFF7DE5CA));
        }
      }
      canvas.restore();
      // Fixed readable cue remains visible after the player leaves the mark.
      final label = TextPainter(
        text: TextSpan(
          text: message("{0} · {1}", [
            active ? "위험" : "예고 ${(13 - game.hazardPhase).ceil()}초",
            game.worldTactic,
          ]),
          style: const TextStyle(
            color: Color(0xFFFFE7A9),
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
      )..layout(maxWidth: 396);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(6, 8, 408, label.height + 12),
          const Radius.circular(6),
        ),
        Paint()..color = const Color(0xE6192638),
      );
      label.paint(canvas, const Offset(12, 14));
    }
    canvas.translate(-game.camera.dx, -game.camera.dy);
    final visible = Rect.fromLTWH(
      game.camera.dx,
      game.camera.dy,
      420,
      viewHeight,
    ).inflate(80);
    bool onScreen(Offset at, double radius) =>
        visible.inflate(radius).contains(at);
    for (final e in game.enemies.where(
      (e) => e.plane == AircraftTarget.ground,
    )) {
      if (!onScreen(e.position, 65)) continue;
      final pad = RRect.fromRectAndRadius(
        Rect.fromCenter(center: e.position, width: 84, height: 76),
        const Radius.circular(8),
      );
      canvas.drawRRect(pad, Paint()..color = const Color(0xFF263F4A));
      canvas.drawRRect(
        pad,
        Paint()
          ..color = const Color(0xFF789295)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      if (e.tell > 0)
        _beam(
          canvas,
          e.position,
          e.position + e.aim * 170,
          3,
          hostile: true,
          opacity: .55,
        );
      canvas.save();
      canvas.translate(e.position.dx, e.position.dy);
      canvas.rotate(e.heading + math.pi / 2);
      MenuArt.paint(
        canvas,
        'enemy-2',
        Rect.fromCenter(center: Offset.zero, width: 43, height: 43),
      );
      canvas.restore();
      if (e.hp < e.maxHp)
        _gauge(canvas, e.position + const Offset(0, 27), 40, e.hp / e.maxHp);
    }
    const arena = Rect.fromLTWH(
      0,
      0,
      GameEngine.worldWidth,
      GameEngine.worldHeight,
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(visible),
        Path()..addRect(arena),
      ),
      Paint()..color = const Color(0xCC030812),
    );
    _beam(canvas, arena.topLeft, arena.bottomLeft, 6, opacity: .6);
    _beam(canvas, arena.topRight, arena.bottomRight, 6, opacity: .6);
    _beam(canvas, arena.topLeft, arena.topRight, 6, opacity: .6);
    _beam(canvas, arena.bottomLeft, arena.bottomRight, 6, opacity: .6);
    if (game.bossWarning) {
      final at = game.boss!.position, aim = game.bossAim;
      final safe = game.bossPattern == 0;
      if (game.bossPattern == 3) {
        for (final (from, to) in game.bossLaserLanes) {
          _beam(canvas, from, to, 20, hostile: true, opacity: .35);
        }
        _beam(
          canvas,
          game.bossLaserSafeOrigin,
          game.bossLaserSafeOrigin + aim * 420,
          5,
          opacity: .85,
        );
      } else if (game.bossPattern == 4 || game.bossPattern == 5) {
        final artillery = game.bossPattern == 4;
        for (final target
            in artillery ? game.bossArtilleryTargets : game.bossMineTargets) {
          PixelInk.disc(
            canvas,
            target,
            artillery ? 30 : 22,
            PixelShots.red,
            fill: .35,
            rim: false,
          );
          PixelInk.ring(
            canvas,
            target,
            artillery ? 30 : 22,
            const Color(0xFFFFB632),
            width: 2,
          );
          PixelInk.line(
            canvas,
            target - const Offset(8, 0),
            target + const Offset(8, 0),
            const Color(0xFFFFB632),
          );
        }
        if (!artillery) {
          _beam(
            canvas,
            game.bossTarget,
            game.bossTarget + game.bossMineExit * 150,
            5,
            opacity: .85,
          );
        }
      } else if (game.bossPattern == 2) {
        _beam(
          canvas,
          at,
          at + aim * (game.bossChargeSpeed * 1.2),
          68,
          hostile: true,
          opacity: .5,
        );
      } else {
        final direction = safe ? game.bossSafeDirection : aim;
        final angle = math.atan2(direction.dy, direction.dx),
            half = safe ? .42 : .53;
        PixelInk.poly(
          canvas,
          [
            at,
            for (var i = 0; i <= 12; i++)
              at +
                  Offset(
                        math.cos(angle - half + half * 2 * i / 12),
                        math.sin(angle - half + half * 2 * i / 12),
                      ) *
                      400,
          ],
          safe ? const Color(0xFF5FE8E0) : const Color(0xFFFFB04A),
          fill: .22,
        );
        for (final a in [angle - half, angle + half]) {
          _beam(
            canvas,
            at,
            at + Offset(math.cos(a), math.sin(a)) * 400,
            5,
            hostile: !safe,
            opacity: .85,
          );
        }
      }
    }
    _dangerLines(canvas);
    if (!game.resolvingBoss) CombatVfx.under(canvas, game, reducedEffects);
    for (final supply in game.supplies) {
      if (!onScreen(supply.position, 20)) continue;
      if (supply.kind >= 7) {
        // v12.4 field drops: bullet / missile power-ups, mid-boss box
        final art = FlightSceneArt.sprite(
          const ['item_bullet', 'item_missile', 'item_elite'][supply.kind - 7],
        );
        final side = supply.kind == 9 ? 54.0 : 40.0;
        final bob = reducedEffects
            ? 0.0
            : math.sin(game.combatTime * 4 + supply.position.dx) * 3;
        if (!reducedEffects) {
          _fx(
            canvas,
            supply.kind == 9 ? 12 : 6,
            supply.position,
            side * 1.9,
            opacity: .35 + .15 * math.sin(game.combatTime * 6),
          );
        }
        if (PixelStage.active) {
          PixelStage.sprite(
            canvas,
            const ['item-bullet', 'item-missile', 'item-elite'][supply.kind -
                7],
            supply.position + Offset(0, bob),
            time: PixelStage.clock,
          );
        } else if (art != null) {
          canvas.drawImageRect(
            art,
            Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
            // keep the picture's own shape (the treasure chest is wide)
            Rect.fromCenter(
              center: supply.position + Offset(0, bob),
              width: side,
              height: side * art.height / art.width,
            ),
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
        continue;
      }
      if (!reducedEffects) {
        _fx(
          canvas,
          supply.kind <= 1 ? 6 : 12,
          supply.position,
          66,
          opacity: .35 + .15 * math.sin(game.combatTime * 6),
        );
      }
      if (PixelStage.active) {
        PixelStage.sprite(
          canvas,
          'item-${const ['heal', 'magnet', 'bomb'].elementAtOrNull(supply.kind) ?? 'plus'}',
          supply.position,
          time: PixelStage.clock,
        );
        continue;
      }
      RasterAssets.sprite(
        canvas,
        'icons',
        [10, 11, 12, 13, 14, 15, 16][supply.kind],
        supply.position,
        33,
      );
      if (supply.kind >= 4) {
        final label = TextPainter(
          text: TextSpan(
            text: tr(['R', 'P', 'N'][supply.kind - 4]),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 14,
              shadows: [Shadow(color: Colors.black, blurRadius: 3)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, supply.position + Offset(-label.width / 2, 12));
      }
    }
    if (game.magnetPulse > 0 && !reducedEffects) {
      _fx(
        canvas,
        6,
        game.position,
        (1.1 - game.magnetPulse) * 720,
        opacity: game.magnetPulse * .55,
      );
    }
    if (game.pilotShield > 0) _fx(canvas, 8, game.position, 53, opacity: .55);
    final field = game.upgrades['forcefield'] ?? 0;
    if (!game.modular && field > 0) {
      _fx(
        canvas,
        8,
        game.position,
        (55 + field * 8) * game.areaFactor * 2,
        opacity: .15,
      );
    }
    if (!game.modular && (game.upgrades['guardian'] ?? 0) > 0) {
      final radius =
          (game.evolved.contains('guardian') ? 95.0 : 62.0) * game.areaFactor;
      for (int i = 0; i < 4; i++) {
        final a = game.combatTime * 3 + i * math.pi / 2;
        RasterAssets.sprite(
          canvas,
          'enemies',
          11,
          game.position + Offset(math.cos(a), math.sin(a)) * radius,
          25,
          rotation: reducedEffects ? 0 : a,
        );
      }
    }
    if (!game.modular && game.guardianShieldActive) {
      _fx(
        canvas,
        8,
        game.position,
        (game.evolved.contains('guardian') ? 95 : 62) *
            game.areaFactor *
            (game.techSpecial('guardian') ? 1.2 : 1) *
            2,
        opacity: .24,
      );
    }
    // v12.16: each airframe ultimate draws itself (storm missiles, clones,
    // the invincible shield); the old forward beam is gone.
    if (game.laserLife > 0) {
      PixelShots.laser(
        canvas,
        game.laserOrigin,
        game.laserOrigin + const Offset(0, -520),
        22,
        age: .13 - game.laserLife,
        duration: .13,
        reduced: reducedEffects,
      );
    }
    _crystalField(canvas, onScreen);
    ResolutionVfx.absorption(canvas, game, reducedEffects, crystal: _crystal);
    _hostileBacking(canvas, onScreen);
    PixelShots.begin(canvas);
    for (final shot in game.shots) {
      if (game.unifiedModules && shot.weapon.startsWith('part:')) continue;
      if (shot.kind == 18 ||
          shot.kind == 23 ||
          onScreen(shot.position, shot.radius)) {
        _shot(canvas, shot);
      }
      if (shot.weapon == 'missile-evo' &&
          shot.target != null &&
          shot.target!.hp > 0) {
        _fx(
          canvas,
          13,
          shot.target!.position,
          (shot.target!.radius + 6) * 2,
          opacity: .7,
        );
      }
    }
    PixelShots.end(canvas);
    _pawWeapons(canvas);
    for (final e in game.enemies) {
      if (e.plane == AircraftTarget.ground) continue;
      if (!onScreen(e.position, e.radius * 2)) continue;
      if (e.formationPattern == FlightFormation.assault) {
        if (e.phase >= 1.25 && e.phase < 2.25 && e.formationOrder < 1) {
          final from = e.formationDestination!, to = e.targetPoint!;
          final delta = to - from;
          final length = delta.distance;
          final direction = delta / length;
          const ink = Color(0xFFFFB632);
          PixelInk.line(canvas, from, to, ink, width: 1, dash: 4);
          final marker = from + direction * math.min(100, length);
          final normal = Offset(-direction.dy, direction.dx);
          for (final side in [normal, -normal]) {
            PixelInk.line(
              canvas,
              marker - direction * 16 + side * 10,
              marker,
              ink,
              width: 2,
            );
          }
        } else if (e.phase >= 2.25) {
          _beam(
            canvas,
            e.position - e.aim * 28,
            e.position,
            4,
            hostile: true,
            opacity: .45,
          );
        }
      }
      if (e.formationPattern == FlightFormation.bulwark &&
          e.formationOrder > 0 &&
          e.phase >= 1.25 &&
          e.phase < 5.4) {
        final active = game.formationShieldActive(e);
        final angle = math.atan2(e.formationFacing.dy, e.formationFacing.dx);
        PixelInk.arc(
          canvas,
          e.position,
          e.radius + 10,
          angle - math.pi / 3,
          math.pi * 2 / 3,
          active ? const Color(0xFF52E9FF) : const Color(0xFFFFBA54),
          width: active ? 2 : 1,
        );
        if (active) {
          for (final leader in game.enemies.where(
            (g) =>
                g.formationId == e.formationId &&
                g.formationOrder == 0 &&
                g.hp > 0 &&
                !g.retired &&
                (g.position - e.position).distance <= 110,
          )) {
            PixelInk.line(
              canvas,
              e.position,
              leader.position,
              const Color(0xFF52E9FF),
              opacity: .5,
            );
          }
        }
      }
      // the old bulkhead aura; house bosses show their state by other means
      if (e.kind == 3 && !game.screenMode) {
        _fx(
          canvas,
          game.bossExposed ? 13 : 12,
          e.position,
          e.radius * 3.3,
          opacity: .5,
        );
      }
      // v12 telegraphs: ordinary shooters give no aim line (their glowing
      // bullets are the warning). Only lasers show a thin pre-fire line and
      // shells mark where they land with a soft, filling ring.
      if (e.kind != 3 &&
          e.tell > 0 &&
          e.formationPattern != FlightFormation.assault) {
        final weapon = content.enemyDoctrines[e.role]!.weapon;
        final explosive =
            weapon == content.EnemyArmament.highExplosive ||
            weapon == content.EnemyArmament.grenade;
        if (explosive) {
          final range = (game.position - e.position).distance.clamp(
            90.0,
            360.0,
          );
          final radius = weapon == content.EnemyArmament.grenade ? 38.0 : 46.0;
          final fill = (1 - e.tell.clamp(0, 1)).toDouble();
          final at = e.targetPoint ?? (e.position + e.aim * range);
          PixelShots.ring(
            canvas,
            at,
            radius,
            PixelShots.pink,
            width: 2,
            opacity: .45,
          );
          PixelInk.disc(
            canvas,
            at,
            radius * fill,
            PixelShots.pink,
            fill: .3,
            rim: false,
          );
        } else if (weapon == content.EnemyArmament.laser) {
          PixelShots.beam(
            canvas,
            e.position,
            e.position + e.aim * 460,
            1.6,
            PixelShots.pink,
            opacity: .35,
          );
        }
      }
      if (e.kind == 3 && game.screenMode && game.houseBossShielded) {
        // the fortress core sits inside a shield fed by its generators
        PixelShots.ring(
          canvas,
          e.position,
          e.radius * 1.12,
          PixelShots.cyan,
          width: 3,
          opacity: .55 + math.sin(game.combatTime * 6) * .2,
        );
        for (final part in game.bossParts.where((p) => p.partKind == 2)) {
          PixelShots.lightning(
            canvas,
            part.position,
            e.position,
            1.6,
            PixelShots.cyan,
            (game.combatTime * 12).floor() + part.mount.dx.round(),
            opacity: .6,
          );
        }
      }
      if (PixelStage.active) {
        _dotFoe(canvas, e);
        continue;
      }
      // house bosses with their own bodies: 3 barrage, 4 duelist
      final houseBody =
          e.kind == 3 &&
              game.screenMode &&
              game.houseBossKind != HouseBossKind.fortress
          ? (game.houseBossKind == HouseBossKind.barrage ? 3 : 4)
          : 0;
      final artKind = e.partKind > 0 ? e.partKind : houseBody;
      final partArt = artKind > 0 ? FlightSceneArt.partArt(artKind) : null;
      if (partArt != null) {
        final side =
            e.radius *
            (houseBody == 3
                ? 3.4
                : houseBody == 4
                ? 3.0
                : 2.7);
        final to = game.position - e.position;
        final turn = e.partKind == 1
            ? math.atan2(e.aim.dy, e.aim.dx) - math.pi / 2
            // the sprinkler wheel turns with its spiral
            : houseBody == 3
            ? game.houseBossSpin
            : houseBody == 4
            ? math.atan2(to.dy, to.dx) + math.pi / 2
            : 0.0;
        _shadow(canvas, e.position, side, turn, image: partArt);
        canvas.save();
        canvas.translate(e.position.dx, e.position.dy);
        if (turn != 0) canvas.rotate(turn);
        canvas.drawImageRect(
          partArt,
          Rect.fromLTWH(
            0,
            0,
            partArt.width.toDouble(),
            partArt.height.toDouble(),
          ),
          Rect.fromCenter(center: Offset.zero, width: side, height: side),
          Paint()..filterQuality = FilterQuality.medium,
        );
        canvas.restore();
        if (houseBody == 0 && e.hp < e.maxHp) {
          canvas.drawRect(
            Rect.fromLTWH(
              e.position.dx - e.radius,
              e.position.dy + e.radius + 4,
              e.radius * 2 * (e.hp / e.maxHp).clamp(0.0, 1.0),
              4,
            ),
            Paint()..color = const Color(0xFFFF6F7D),
          );
        }
        continue;
      }
      final turn =
          e.kind == 3 &&
              game.screenMode &&
              game.houseBossKind == HouseBossKind.fortress
          ? math.pi
          : e.kind == 3
          ? math.atan2(
                  game.position.dy - e.position.dy,
                  game.position.dx - e.position.dx,
                ) +
                math.pi / 2
          : e.heading + math.pi / 2;
      _shadow(
        canvas,
        e.position,
        e.radius * game.enemyArtScale(e),
        turn,
        name: e.kind == 3
            ? 'boss-${game.worldIndex.clamp(0, 9)}'
            : 'enemy-${e.role.index.clamp(0, 10)}',
      );
      canvas.save();
      canvas.translate(e.position.dx, e.position.dy);
      canvas.rotate(turn);
      // v12.19 S4: a hit flashes the plane white for a moment and pops it
      // a little larger; bosses (hit by the whole stream) flash softer
      final flash = (e.flash / .07).clamp(0.0, 1.0);
      final flashBox = Rect.fromCircle(
        center: Offset.zero,
        radius: e.radius * (e.kind == 3 ? 4 : game.enemyArtScale(e)),
      );
      if (flash > 0) {
        if (e.kind != 3) canvas.scale(1 + .07 * flash);
        canvas.saveLayer(flashBox, Paint());
      }
      if (e.kind == 3) {
        WorldArt.boss(canvas, e, game.worldIndex, game.combatTime);
      } else {
        WorldArt.enemy(
          canvas,
          e,
          game.stage.world.color,
          game.worldIndex,
          // house-stage formation planes are drawn well beyond their hitbox
          // so they read clearly (v12.4.2 user: small planes too small);
          // heavies a little less, the mid-boss keeps its own scale
          scale: game.enemyArtScale(e),
        );
      }
      if (flash > 0) {
        canvas.drawRect(
          flashBox,
          Paint()
            ..blendMode = BlendMode.srcATop
            ..color = const Color(0xFFFFFFFF)
                .withValues(alpha: (e.kind == 3 ? .3 : .8) * flash),
        );
        canvas.restore();
      }
      canvas.restore();
      if (e.kind != 3) _status(canvas, e);
      if (e.elite) {
        // mid-boss: always-on wide health bar with its title
        _gauge(
          canvas,
          e.position - Offset(0, e.radius + 14),
          math.max(e.radius * 2.6, 72),
          e.hp / e.maxHp,
          height: 8,
          fill: const Color(0xFFFF4F6A),
        );
        final title = TextPainter(
          text: TextSpan(
            text: tr('중간 보스'),
            style: const TextStyle(
              color: Color(0xFFFFE08A),
              fontSize: 12,
              fontWeight: FontWeight.w900,
              shadows: [Shadow(color: Colors.black, blurRadius: 3)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        title.paint(
          canvas,
          e.position - Offset(title.width / 2, e.radius + 32),
        );
      } else if (e.kind >= 2 && e.hp < e.maxHp) {
        _gauge(
          canvas,
          e.position - Offset(0, e.radius + 9),
          e.radius * 2,
          e.hp / e.maxHp,
        );
      }
    }
    ResolutionVfx.boss(canvas, game, reducedEffects);
    if (!game.modular &&
        !game.resolvingBoss &&
        (game.upgrades['drone'] ?? 0) > 0) {
      final at =
          game.position +
          Offset(math.cos(game.elapsed * 2), math.sin(game.elapsed * 2)) * 34;
      if (!reducedEffects) CombatVfx.ring(canvas, at, 16, CombatVfx.cyan, .4);
      PixelShots.paint(
        canvas,
        PixelShape.diamond,
        at,
        24,
        PixelShots.green,
        time: game.combatTime,
      );
    }
    // v12.17: the chick tail squad (rescue, tail, fall-off, skills)
    if (!game.resolvingBoss) {
      ChickSquadPainter.paint(canvas, game, reduced: reducedEffects);
    }
    if (game.screenMode) {
      // the cloud veil passes over the field but under the cat
      canvas.save();
      canvas.translate(game.camera.dx, game.camera.dy);
      FlightSceneArt.paintCloudVeil(
        canvas,
        Size(420, viewHeight),
        game.cloudCover,
        game.atmosphereTime,
      );
      canvas.restore();
    }
    // v12.16 구름's shadow clones fly beside the cat
    if (!hideHero && game.moduleLoadout != null && ShipSpriteArt.ready) {
      for (final clone in game.clonePositions) {
        if (!reducedEffects) {
          PixelShots.disc(canvas, clone, 30, PixelShots.cyan, opacity: .35);
        }
        canvas.save();
        canvas.translate(clone.dx, clone.dy);
        canvas.scale(AircraftGeometry.combatScale * game.bareCraftScale);
        ShipSpriteArt.paint(
          canvas,
          ShipSpriteArt.shipFor(game.shipIndex),
          Offset.zero,
          shipCombatSide / AircraftGeometry.combatScale,
          time: game.combatTime,
          hidden: {
            ...ShipSpriteArt.hiddenFor(game.moduleLoadout),
            ...game.detachedLayers,
          },
          assets: ShipSpriteArt.battleAssets,
          opacity: .55,
        );
        canvas.restore();
      }
    }
    final hero = ResolutionVfx.heroPosition(game);
    const k = AircraftGeometry.combatScale;
    if (game.resolvingBoss) {
      final thrust = 18 + (game.bossResolution?.departure ?? 0) * 80;
      for (final x in [-17.0, 17.0]) {
        _beam(
          canvas,
          hero + Offset(x, 23) * k,
          hero + Offset(x, 23 + thrust) * k,
          7 * k,
          opacity: .8,
        );
      }
    }
    canvas.save();
    canvas.translate(hero.dx, hero.dy);
    canvas.scale(k);
    // v12.16 a part merging back: the craft soars (grows) while it locks on
    if (game.mergingPart != null) canvas.scale(game.mergeScale);
    // v12.19 S3: the bare hull reads larger while parts are still shed
    canvas.scale(game.bareCraftScale);
    if (hideHero) {
      // the sortie intro is still flying the craft in
    } else if (game.moduleLoadout != null && ShipSpriteArt.ready) {
      // Authored cat airframe (ship assembly editor). The canvas is already
      // at combat scale, so one ship-canvas unit is shipCombatSide / scale.
      ShipSpriteArt.paint(
        canvas,
        ShipSpriteArt.shipFor(game.shipIndex),
        Offset.zero,
        shipCombatSide / AircraftGeometry.combatScale,
        time: game.combatTime,
        // v12.16: shed parts are missing until they merge back
        hidden: {
          ...ShipSpriteArt.hiddenFor(game.moduleLoadout),
          ...game.detachedLayers,
        },
        assets: ShipSpriteArt.battleAssets,
        attach: game.mergingPart == null
            ? null
            : (id) => InFlightAssembly.layers[game.mergingPart]!.contains(id)
                  ? game.mergeAttach
                  : 1,
        flash: game.mergingPart == null
            ? 0
            : (1 - (game.mergeProgress - InFlightAssembly.lockAt).abs() / .1)
                  .clamp(0.0, 1.0),
        // v12.9.4: the craft rolls into turns; flames stretch going forward
        bank: reducedEffects ? 0 : game.bank,
        flameScale: reducedEffects
            ? 1
            : 1 +
                  1.3 * math.max(0, game.thrust) -
                  .3 * math.max(0, -game.thrust),
      );
    }
    canvas.restore();
    if (showHitCore && !hideHero && !game.resolvingBoss) _hitCore(canvas);
    if (game.moduleShield > 0) _fx(canvas, 8, hero, 70 * k, opacity: .3);
    if (game.invincibleActive) _invincibleBubble(canvas, hero);
    if (game.hurtFlash > 0) {
      PixelFx.draw(
        canvas,
        'spark-red-5',
        hero,
        progress: 1 - game.hurtFlash.clamp(0.0, 1.0),
      );
    }
    _wingTurrets(canvas);
    if (game.moduleLoadout != null) {
      for (final e in game.moduleLoadout!.parts.entries) {
        if (e.value.definition.category != PartCategory.drone) continue;
        final points = game.droneFormation(
          e.key,
          e.value,
          game.partStats(e.key).count,
        );
        for (var i = 0; i < points.length; i++) {
          if (game.droneHealth(e.key, i) <= 0) continue;
          final at =
              points[i] +
              (reducedEffects ? Offset.zero : game.droneVisualOffset(e.key, i));
          canvas.save();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(game.droneVisualAngle(e.key, e.value, i, points[i]));
          // v11: the drone is a PNG sprite (no code-drawn shapes).
          ShipSpriteArt.paintDrone(canvas, 30);
          canvas.restore();
          _gauge(
            canvas,
            at + const Offset(0, 12),
            20,
            (game.droneHealth(e.key, i) / game.partStats(e.key).droneHealth)
                .clamp(0, 1),
          );
        }
      }
      // Belly/top guns start inside the hull silhouette. Keep their real first
      // flight pixels visible instead of hiding the muzzle under the airframe.
      for (final shot in game.shots) {
        if (shot.weapon.startsWith('part:') &&
            onScreen(shot.position, shot.radius)) {
          _shot(canvas, shot);
        }
      }
    }
    if (!reducedEffects) {
      int drawn = 0;
      for (final p in game.sparks) {
        if (!onScreen(p.position, 16)) continue;
        if (++drawn > 96) break;
        // a spark lives .3-.8 s; play its sheet over the last .8
        final age = (1 - p.life / .8).clamp(0.0, 1.0);
        if (p.kind == 2 && drawn % 3 == 0 || p.kind == 0 && drawn % 6 == 0) {
          _fx(canvas, 0, p.position, p.kind == 2 ? 72 : 28, progress: age);
        }
        PixelFx.draw(
          canvas,
          p.kind == 1 ? 'mote-gold' : 'mote-fire',
          p.position,
          progress: age,
        );
      }
    }
    CombatVfx.over(canvas, game, reducedEffects);
    ResolutionVfx.flash(canvas, game, reducedEffects);
    canvas.restore();
  }

  /// v14: an enemy on the pixel stage — always upright and facing the cat's
  /// side of the screen, two frames, white-out when hit, shadow below.
  void _dotFoe(Canvas canvas, Foe e) {
    final name = e.partKind > 0
        ? 'part-${e.partKind}'
        : e.kind == 3
        ? 'boss-0'
        : e.elite
        ? 'enemy-mid'
        : 'enemy-${e.role.index.clamp(0, 10)}';
    final time = reducedEffects ? 0.0 : game.combatTime + e.phase;
    final reach = e.kind == 3 ? 16.0 : 9.0;
    PixelStage.sprite(
      canvas,
      name,
      e.position + Offset(reach * .7, reach),
      time: time,
      silhouette: PixelStage.shadowInk,
    );
    PixelStage.sprite(
      canvas,
      name,
      e.position,
      time: time,
      white: (e.flash / .07).clamp(0.0, 1.0) * (e.kind == 3 ? .3 : .85),
    );
    if (e.partKind > 0) {
      if (e.hp < e.maxHp) {
        _gauge(
          canvas,
          e.position + Offset(0, e.partKind == 1 ? 40 : -38),
          e.radius * 2,
          e.hp / e.maxHp,
        );
      }
      return;
    }
    if (e.kind == 3) return;
    _status(canvas, e);
    if (e.elite) {
      final top = e.position - Offset(0, e.radius + 34);
      _gauge(
        canvas,
        top,
        84,
        e.hp / e.maxHp,
        height: 8,
        fill: const Color(0xFFFF4F6A),
      );
      PixelStage.text(
        canvas,
        tr('중간 보스'),
        top - const Offset(0, 16),
        const Color(0xFFFFE24E),
      );
    } else if (e.kind >= 2 && e.hp < e.maxHp) {
      _gauge(
        canvas,
        e.position - Offset(0, e.radius + 20),
        e.radius * 2,
        e.hp / e.maxHp,
      );
    }
  }

  /// v12.19 S6: a dark backing under every enemy bullet, so the pink and
  /// violet rounds stay readable over red roofs and flower beds (a smooth
  /// round shadow since v13.1).
  void _hostileBacking(Canvas canvas, bool Function(Offset, double) onScreen) {
    const d = PixelFx.dot;
    final path = Path();
    var any = false;
    for (final s in game.shots) {
      if (!s.hostile || s.kind == 23 || s.kind == 24) continue;
      if (!onScreen(s.position, s.radius)) continue;
      final big = s.weapon == 'enemy-big';
      final r = (big ? 13.0 : math.max(7.0, s.radius * 1.8)) + d;
      path.addOval(Rect.fromCircle(center: s.position, radius: r));
      any = true;
    }
    if (any) {
      canvas.drawPath(
        path,
        Paint()
          ..isAntiAlias = !PixelStage.active
          ..color = const Color(0x991A0B24),
      );
    }
  }

  /// v12.19 S2: the hit core — a dark ring with a bright centre the size of
  /// [GameEngine.hitRadius], so the player sees exactly what the enemy
  /// bullets must touch (smooth since v13.1).
  void _hitCore(Canvas canvas) {
    final c = game.position, r = game.hitRadius;
    if (PixelStage.active) {
      PixelInk.disc(canvas, c, 7, PixelShots.pink, fill: 1, core: true);
      return;
    }
    canvas.drawCircle(c, r + 2.5, Paint()..color = const Color(0xE01A1030));
    canvas.drawCircle(c, r * .85, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(covariant BattlePainter oldDelegate) => true;
}
