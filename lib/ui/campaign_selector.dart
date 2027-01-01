import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'package:flutter/material.dart';

import '../art/toon_assets.dart';
import '../data/content.dart';
import '../data/houses.dart';
import '../data/profile.dart';
import '../data/star_book.dart';
import 'components.dart';
import 'catalog_screens.dart';
import 'campaign_reward_views.dart';
import 'house_tree.dart';
import 'game_slots.dart';
import 'game_layout.dart';
import 'dot_hud.dart';
import '../data/fleet_journal.dart';
import '../data/campaign_rewards.dart';
import 'game_theme.dart';
import '../art/raster_assets.dart';
import '../art/game_icons.dart';
import 'game_decor.dart';

class CampaignSelector extends StatelessWidget {
  const CampaignSelector({super.key, required this.profile});
  final Profile profile;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .86,
        child: Column(
          children: [
            const CatalogHeader(title: '동네 지도', icon: Icons.map, status: ''),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: StarRoad(profile.stars),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (var world = 0; world < 10; world++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Surface(
                        padding: EdgeInsets.zero,
                        child: ExpansionTile(
                          key: ValueKey('${profile.campaignLoop}-$world'),
                          initiallyExpanded:
                              profile.selectedStage ~/ 10 == world,
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            8,
                            0,
                            8,
                            8,
                          ),
                          leading: ToonTile('worlds', world, size: 56),
                          trailing: const RasterIcon(
                            Icons.expand_more,
                            size: 32,
                          ),
                          title: Text(
                            '${world + 1}. ${tr(neighborhoodForWorld(world).name)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: GameType.subheading,
                              height: GameType.line,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  message('{0}/10 지킴', [
                                    profile.activeClears
                                        .where((id) => id ~/ 10 == world)
                                        .length,
                                  ]),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: GameType.compact,
                                    height: GameType.line,
                                  ),
                                ),
                                profile.selectedStage ~/ 10 == world
                                    ? const GameTag('선택 중')
                                    : profile.canStage(world * 10)
                                    ? const GameTag(
                                        '진입 가능',
                                        tone: GameTone.good,
                                      )
                                    : const GameTag('잠김', tone: GameTone.muted),
                              ],
                            ),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                tr(neighborhoodForWorld(world).concept),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: GameType.body),
                              ),
                            ),
                            HouseTree(
                              firstStage: world * 10,
                              selected: profile.selectedStage,
                              cleared: profile.activeClears.contains,
                              available: profile.canStage,
                              stars: profile.stars,
                              nightWaits: (id) =>
                                  profile.nightOpen(id) &&
                                  !profile.clearedChallenges.contains(id),
                              onPick: (id) => _detail(context, id),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              // a bottom sheet runs under the phone's own bar
              padding: EdgeInsets.fromLTRB(
                12,
                12,
                12,
                12 + MediaQuery.paddingOf(context).bottom,
              ),
              child: GameActionButton(
                label: '선택 완료',
                icon: Icons.check,
                onPressed: audible(() => Navigator.pop(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _detail(BuildContext context, int id) {
    var night =
        profile.selectedStage == id &&
        profile.nightSortie &&
        profile.nightOpen(id);
    return showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, refresh) =>
            _house(dialog, id, night, (value) => refresh(() => night = value)),
      ),
    );
  }

  Widget _house(
    BuildContext dialog,
    int id,
    bool night,
    ValueChanged<bool> onNight,
  ) => GameDialog(
    title: stages[id].house.place,
    actions: [
      GameActionButton(
        label: '보상 안내',
        image: 'assets/art/menu_v13/supply.webp',
        onPressed: audible(() => showCampaignRewardGuide(dialog, profile, id)),
      ),
      GameActionButton(
        label: '수호묘 출동!',
        primary: true,
        image: 'assets/art/menu_v13/launch.webp',
        onPressed: audible(
          profile.canStage(id)
              ? () {
                  profile.selectStage(id, night: night);
                  Navigator.pop(dialog);
                }
              : null,
        ),
      ),
    ],
    // v12.14: labelled groups instead of a stack of same-white lines —
    // who lives here (name plate on the map), the cat's vow (bubble), the
    // bosses (red), and the run's facts in their own tiles.
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 120,
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    houseMap(id),
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -.5),
                    cacheWidth: 420,
                  ),
                ),
              ),
              Positioned(
                left: 4,
                bottom: 0,
                child: Image.asset(
                  houseOwner(id),
                  width: 72,
                  height: 72,
                  fit: BoxFit.contain,
                ),
              ),
              Positioned(
                left: 76,
                right: 6,
                bottom: 6,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _OwnerPlate(stages[id].house.owner),
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: Row(
                  children: [
                    _TimeButton(
                      night: false,
                      chosen: !night,
                      onTap: () => onNight(false),
                    ),
                    const SizedBox(width: 6),
                    _TimeButton(
                      night: true,
                      chosen: night,
                      onTap: profile.nightOpen(id) ? () => onNight(true) : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        GameQuote(stages[id].house.line, speaker: '수호묘의 다짐'),
        const SizedBox(height: 8),
        GameInset(
          tone: GameTone.danger,
          child: Column(
            children: [
              for (final boss in houseBosses(id, stages[id].bossCount)) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GameTag('노리는 보스', tone: GameTone.danger),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        tr(boss.name),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: GameType.label,
                          height: GameType.line,
                        ),
                      ),
                    ),
                  ],
                ),
                GameHint(message('공략: {0}', [boss.tip])),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        GameFactRow([
          GameFact('시간', message('{0}분', [stages[id].duration ~/ 60])),
          GameFact(
            '보스',
            message('{0}회', [stages[id].bossCount]),
            tone: GameTone.danger,
          ),
          GameFact('위험도', '${id + 1}', tone: GameTone.gold),
        ]),
        const SizedBox(height: 6),
        // what one guard pays, as picture slots (v12.15)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const GameTag('지키면', tone: GameTone.good),
            for (final r in GameReward.of(
              night
                  ? const FleetReward(plans: 3)
                  : CampaignRewardBook.clearReward(id),
            )) ...[
              const SizedBox(width: 8),
              GameRewardSlot(
                r,
                size: 44,
                state: night && profile.clearedChallenges.contains(id)
                    ? SlotState.claimed
                    : SlotState.open,
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// All stars won, and how far it is to the next box key.
class StarRoad extends StatelessWidget {
  const StarRoad(this.book, {super.key});
  final StarBook book;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final total = book.total, on = total % StarBook.step;
    return Semantics(
      label: message('별 {0}개, 열쇠까지 {1}개', [total, StarBook.step - on]),
      excludeSemantics: true,
      child: Row(
        children: [
          const DotIcon('star-1', dot: 4, cells: 7),
          const SizedBox(width: 6),
          Text(
            '$total',
            textAlign: TextAlign.center,
            style: GameType.style(GameType.subheading),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                KitGauge(on / StarBook.step, height: 22),
                Text(
                  '$on / ${StarBook.step}',
                  textAlign: TextAlign.center,
                  style: GameType.style(GameType.body),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const GameIconImage(GameIcons.gearTicket, size: 40),
        ],
      ),
    );
  }
}

/// v14: day (normal) or night (hard) for a house, on its picture.
class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.night,
    required this.chosen,
    required this.onTap,
  });
  final bool night, chosen;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final open = onTap != null;
    return Semantics(
      key: ValueKey(night ? 'time-night' : 'time-day'),
      button: true,
      selected: chosen,
      enabled: open,
      label: tr(night ? '밤, 어려움' : '낮, 보통'),
      excludeSemantics: true,
      onTap: audible(onTap),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: audible(onTap),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: StickerBox(
            color: chosen ? GameColors.butter : GameColors.panel,
            padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (open)
                  DotIcon(night ? 'icon-moon' : 'icon-sun', dot: 3)
                else
                  const SizedBox.square(
                    dimension: 33,
                    child: RasterIcon(Icons.lock, size: 26),
                  ),
                const SizedBox(width: 4),
                Text(
                  tr(night ? '어려움' : '보통'),
                  style: GameType.style(
                    GameType.body,
                    color: open ? GameColors.text : GameColors.textDim,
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

/// The house owner's name plate on the map picture.
class _OwnerPlate extends StatelessWidget {
  const _OwnerPlate(this.owner);
  final String owner;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: GameColors.nightGlass,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: GameTone.gold.color, width: 2),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GameTag('지킬 집사'),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tr(owner),
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: GameTone.gold.color,
                  fontSize: GameType.body,
                  height: GameType.line,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
