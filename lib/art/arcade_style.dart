import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/game_theme.dart';
import 'ui_kit.dart';

/// v13 sticker panels (see [UiKit]): every classic panel skin is a
/// code-drawn sticker; [color] gives a plain sticker in that colour.
abstract final class ArcadeStyle {
  static const ink = GameColors.ink;
  static const panel = GameColors.panel;
  static const outline = GameColors.outline;
  static const gold = GameColors.gold;
  static const blue = GameColors.skyPale;
  static const muted = GameColors.muted;

  static const panelColors = [
    panel,
    GameColors.skyPale,
    GameColors.butter,
    GameColors.lavender,
    GameColors.night,
    GameColors.mint,
  ];

  static void paintPanel(
    Canvas canvas,
    int skin,
    Rect target, {
    double border = 12,
    Color? color,
  }) {
    if (target.isEmpty) return;
    final piece = UiKit.pieceFor(skin, target, color);
    if (piece != null) {
      UiKit.paint(canvas, piece, target);
      return;
    }
    const fills = [
      GameColors.panel,
      GameColors.skyPale,
      GameColors.butter,
      GameColors.lavender,
      GameColors.night,
      GameColors.mint,
      GameColors.peach,
      GameColors.lavender,
    ];
    final r = math.min(border * 1.5, 18.0);
    UiKit.sticker(
      canvas,
      target,
      color ?? fills[skin.clamp(0, 7)],
      radius: target.height <= 72 ? null : r,
    );
  }
}
