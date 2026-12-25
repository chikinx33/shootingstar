import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/game_theme.dart';

/// Every panel, plate, slot, tab, button and ribbon: a flat night-blue (or
/// gold) fill inside one cream dot line, its corners cut in steps by the dot
/// screen (`lib/art/dot_screen.dart`).
abstract final class UiKit {
  static const root = 'assets/art/ui_v13/';

  /// Kept for older call sites: the sticker kit needs no loading.
  static Future<void> load() => Future.value();

  /// Sticker fill of each piece name.
  static Color fillOf(String name) => switch (name) {
    'panel' || 'ribbon' => GameColors.panel,
    'plate' || 'slot' || 'track' => GameColors.ink,
    'tab_on' => GameColors.butter,
    'tab_off' => GameColors.night,
    'btn_yellow' => GameColors.coral,
    'btn_blue' => GameColors.raised,
    'slot_r0' => GameColors.steel,
    'slot_r1' => GameColors.mint,
    'slot_r2' => GameColors.skyPale,
    'slot_r3' => GameColors.lavender,
    'slot_r4' => GameColors.butter,
    'slot_r5' => GameColors.blush,
    _ => GameColors.panel,
  };

  /// Picks the piece for a classic panel skin: wide short shapes are
  /// buttons/tabs/plates, everything else a panel. Null keeps a plain
  /// sticker in the caller's colour.
  static String? pieceFor(int skin, Rect target, Color? color) {
    if (color != null) return null;
    final pill = target.height <= 110 && target.width >= target.height * 1.15;
    return switch (skin) {
      0 => pill ? 'plate' : 'panel',
      1 => pill ? 'tab_on' : 'slot',
      2 => pill ? 'btn_yellow' : 'panel',
      3 => pill ? 'btn_blue' : 'panel',
      4 => pill ? 'tab_off' : 'slot',
      _ => null,
    };
  }

  /// Draws piece [name] as a sticker over [dst]. Always true.
  static bool paint(
    Canvas canvas,
    String name,
    Rect dst, {
    double corner = 24,
    double opacity = 1,
  }) {
    sticker(
      canvas,
      dst,
      fillOf(name),
      radius: name == 'ribbon' || name == 'track' ? dst.height / 2 : null,
      opacity: opacity,
    );
    if (name.startsWith('btn_')) _bevel(canvas, dst, fillOf(name), opacity);
    return true;
  }

  /// A lit row along the top of a button and a dark one along its bottom.
  static void _bevel(Canvas canvas, Rect dst, Color fill, double opacity) {
    if (dst.height < 30 || dst.width < 40) return;
    const row = GameSticker.line;
    Color a(Color c) => c.withValues(alpha: opacity.clamp(0, 1));
    final inset = row * 4;
    canvas
      ..drawRect(
        Rect.fromLTWH(
          dst.left + inset,
          dst.top + row,
          dst.width - inset * 2,
          row,
        ),
        Paint()..color = a(Color.lerp(fill, Colors.white, .45)!),
      )
      ..drawRect(
        Rect.fromLTWH(
          dst.left + inset,
          dst.bottom - row * 2.5,
          dst.width - inset * 2,
          row * 1.5,
        ),
        Paint()..color = a(Color.lerp(fill, const Color(0xFF7A2C10), .4)!),
      );
  }

  /// One sticker: solid drop, flat [fill], bold outline. [radius] defaults
  /// to a pill for short shapes and 18 for panels.
  static void sticker(
    Canvas canvas,
    Rect dst,
    Color fill, {
    double? radius,
    double opacity = 1,
    bool drop = true,
    Color line = GameColors.outline,
  }) {
    if (dst.isEmpty) return;
    final small = dst.shortestSide < 28;
    final width = small ? GameSticker.lineSmall : GameSticker.line;
    final down = drop && !small ? GameSticker.drop : 0.0;
    final body = Rect.fromLTRB(
      dst.left + width / 2,
      dst.top + width / 2,
      dst.right - width / 2,
      dst.bottom - width / 2 - down,
    );
    if (body.isEmpty) return;
    final r = math.min(
      // near-square slots keep their corners; strips are rounder
      radius ?? (body.width < body.height * 1.3 ? 10.0 : 18.0),
      body.shortestSide / 2,
    );
    final shape = RRect.fromRectAndRadius(body, Radius.circular(r));
    Color a(Color c) => c.withValues(alpha: c.a * opacity.clamp(0, 1));
    if (down > 0) {
      canvas.drawRRect(
        shape.shift(Offset(0, down)),
        Paint()..color = a(GameColors.stickerShadow),
      );
    }
    canvas.drawRRect(shape, Paint()..color = a(fill));
    canvas.drawRRect(
      shape,
      Paint()
        ..color = a(line)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }
}

/// A kit piece as a widget background, e.g. a ribbon title or a plate.
class UiKitFrame extends StatelessWidget {
  const UiKitFrame(
    this.piece, {
    super.key,
    required this.child,
    this.corner = 24,
    this.padding = EdgeInsets.zero,
  });
  final String piece;
  final Widget child;
  final double corner;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _KitPainter(piece, corner),
    child: Padding(padding: padding, child: child),
  );
}

class _KitPainter extends CustomPainter {
  const _KitPainter(this.piece, this.corner);
  final String piece;
  final double corner;
  @override
  void paint(Canvas canvas, Size size) =>
      UiKit.paint(canvas, piece, Offset.zero & size, corner: corner);
  @override
  bool shouldRepaint(_KitPainter old) =>
      old.piece != piece || old.corner != corner;
}
