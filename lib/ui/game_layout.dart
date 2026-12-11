import 'package:flutter/material.dart';

import '../art/ui_kit.dart';
import '../l10n/app_language.dart';
import 'catalog_screens.dart';
import 'game_decor.dart';
import 'game_motion.dart';
import 'game_theme.dart';
import 'info_dialog.dart';

/// v12.21 screen template of every lobby tab except 출격 (user 2026-12-11:
/// one system for every screen).
///
/// ```
/// [마스코트 56] [   리본 제목   ] [도움말 ? 56]   ← always this row
/// [ 하위 탭 | 하위 탭 | 하위 탭 ]                 ← only when the tab has pages
/// [ body: fills the rest, no page scroll ]
/// ```
/// The mascot and the help slot keep the ribbon centred even when a tab
/// has no help.
class LobbyPage extends StatelessWidget {
  const LobbyPage({
    super.key,
    required this.title,
    required this.mascot,
    required this.body,
    this.help,
    this.tabs,
    this.selected = 0,
    this.onTab,
  });

  final String title;

  /// A [Mascot] pose.
  final String mascot;
  final Widget body;

  /// Opens the tab's rules (shown as the ? button).
  final VoidCallback? help;
  final List<String>? tabs;
  final int selected;
  final ValueChanged<int>? onTab;

  static const headerHeight = 52.0;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Column(
      children: [
        LobbyPageHeader(title: title, mascot: mascot, help: help),
        if (tabs != null)
          CatalogTabs(labels: tabs!, selected: selected, onSelected: onTab),
        Expanded(child: body),
      ],
    );
  }
}

/// The header row of [LobbyPage], also usable alone at the top of a list.
class LobbyPageHeader extends StatelessWidget {
  const LobbyPageHeader({
    super.key,
    required this.title,
    required this.mascot,
    this.help,
  });
  final String title, mascot;
  final VoidCallback? help;

  @override
  Widget build(BuildContext context) => StaggerIn(
    index: 0,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        GameSpace.xs,
        GameSpace.xs,
        GameSpace.xs,
        0,
      ),
      child: SizedBox(
        height: LobbyPage.headerHeight,
        child: Row(
          children: [
            SizedBox(
              width: 56,
              child: Center(child: MascotImage(mascot, size: 50)),
            ),
            Expanded(
              child: Center(
                child: RibbonTitle(
                  title,
                  width: 280,
                  height: 48,
                  size: GameType.heading,
                ),
              ),
            ),
            SizedBox(
              width: 56,
              child: help == null
                  ? null
                  : Center(
                      child: InfoAction(label: '도움말', onPressed: help!),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// v13 "스티커 플랫": a die-cut sticker behind [child] — flat [color], the
/// bold dark-brown outline and a solid drop (see [UiKit.sticker]). Short
/// shapes become pills unless [radius] is given.
class StickerBox extends StatelessWidget {
  const StickerBox({
    super.key,
    required this.child,
    this.color = GameColors.panel,
    this.radius,
    this.drop = true,
    this.padding = EdgeInsets.zero,
  });
  final Widget child;
  final Color color;
  final double? radius;
  final bool drop;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _StickerPainter(color, radius, drop),
    child: Padding(
      padding: padding + EdgeInsets.only(bottom: drop ? GameSticker.drop : 0),
      child: child,
    ),
  );
}

class _StickerPainter extends CustomPainter {
  const _StickerPainter(this.color, this.radius, this.drop);
  final Color color;
  final double? radius;
  final bool drop;
  @override
  bool hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) => UiKit.sticker(
    canvas,
    Offset.zero & size,
    color,
    radius: radius,
    drop: drop,
  );
  @override
  bool shouldRepaint(_StickerPainter old) =>
      old.color != color || old.radius != radius || old.drop != drop;
}
