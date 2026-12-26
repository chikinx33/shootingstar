import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'package:flutter/material.dart';

import '../art/town_art.dart';
import 'game_ui.dart';
import 'reward_flight.dart';
import 'game_layout.dart';
import 'kraft.dart';
import 'game_theme.dart';

/// The bar under every tab: a strip of cardboard whose open tab is lifted
/// out of it.
class FlightNavigation extends StatelessWidget {
  const FlightNavigation({
    super.key,
    required this.selected,
    required this.onSelect,
  });
  final int selected;
  final ValueChanged<int> onSelect;

  static const height = 82.0;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    // the buttons run to the screen edge; only a gesture bar lies under them
    return KraftBox(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (tab, label, art) in entries)
              Expanded(
                child: Semantics(
                  selected: selected == tab,
                  button: true,
                  child: InkWell(
                    onTap: audible(() => onSelect(tab)),
                    child: _NavCell(
                      art: art,
                      label: tr(label),
                      selected: selected == tab,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// (tab, label, picture) in bar order. The mission tab (6) has no button:
  /// the lobby's board, mailbox and delivery chick lead there.
  static const entries = [
    (5, '상점', 'nav-shop'),
    (2, '격납고', 'nav-hangar'),
    (0, '동네', 'nav-town'),
    (7, '둥지', 'nav-nest'),
    (3, '캣타워', 'nav-tower'),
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
        TownPicture(art, cells: const Size(24, 20)),
        Text(
          label,
          maxLines: 1,
          style: GameType.style(
            GameUi.navigationLabel,
            color: Kraft.ink,
            height: GameType.line,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
    if (!selected) {
      return Padding(padding: const EdgeInsets.only(top: 6), child: column);
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: -10,
          bottom: 0,
          child: KraftBox(
            face: Kraft.cheeseLit,
            shade: Kraft.cheese,
            ribs: false,
            child: column,
          ),
        ),
      ],
    );
  }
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
    this.sky,
  });
  final String image;
  final String label;
  final int value;
  final VoidCallback onTap;

  /// Over the lobby's sky there is no plate, only lettering in this colour.
  final Color? sky;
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
            child: _plate(
              Row(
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
                        style:
                            GameType.style(
                              GameType.body,
                              color: sky ?? GameColors.text,
                              height: GameType.line,
                            ).copyWith(
                              // light lettering keeps a dark edge over walls
                              shadows: sky == Kraft.tape
                                  ? GameType.rim(GameType.body, Kraft.dark)
                                  : null,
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

  Widget _plate(Widget child) => sky != null
      ? SizedBox(height: 48, child: child)
      : StickerBox(
          color: GameColors.ink,
          drop: false,
          padding: const EdgeInsets.fromLTRB(4, 5, 8, 5),
          child: child,
        );
}

// Full values remain available to screen readers through ResourceCounter.
String _shortValue(int value) => value >= 1000000
    ? '${(value / 1000000).round()}M'
    : value >= 1000
    ? '${(value / 1000).round()}K'
    : '$value';
