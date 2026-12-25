import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'package:flutter/material.dart';

import '../main.dart';
import 'game_ui.dart';
import 'reward_flight.dart';
import 'game_layout.dart';
import 'game_theme.dart';

/// Original Flutter art informed by the supplied reference's hierarchy:
/// strong silhouettes, outlined surfaces and a larger central battle tab.
class FlightNavigation extends StatelessWidget {
  const FlightNavigation({
    super.key,
    required this.selected,
    required this.onSelect,
  });
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    // v13: a paper bar under a bold line; the open tab is a butter
    // sticker lifted out of the bar.
    return Container(
      decoration: const BoxDecoration(
        color: GameColors.panel,
        border: Border(
          top: BorderSide(color: GameColors.outline, width: GameSticker.line),
        ),
      ),
      // the buttons run to the screen edge: no padding under them
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: SizedBox(
        height:
            82 +
            24 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in entries)
              Expanded(
                flex: entry.$1 == 0 ? 12 : 10,
                child: Semantics(
                  selected: selected == entry.$1,
                  button: true,
                  child: InkWell(
                    onTap: audible(() => onSelect(entry.$1)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _NavCell(
                        art: entry.$3,
                        label: tr(entry.$2),
                        selected: selected == entry.$1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// (tab, label, menu art) in bar order (L1, user 2026-12-11).
  static const entries = [
    (5, '보급', 'supply'),
    (2, '정비', 'hangar'),
    (0, '출격', 'launch'),
    (3, '도전', 'challenge'),
    (6, '임무', 'mission'),
  ];
}

class _NavCell extends StatelessWidget {
  const _NavCell({
    required this.art,
    required this.label,
    required this.selected,
  });
  final String art, label;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final column = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // 20 dots tall, two steps each
        MenuArtIcon(art, size: 52),
        Text(
          label,
          maxLines: 1,
          style: GameType.style(
            GameUi.navigationLabel,
            weight: FontWeight.w900,
            color: selected ? GameColors.text : GameColors.textSoft,
            height: GameType.line,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
    return selected
        ? StickerBox(color: GameColors.butter, radius: 16, child: column)
        : column;
  }
}

/// Menu art (tools/pixel_art/icons.py):
/// mission, season, hangar, patrol, guild, achievement, supply, growth,
/// launch, challenge, research.
class MenuArtIcon extends StatelessWidget {
  const MenuArtIcon(this.name, {super.key, this.size = 40});

  /// Every menu picture the lobby and its navigation show.
  static const lobby = [
    'mission',
    'season',
    'hangar',
    'patrol',
    'guild',
    'achievement',
    'supply',
    'growth',
    'launch',
    'challenge',
    'research',
  ];
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/art/menu_v13/$name.webp',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    fit: BoxFit.contain,
  );
}

/// The three lobby currencies, each with the picture of what it is.
abstract final class CurrencyArt {
  static const churu = 'assets/art/icons_v11/churu.webp';
  static const stardust = 'assets/art/icons_v14/stardust.webp';
  static const gearTicket = 'assets/art/menu_v13/gear_ticket.webp';
}

/// A header currency: picture and amount only. The name stays available as
/// a long-press tooltip and to screen readers.
class ResourceCounter extends StatelessWidget {
  const ResourceCounter({
    super.key,
    required this.image,
    required this.label,
    required this.value,
    required this.onTap,
  });
  final String image;
  final String label;
  final int value;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return RewardTarget(
      name: label,
      child: Tooltip(
        message: tr(label),
        child: Semantics(
          label: '${tr(label)} $value',
          button: true,
          excludeSemantics: true,
          child: InkWell(
            onTap: audible(onTap),
            borderRadius: BorderRadius.circular(10),
            child: StickerBox(
              color: GameColors.ink,
              drop: false,
              padding: const EdgeInsets.fromLTRB(4, 5, 8, 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    image,
                    width: 30,
                    height: 30,
                    filterQuality: FilterQuality.medium,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tr(_shortValue(value)),
                        maxLines: 1,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: GameType.body,
                          height: GameType.line,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BridgeAction extends StatelessWidget {
  const BridgeAction({
    super.key,
    required this.art,
    required this.label,
    required this.onTap,
    this.color = cyan,
    this.displayLabel,
    this.height = 84,
    this.width = 76,
    this.compact = false,
  });

  /// A [MenuArtIcon] name.
  final String art;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final String? displayLabel;
  final double height, width;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Semantics(
      label: tr(label),
      button: true,
      excludeSemantics: true,
      onTap: audible(onTap),
      child: SizedBox(
        width: width,
        height: height,
        child: TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            foregroundColor: GameColors.text,
            backgroundColor: Colors.transparent,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          onPressed: audible(onTap),
          child: StickerBox(
            radius: 16,
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 2),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(width: double.infinity),
                MenuArtIcon(art, size: compact ? 27 : 52),
                Text(
                  tr(displayLabel ?? label),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: GameType.caption,
                    height: GameType.line,
                    fontWeight: FontWeight.w900,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Full values remain available to screen readers through ResourceCounter.
String _shortValue(int value) => value >= 1000000
    ? '${(value / 1000000).round()}M'
    : value >= 1000
    ? '${(value / 1000).round()}K'
    : '$value';
