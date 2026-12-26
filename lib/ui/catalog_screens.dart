import '../l10n/app_language.dart';
import 'part_box.dart';

import 'audio_feedback.dart';

import 'package:flutter/material.dart';

import '../art/ui_kit.dart';
import '../services/audio_director.dart';
import 'game_motion.dart';
import 'game_decor.dart';

import '../data/profile.dart';
import 'shop_screen.dart';
import '../data/fleet_journal.dart';
import '../art/game_icons.dart';
import 'game_slots.dart';
import 'components.dart';
import 'reward_popup.dart';
import 'game_layout.dart';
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

class SupplyShop extends StatefulWidget {
  const SupplyShop({super.key, required this.profile});
  final Profile profile;
  @override
  State<SupplyShop> createState() => _SupplyShopState();
}

class _SupplyShopState extends State<SupplyShop> {
  int tab = 0;
  Profile get p => widget.profile;
  static const offers = [
    ('plans', '별가루', 3, 100, GameIcons.stardust),
    ('gear', '상자 열쇠', 1, 180, GameIcons.gearTicket),
    ('egg', '펫 구조권', 1, 200, GameIcons.petTicket),
  ];
  @override
  void initState() {
    super.initState();
    if (p.developerMode) {
      tab = (p.developerSettings['supplyTab'] as int? ?? 0).clamp(0, 2);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) => Column(
        children: [
          // v12.21 lobby template (the lobby bar already shows the churu)
          const LobbyPageHeader(title: '고양이 상점', mascot: Mascot.supply),
          CatalogTabs(
            labels: const ['상자', '교환', '상점'],
            selected: tab,
            onSelected: audibleChange((v) {
              setState(() => tab = v);
              if (p.developerMode) {
                p.developerSettings['supplyTab'] = v;
                p.save();
              }
            }),
          ),
          Expanded(
            child: tab == 2
                ? ShopProductList(profile: p)
                : tab == 0
                ? PartBoxShelf(profile: p)
                : GameItemList(
                    key: ValueKey('supply-items-$tab'),
                    padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                    // v12.15: exchange goods as product cards - the picture
                    // with its ×N badge, today's limit, and the price button
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final w = (box.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final offer in offers)
                              SizedBox(width: w, child: _exchange(offer)),
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _exchange((String, String, int, int, String) offer) {
    final left = 3 - (p.shopCounts[offer.$1] ?? 0);
    final can = p.credits >= offer.$4 && left > 0;
    return UiKitFrame(
      'slot',
      corner: 18,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      child: Column(
        children: [
          GameRewardSlot(
            GameReward(offer.$5, offer.$3, offer.$2, rarity: 2),
            size: 72,
            state: left > 0 ? SlotState.open : SlotState.locked,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tr(offer.$2),
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: GameType.body),
            ),
          ),
          const SizedBox(height: 2),
          GameTag(
            message('오늘 {0}/3', [left]),
            tone: left > 0 ? GameTone.sky : GameTone.muted,
          ),
          const SizedBox(height: 6),
          GameActionButton(
            label: '${offer.$2} 교환',
            displayLabel: p.developerMode ? '무료' : '${offer.$4}',
            image: GameIcons.churu,
            onPressed: audible(
              can
                  ? () => claimWithRewardPopup(
                      context,
                      p,
                      () => p.buyMaterial(offer.$1),
                      title: '교환 완료',
                    )
                  : null,
            ),
          ),
        ],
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

/// v12.15 (user 2026-10-26): a reward is a row of picture slots with ×N
/// badges, never a sentence or name chips. Shared by the supply, season,
/// activity and quest screens; inside a claimed [RewardGroup] every slot
/// carries the 받음 check.
class RewardChips extends StatelessWidget {
  const RewardChips({
    super.key,
    this.credits = 0,
    this.plans = 0,
    this.food = 0,
    this.gearKeys = 0,
    this.eggs = 0,
    this.collectionKeys = 0,
    this.extra = const [],
    this.size = 52,
  });
  RewardChips.of(FleetReward r, {Key? key, double size = 52})
    : this(
        key: key,
        credits: r.credits,
        plans: r.plans,
        food: r.food,
        gearKeys: r.gearKeys,
        eggs: r.eggs,
        collectionKeys: r.collectionKeys,
        size: size,
      );
  final int credits, plans, food, gearKeys, eggs, collectionKeys;
  final double size;

  /// Rewards without an amount picture (e.g. a guaranteed gear piece).
  final List<Widget> extra;

  List<GameReward> get rewards => GameReward.of(
    FleetReward(
      credits: credits,
      plans: plans,
      food: food,
      gearKeys: gearKeys,
      eggs: eggs,
      collectionKeys: collectionKeys,
    ),
  );

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final state = RewardSlotScope.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final r in rewards) GameRewardSlot(r, size: size, state: state),
        ...extra,
      ],
    );
  }
}

/// The slot state (받음 check, 잠김 lock) the [RewardChips] below draw.
class RewardSlotScope extends InheritedWidget {
  const RewardSlotScope({super.key, required this.state, required super.child});
  final SlotState state;
  static SlotState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RewardSlotScope>()?.state ??
      SlotState.open;
  @override
  bool updateShouldNotify(RewardSlotScope old) => old.state != state;
}

/// A small coloured tag over the reward slots; claimed slots carry checks.
class RewardGroup extends StatelessWidget {
  const RewardGroup({
    super.key,
    required this.label,
    required this.chips,
    this.tone = GameTone.good,
    this.claimed = false,
  });
  final String label;
  final Widget chips;
  final GameTone tone;
  final bool claimed;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: GameTag(label, tone: claimed ? GameTone.muted : tone)),
        const SizedBox(height: 6),
        RewardSlotScope(
          state: claimed ? SlotState.claimed : SlotState.open,
          child: chips,
        ),
      ],
    );
  }
}
