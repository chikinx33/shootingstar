import 'package:flutter/material.dart';

import '../art/pixel_fx.dart';
import '../art/ship_sprite_art.dart';

import '../data/ship_modules.dart';
import '../game/engine.dart';

/// Pictures of weapons and skills outside the card box (statistics, rewards).
abstract final class SkillCardArt {
  static const root = 'assets/art/cards_v13/';

  /// v12.18: the card-screen glows are pixel stills (tools/pixelfx_fx).
  static String fx(String name) => '${PixelFx.root}ui_$name.webp';

  /// Illustration for [choice], or null when it has none (special cards).
  static String? art(UpgradeChoice choice) {
    final id = choice.id.contains('|')
        ? choice.id.substring(choice.id.indexOf('|') + 1)
        : choice.id;
    final base = _weapons[id] ?? _passives[id];
    if (base == null) return null;
    final ultimate = choice.growth == 'ult' && _weapons.containsKey(id);
    return '$root${ultimate ? 'ult_$base' : base}.webp';
  }

  static const _weapons = {
    'part:W1': 'vulcan',
    'part:W4': 'vulcan',
    'part:W3': 'mortar',
    'paw:bounce': 'bounce',
    'paw:crescent': 'crescent',
    'paw:laser': 'laser',
    'paw:orbit': 'orbit',
    'paw:yarn': 'yarn',
    'paw:zap': 'zap',
  };
  static const _passives = {
    'attack': 'attack',
    'cooldown': 'cooldown',
    'hull': 'hull',
    'magnet': 'magnet',
    'speed': 'speed',
    'repair': 'repair',
  };
}

/// A mounted part's picture: the skill-card illustration for the weapons
/// that have one (vulcan, rear mortar), its module icon otherwise.
Widget partIllustration(ModulePart part, {double size = 72}) {
  final name = part.name;
  final art = name.contains('발칸')
      ? 'vulcan'
      : name.contains('자주포')
      ? 'mortar'
      : null;
  return art == null
      ? ShipSpriteArt.partSprite(part, size)
      : Image.asset(
          '${SkillCardArt.root}$art.webp',
          width: size,
          height: size,
          fit: BoxFit.contain,
        );
}
