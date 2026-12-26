import '../l10n/app_language.dart';

import 'package:flutter/material.dart';

import '../art/ui_kit.dart';
import '../services/audio_director.dart';
import 'game_motion.dart';
import 'game_decor.dart';

import 'components.dart';
import 'game_theme.dart';

/// Titles and categories stay fixed; only repeated products/rewards scroll.
class CatalogTabs extends StatelessWidget {
  const CatalogTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.tight = false,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int>? onSelected;
  final bool tight;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    if (labels.isEmpty) return const SizedBox();
    final scaler = MediaQuery.textScalerOf(context);
    var requiredWidth = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(
          text: tr(label),
          style: const TextStyle(
            fontFamily: 'Mulmaru',
            fontSize: GameType.label,
          ),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      // four or more pages share one row with tighter caps (v13 정비)
      final width = painter.width + (tight || labels.length >= 4 ? 28 : 52);
      if (width > requiredWidth) requiredWidth = width;
      painter.dispose();
    }
    Widget chip(int i) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: GameTab(
        label: labels[i],
        selected: selected == i,
        tight: tight,
        onTap: onSelected == null ? null : () => onSelected!(i),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: LayoutBuilder(
        builder: (context, bounds) {
          var columns = labels.length;
          while (columns > 1 && bounds.maxWidth / columns < requiredWidth) {
            columns--;
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var first = 0; first < labels.length; first += columns)
                Row(
                  children: [
                    for (var slot = 0; slot < columns; slot++)
                      Expanded(
                        child: first + slot < labels.length
                            ? chip(first + slot)
                            : const SizedBox(),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// v12.8: a ribbon title over a status plate, with an optional mascot.
class CatalogHeader extends StatelessWidget {
  const CatalogHeader({
    super.key,
    required this.title,
    required this.status,
    required this.icon,
    this.action,
    this.localizeStatus = true,
    this.mascot,
    this.facts,
    this.showTitle = true,
  });
  final bool localizeStatus;

  /// v13 L4: inside a hub that already names the page, only the plate shows.
  final bool showTitle;

  /// v12.14: labelled values shown on the plate instead of [status]
  /// ("Lv.3 · 350 XP · 12일 남음" → 등급 Lv.3 / XP 350 / 남은 기간 12일).
  final List<GameFact>? facts;
  final String title, status;
  final IconData icon;
  final Widget? action;

  /// A [Mascot] pose shown beside the title instead of the small icon.
  final String? mascot;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return StaggerIn(
      index: 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
        child: Column(
          children: [
            if (showTitle)
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Center(
                      child: mascot != null
                          ? MascotImage(mascot!, size: 60)
                          : RasterIcon(icon, size: 40),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: RibbonTitle(title, width: 320, height: 56),
                    ),
                  ),
                  SizedBox(width: 64, child: Center(child: action)),
                ],
              ),
            if (facts != null)
              UiKitFrame(
                'plate',
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 3,
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 14,
                  children: [
                    for (final f in facts!)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${tr(f.label)} ',
                              style: TextStyle(
                                color: f.tone.color,
                                fontSize: GameUi.caption,
                              ),
                            ),
                            TextSpan(
                              text: tr(f.value),
                              style: const TextStyle(
                                color: GameColors.text,
                                fontSize: GameType.body,
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(height: GameType.line),
                      ),
                  ],
                ),
              )
            else if (status.isNotEmpty)
              UiKitFrame(
                'plate',
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 3,
                ),
                child: Text(
                  localizeStatus ? tr(status) : status,
                  style: const TextStyle(
                    fontSize: GameType.body,
                    height: GameType.line,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class CatalogCard extends StatelessWidget {
  const CatalogCard({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// v12.8 game kit tab: the chosen one glows orange and sits raised.
class GameTab extends StatelessWidget {
  const GameTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tight = false,
  });
  final String label;
  final bool selected, tight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Semantics(
      button: true,
      selected: selected,
      label: tr(label),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                AudioDirector.current?.unlock();
                AudioDirector.current?.play('select');
                onTap!();
              },
        child: AnimatedScale(
          scale: selected ? 1.0 : .94,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: UiKitFrame(
            selected ? 'tab_on' : 'tab_off',
            padding: EdgeInsets.symmetric(
              horizontal: tight ? 6 : 10,
              vertical: tight ? 12 : 10,
            ),
            child: SizedBox(
              width: double.infinity,
              child: Text(
                tr(label),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? GameColors.text : GameColors.textSoft,
                  fontFamily: 'Mulmaru',
                  fontSize: GameType.label,
                  shadows: const [
                    Shadow(color: GameColors.goldShadow, offset: Offset(0, 2)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
