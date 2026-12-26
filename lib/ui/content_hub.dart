import '../art/game_icons.dart';
import 'item_info_card.dart';
import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/profile.dart';
import '../art/ui_kit.dart';
import '../data/content_catalog.dart';
import 'components.dart';
import 'reward_popup.dart';
import 'pet_bond_screen.dart';
import 'catalog_screens.dart';
import 'item_slots.dart';
import 'cat_gear_screen.dart';
import 'game_decor.dart';
import 'game_layout.dart';
import 'game_theme.dart';
import 'module_workshop.dart';
import '../art/raster_assets.dart';

class ContentHub extends StatefulWidget {
  const ContentHub({
    super.key,
    required this.profile,
    this.initialPage = 0,
    this.showNavigation = true,
  });
  final Profile profile;
  final int initialPage;
  final bool showNavigation;
  @override
  State<ContentHub> createState() => _ContentHubState();
}

class _ContentHubState extends State<ContentHub> {
  late int page = widget.initialPage;
  Profile get p => widget.profile;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    p.addListener(refresh);
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (p.refreshContentClock(DateTime.now())) {
        p.contentChanged();
      } else {
        refresh();
      }
    });
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    timer?.cancel();
    p.removeListener(refresh);
    super.dispose();
  }

  void act(bool Function() action, {RewardEntry? item}) {
    final before = RewardSnapshot(p);
    final done = action();
    if (done) showTransactionFeedback(context, p, before, item: item);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            done
                ? (p.lastLoot.isEmpty ? '적용했습니다.' : p.lastLoot)
                : '재료·츄르·장착 슬롯을 확인하세요.',
          ),

          textAlign: TextAlign.center,
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    p.lastLoot = '';
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Column(
      children: [
        // v12.21 lobby template: header row, then the three pages
        if (widget.showNavigation) ...[
          // the chicks live in their own nest, the craft in the hangar
          if (page == 2)
            const LobbyPageHeader(title: '병아리 둥지', mascot: Mascot.hangar)
          else ...[
            const LobbyPageHeader(title: '격납고', mascot: Mascot.hangar),
            CatalogTabs(
              labels: const ['장비', '무기', '기체'],
              selected: page == 5 ? 2 : page,
              onSelected: (i) {
                p.refreshContentClock(DateTime.now());
                setState(() => page = i == 2 ? 5 : i);
              },
            ),
          ],
        ],
        Expanded(
          // v12.10.1: equipment and weapons are one screen whose slots swap
          child: page <= 1
              ? CatGearScreen(profile: p, weapons: page == 1)
              : page == 2
              ? petsPage()
              : page == 3
              ? SupplyShop(profile: p)
              : page == 5
              ? ModuleWorkshop(profile: p, embedded: true, slots: false)
              : SeasonMailbox(profile: p),
        ),
      ],
    );
  }

  /// The pet being looked at below the pet slots (default: the deployed one).
  int? petPick;

  /// v12.10.1 (user 2026-10-26): a pet slot shows its details in the free
  /// space under the slots instead of a popup.
  /// v12.17 (user 2026-10-27): nine chick kinds as picture slots; up to six
  /// carry a numbered 출전 badge (their order in the battle tail).
  Widget petsPage() {
    final i = (petPick ?? math.max(0, p.activePet)).clamp(
      0,
      petNames.length - 1,
    );
    // the grid gives way on short phones so the detail page keeps its room
    return LayoutBuilder(
      builder: (context, page) {
        final tileHeight = ((page.maxHeight - 400) / 3).clamp(52.0, 72.0);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GameTag(
                    message('출전 {0}/{1}', [
                      p.deployedChicks.length,
                      maxDeployedChicks,
                    ]),
                    tone: GameTone.good,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              // v13 L8: all nine chicks at once, 3 x 3, no paging
              child: LayoutBuilder(
                builder: (context, box) {
                  const gap = 6.0;
                  final w = (box.maxWidth - gap * 2) / 3;
                  return Wrap(
                    key: const Key('pet-slots'),
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (var k = 0; k < petNames.length; k++)
                        SizedBox(
                          width: w,
                          height: tileHeight,
                          child: _petTile(k, i, tileHeight),
                        ),
                    ],
                  );
                },
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Align(
                  child: UiKitFrame(
                    'panel',
                    key: const Key('pet-detail'),
                    corner: 18,
                    child: GamePages(
                      key: ValueKey('pet-detail-$i'),
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      children: petDetail(i),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// One chick: picture on its grade colour, state below; the one being
  /// looked at has a coral ring.
  Widget _petTile(int k, int picked, double height) {
    final owned = p.chickOwned(k);
    final status = !owned
        ? '미구조'
        : p.deployedChicks.contains(k)
        ? message('출전 {0}', [p.deployedChicks.indexOf(k) + 1])
        : 'Lv.${p.petLevels[k]}';
    return Semantics(
      key: ValueKey('pet-slot-$k'),
      button: true,
      selected: k == picked,
      label: '${tr(petNames[k])} $status',
      excludeSemantics: true,
      onTap: audible(() => setState(() => petPick = k), cue: 'select'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: audible(() => setState(() => petPick = k), cue: 'select'),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: k == picked ? GameColors.coral : Colors.transparent,
              width: 3,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: StickerBox(
              radius: 13,
              color: owned
                  ? UiKit.fillOf('slot_r${p.petRanks[k].clamp(0, 5)}')
                  : GameColors.steel,
              child: Stack(
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: owned ? 1 : .45,
                          child: GameIconImage(
                            'assets/art/pets_v14/pet_$k.webp',
                            // the state line below keeps its own height
                            size:
                                (height -
                                        10 -
                                        MediaQuery.textScalerOf(context)
                                            .scale(GameType.micro * 1.34))
                                    .clamp(16.0, 46.0),
                          ),
                        ),
                        Text(
                          tr(status),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: GameType.style(GameType.micro),
                        ),
                      ],
                    ),
                  ),
                  if (p.deployedChicks.contains(k))
                    const Positioned(
                      right: 4,
                      top: 4,
                      child: RasterIcon(
                        Icons.check_circle,
                        size: 18,
                        color: GameColors.good,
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

  List<Widget> petDetail(int i) {
    final rescued = p.petLevels[i] > 0;
    final active = p.deployedChicks.contains(i);
    final maxLevel = 20 + p.petRanks[i] * 10;
    final food = p.petLevels[i] * 10;
    final shards = 3 * (p.petRanks[i] + 1);
    // v12.15: the chick in its grade frame with state/level/grade pills,
    // one line of flavour, then icon lines for food, cost and shards.
    return [
      ItemHero(
        image: GameIconImage('assets/art/pets_v14/pet_$i.webp', size: 64),
        name: petNames[i],
        rarity: p.petRanks[i],
        chips: [
          (
            active ? '출전 중' : (rescued ? '대기 중' : '미구조'),
            active
                ? GameColors.good
                : (rescued ? GameColors.sky : GameColors.textDim),
          ),
          if (rescued) ('Lv.${p.petLevels[i]}', GameColors.gold),
          (qualityNames[p.petRanks[i]], GameColors.sky),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        tr(petDescriptions[i]),
        textAlign: TextAlign.center,
        maxLines: 2,
        style: TextStyle(
          fontSize: GameType.compact,
          height: GameType.line,
          color: GameTone.muted.color,
        ),
      ),
      const SizedBox(height: 8),
      StatGrid(
        rescued
            ? [
                StatLine(
                  label: '보유 먹이',
                  value: '${p.petFood}',
                  icon: GameIcons.food,
                  color: GameColors.gold,
                ),
                StatLine(
                  label: '육성',
                  value: p.petLevels[i] < maxLevel ? '$food' : '최대',
                  icon: GameIcons.food,
                  color: p.petFood >= food
                      ? GameColors.good
                      : GameColors.danger,
                ),
                StatLine(
                  label: '승급 조각',
                  value: '${p.petShards[i]}/$shards',
                  icon: GameIcons.gene,
                  color: p.petShards[i] >= shards
                      ? GameColors.good
                      : GameColors.text,
                ),
              ]
            : [
                StatLine(
                  label: '구조용 알',
                  value: '${p.petEggs}',
                  icon: GameIcons.petTicket,
                  color: GameColors.gold,
                ),
              ],
      ),
      const SizedBox(height: 12),
      if (rescued) ...[
        // v13: deployment and growth share one row of four
        GameActionStrip(
          children: [
            // v12.17: one 출전 card toggle (up to six cards)
            GameActionTile(
              key: const Key('pet-deploy'),
              label: active ? '출전 해제' : '출전',
              displayLabel: active ? '쉬기' : null,
              icon: Icons.rocket_launch,
              image: 'assets/art/ui_v13/act_launch.webp',
              primary: !active,
              onPressed: active || p.deployedChicks.length < maxDeployedChicks
                  ? () => act(() => p.toggleDeployChick(i))
                  : null,
            ),
            GameActionTile(
              key: const Key('pet-feed'),
              label: '펫 육성',
              displayLabel: '육성',
              icon: Icons.upgrade,
              image: 'assets/art/ui_v13/act_feed.webp',
              onPressed: p.petFood >= food && p.petLevels[i] < maxLevel
                  ? () => act(() => p.feedPet(i))
                  : null,
            ),
            GameActionTile(
              key: const Key('pet-evolve'),
              label: '펫 승급',
              displayLabel: '승급',
              icon: Icons.auto_awesome,
              image: 'assets/art/ui_v13/act_promote.webp',
              onPressed: p.petRanks[i] < 5 && p.petShards[i] >= shards
                  ? () => act(() => p.evolvePet(i))
                  : null,
            ),
            GameActionTile(
              key: const Key('pet-bond'),
              label: '각성·호감도',
              displayLabel: '호감도',
              icon: Icons.favorite,
              image: 'assets/art/ui_v13/act_heart.webp',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PetBondScreen(profile: p, pet: i),
                ),
              ),
            ),
          ],
        ),
      ] else
        GameActionButton(
          label: '펫 구조하기',
          primary: true,
          image: GameIcons.petTicket,
          onPressed: audible(
            p.petEggs > 0
                ? () => claimWithRewardPopup(context, p, p.rescuePet)
                : null,
          ),
        ),
    ];
  }
}
