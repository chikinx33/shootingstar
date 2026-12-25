import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'lobby_cat_hero.dart';

import 'supporter_cosmetic.dart';

import '../art/flight_scene_art.dart';
import '../art/game_icons.dart';
import '../data/content.dart';
import '../data/profile.dart';
import 'components.dart';
import 'arcade_home_widgets.dart';
import 'ship_hangar.dart';
import 'game_layout.dart';
import 'game_ui.dart';
import 'game_theme.dart';
import 'dot_hud.dart';
import '../art/raster_assets.dart';

/// Fixed launch board (v13 L2, user 2026-12-11): the cat on its cushion is
/// the centre; three shortcuts on the left (missions, patrol, season); the
/// stage pill right above one big coral 출격 with 훈련 and 가이드 beside it.
class FixedLobby extends StatelessWidget {
  const FixedLobby({
    super.key,
    required this.profile,
    required this.onChapter,
    required this.onLaunch,
    required this.onTraining,
    required this.onGuide,
    required this.onActivity,
    required this.onSeason,
  });
  final Profile profile;
  final VoidCallback onChapter, onLaunch, onTraining, onGuide, onSeason;
  final ValueChanged<int> onActivity;

  /// Launch row and stage pill below the field.
  static const _bottom = 148.0;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Padding(
      key: const Key('fixed-lobby'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: LayoutBuilder(
        builder: (context, board) {
          final tight = board.maxHeight < 400;
          final gap = tight ? 4.0 : 8.0;
          final size = tight ? 60.0 : 70.0;
          // three tall shortcuts with two-step pictures need 292
          final short = board.maxHeight - _bottom < 292;
          Widget shortcut(
            String art,
            String label,
            String visible,
            VoidCallback action, {
            int badge = 0,
          }) => Badge(
            isLabelVisible: badge > 0,
            backgroundColor: GameColors.danger,
            offset: const Offset(-2, 2),
            label: Text(
              '$badge',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: GameType.micro),
            ),
            child: BridgeAction(
              art: art,
              label: label,
              displayLabel: visible,
              height: short ? 66 : 92,
              compact: short,
              width: size,
              onTap: audible(action)!,
            ),
          );
          return Stack(
            children: [
              // the room above the launch controls: cat and shortcuts
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: _bottom,
                child: IgnorePointer(
                  child: SizedBox.expand(key: Key('fixed-lobby-field')),
                ),
              ),
              ..._standingCat(context, board, tight),
              Positioned(
                left: 0,
                top: 0,
                child: Column(
                  key: const Key('fixed-lobby-shortcuts'),
                  children: [
                    shortcut(
                      'mission',
                      profile.questAttention > 0
                          ? '임무 · 보상 ${profile.questAttention}개'
                          : '임무',
                      '임무',
                      () => onActivity(1),
                      badge: profile.questAttention,
                    ),
                    SizedBox(height: gap),
                    shortcut('patrol', '순찰', '순찰', () => onActivity(3)),
                    SizedBox(height: gap),
                    shortcut('season', '시즌 보상', '시즌', onSeason),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _stagePill(),
                    SizedBox(height: tight ? 6 : 10),
                    Row(
                      children: [
                        _launchSide(
                          '45초 훈련',
                          '훈련',
                          Icons.timer_outlined,
                          GameColors.mint,
                          onTraining,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: _launchButton()),
                        const SizedBox(width: 8),
                        _launchSide(
                          '비행 가이드',
                          '가이드',
                          Icons.question_mark,
                          GameColors.ink,
                          onGuide,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// "1-1 민지네 집 ›": the stage to fly; it opens the chapter map.
  Widget _stagePill() {
    final stage = profile.selectedStage;
    return Semantics(
      button: true,
      label: tr('챕터 선택'),
      excludeSemantics: true,
      onTap: audible(onChapter),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: audible(onChapter),
        // a finger-sized pill: at least 48 high
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: StickerBox(
            drop: false,
            color: GameColors.ink,
            padding: const EdgeInsets.fromLTRB(18, 7, 10, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${stage ~/ 10 + 1}-${stage % 10 + 1}',
                  style: GameType.style(
                    GameType.label,
                    color: GameColors.ember,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(width: 8),
                if (profile.nightSortie) ...[
                  const DotIcon('icon-moon', dot: 2),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    tr(stages[stage].name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GameType.style(
                      GameType.label,
                      weight: FontWeight.w900,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const RasterIcon(
                  Icons.chevron_right,
                  size: 26,
                  color: GameColors.textSoft,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The one coral action of the lobby, with the rocket-cat picture.
  Widget _launchButton() => GameActionButton(
    key: const Key('launch'),
    displayLabel: '출격',
    primary: true,
    image: GameIcons.launch,
    onPressed: audible(onLaunch),
    label: '${stages[profile.selectedStage].name} · 출격',
  );

  /// The cat stands on the cushion painted in the living room: its feet go
  /// where [GameBackdrop] draws the cushion for this screen size. On short
  /// screens it is lifted only as far as its name needs above the launch row.
  List<Widget> _standingCat(
    BuildContext context,
    BoxConstraints board,
    bool tight,
  ) {
    // The board sits inside the backdrop with this padding (see build).
    const inset = Offset(12, 8);
    final cushion =
        FlightSceneArt.coverPoint(
          Size(board.maxWidth + 24, board.maxHeight + 14),
          FlightSceneArt.lobbyArtSize,
          FlightSceneArt.lobbyCushion,
        ) -
        inset;
    final nameHeight = tight
        ? 0.0
        : MediaQuery.textScalerOf(context).scale(24) * 1.3 + 6;
    // shortcuts sit beside the cat; the launch block below
    const top = 8.0, bottom = _bottom;
    final floor = math.min(cushion.dy, board.maxHeight - bottom - nameHeight);
    final feet = LobbyCatHero.feetOf(profile);
    // The picture's box stays clear of the 70px shortcut column.
    const side = 74.0;
    final size = [
      230.0,
      (floor - top) / feet.dy,
      (cushion.dx - side) / feet.dx,
      (board.maxWidth - side - cushion.dx) / (1 - feet.dx),
    ].reduce(math.min).clamp(64.0, 230.0);
    final ship = ships[profile.selectedShip];
    return [
      Positioned(
        left: cushion.dx - feet.dx * size,
        top: floor - feet.dy * size,
        child: SupporterCosmetic(
          active: profile.commerce?.cosmeticActive == true,
          child: LobbyCatHero(
            profile: profile,
            size: size,
            onSelectShip: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ShipHangar(profile: profile),
              ),
            ),
          ),
        ),
      ),
      if (!tight)
        Positioned(
          left: 0,
          right: 0,
          top: floor + size * .02,
          child: IgnorePointer(
            child: Center(
              child: StickerBox(
                drop: false,
                color: GameColors.ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 3,
                ),
                child: Text(
                  message("Lv.{0}  {1}", [
                    profile.pilotLevel + 1,
                    tr(ship.name),
                  ]),
                  key: const Key('lobby-cat-name'),
                  style: const TextStyle(
                    fontSize: GameType.body,
                    fontWeight: FontWeight.w900,
                    color: GameColors.text,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  /// Training/guide beside the launch: round stickers.
  Widget _launchSide(
    String label,
    String visible,
    IconData icon,
    Color color,
    VoidCallback action,
  ) => Semantics(
    label: tr(label),
    button: true,
    excludeSemantics: true,
    onTap: audible(action),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: audible(action),
      child: SizedBox(
        width: 66,
        height: 70,
        child: StickerBox(
          color: color,
          radius: 33,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RasterIcon(icon, size: 26, color: GameColors.text),
              Text(
                tr(visible),
                style: const TextStyle(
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
