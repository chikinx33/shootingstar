import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'package:flutter/material.dart';

import 'game_motion.dart';
import 'game_decor.dart';

import '../art/toon_assets.dart';
import '../art/menu_art.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../data/profile.dart';
import '../data/shop_ledger.dart';
import 'ad_offer.dart';
import '../data/ship_modules.dart';
import '../data/collection_book.dart';
import '../data/content_catalog.dart';
import 'components.dart';
import 'game_slots.dart' show AmountBadge;
import '../art/game_icons.dart';
import 'reward_flight.dart';
import '../services/audio_director.dart';
import 'game_theme.dart';
export 'reward_flight.dart';

class RewardEntry {
  const RewardEntry(
    this.name,
    this.amount,
    this.icon, {
    this.part,
    this.atlas,
    this.index,
    this.rarity = 3,
    this.asset,
  });

  /// The current-art picture of a currency or ticket (v12.15).
  final String? asset;

  /// Picture of a part, of the hangar's sheet.
  final String? part;
  final String name;
  final int amount, rarity;
  final IconData icon;
  final String? atlas;
  final int? index;
}

/// The pictures of the balances a [RewardSnapshot] tracks, in its order.
const balancePictures = [
  GameIcons.churu,
  GameIcons.stardust,
  GameIcons.food,
  GameIcons.gearTicket,
  GameIcons.petTicket,
  GameIcons.collectTicket,
  GameIcons.season,
];

/// View-only receipt: actual positive changes after a successful model action.
/// Closing or rebuilding this widget never calls a claim or writes progress.
class RewardSnapshot {
  RewardSnapshot(Profile p)
    : balances = [
        p.credits,
        p.blueprints,
        p.petFood,
        p.gearKeys,
        p.petEggs,
        p.collections.keys,
        p.seasonXp,
      ],
      gearIds = p.inventory.map((g) => g.id).toSet(),
      pets = [...p.petLevels],
      shards = [...p.petShards],
      relicShards = [...p.collections.shards],
      relicLevels = [...p.collections.levels],
      gearLevels = {for (final g in p.inventory) g.id: (g.level, g.rank)},
      research = [p.attackLevel, p.hullLevel, p.magnetLevel],
      parts = {...p.kit.bag};
  final List<int> balances;
  final Set<int> gearIds;

  /// Spare parts by KitPiece.id.
  final Map<String, int> parts;
  final List<int> pets, shards, relicShards;
  final List<int> relicLevels;
  final Map<int, (int, int)> gearLevels;
  final List<int> research;

  List<RewardEntry> spent(Profile p) {
    final after = RewardSnapshot(p);
    const names = [
      '츄르',
      '별가루',
      '펫 먹이',
      '상자 열쇠',
      '펫 구조권',
      '수집품 보급권',
      '시즌 XP',
    ];
    const icons = [
      Icons.hexagon,
      Icons.description,
      Icons.pets,
      Icons.vpn_key,
      Icons.favorite,
      Icons.auto_awesome,
      Icons.school,
    ];
    const pictures = balancePictures;
    return [
      for (var i = 0; i < balances.length; i++)
        if (balances[i] > after.balances[i])
          RewardEntry(
            names[i],
            balances[i] - after.balances[i],
            icons[i],
            asset: pictures[i],
          ),
    ];
  }

  List<RewardEntry> improvements(Profile p) => [
    for (var i = 0; i < relicLevels.length; i++)
      if (p.collections.levels[i] > relicLevels[i])
        RewardEntry(
          relicCatalog[i].name,
          1,
          Icons.auto_awesome,
          atlas: 'icons',
          index: [60, 42, 29, 54, 37, 30, 48, 0, 4, 33, 5, 22][i],
        ),
    for (final g in p.inventory)
      if (gearLevels.containsKey(g.id) &&
          (g.level > gearLevels[g.id]!.$1 || g.rank > gearLevels[g.id]!.$2))
        RewardEntry(
          g.definition.name,
          1,
          Icons.inventory_2,
          atlas: 'equipment',
          index: g.spec,
          rarity: g.rank,
        ),
    for (var i = 0; i < 3; i++)
      if ([p.attackLevel, p.hullLevel, p.magnetLevel][i] > research[i])
        RewardEntry(
          ['화력 연구', '선체 연구', '회수 연구'][i],
          1,
          [Icons.bolt, Icons.shield, Icons.radar][i],
        ),
    for (var i = 0; i < pets.length; i++)
      if (p.petLevels[i] > pets[i] && pets[i] > 0)
        RewardEntry(petNames[i], 1, Icons.pets, atlas: 'ships', index: i + 3),
  ];

  List<RewardEntry> earned(Profile p) {
    final after = RewardSnapshot(p);
    const names = [
      '츄르',
      '별가루',
      '펫 먹이',
      '상자 열쇠',
      '펫 구조권',
      '수집품 보급권',
      '시즌 XP',
    ];
    const icons = [
      Icons.hexagon,
      Icons.description,
      Icons.pets,
      Icons.vpn_key,
      Icons.favorite,
      Icons.auto_awesome,
      Icons.school,
    ];
    const pictures = balancePictures;
    return [
      for (final (piece, n) in p.kit.pieces())
        if (n > (parts[piece.id] ?? 0))
          RewardEntry(
            piece.kind.name,
            n - (parts[piece.id] ?? 0),
            Icons.build,
            part: piece.kind.picture(),
            rarity: piece.grade,
          ),
      for (var i = 0; i < balances.length; i++)
        if (after.balances[i] > balances[i])
          RewardEntry(
            names[i],
            after.balances[i] - balances[i],
            icons[i],
            asset: pictures[i],
          ),
      for (var id = 0; id < relicShards.length; id++)
        if (p.collections.shards[id] > relicShards[id])
          RewardEntry(
            '${relicCatalog[id].name} 조각',
            p.collections.shards[id] - relicShards[id],
            Icons.auto_awesome,
            atlas: 'icons',
            index: [60, 42, 29, 54, 37, 30, 48, 0, 4, 33, 5, 22][id],
          ),
      for (final gear in p.inventory)
        // the first twelve kinds are parts now (Profile.kit)
        if (!gearIds.contains(gear.id) &&
            gear.spec >= legacyModulePartIds.length)
          RewardEntry(
            '${gear.definition.name} · 보류 보관',
            1,
            Icons.inventory_2,
            atlas: 'equipment',
            index: gear.spec,
            rarity: gear.rank,
          ),
      for (var id = 0; id < pets.length; id++) ...[
        if (pets[id] == 0 && p.petLevels[id] > 0)
          RewardEntry(
            petNames[id],
            1,
            Icons.pets,
            atlas: 'ships',
            index: 3 + id,
          ),
        if (p.petShards[id] > shards[id])
          RewardEntry(
            '${petNames[id]} 유전자',
            p.petShards[id] - shards[id],
            Icons.pets,
            atlas: 'ships',
            index: 3 + id,
          ),
      ],
    ];
  }
}

Future<void> claimWithRewardPopup(
  BuildContext context,
  Profile profile,
  bool Function() action, {
  String title = '보상 획득',
  AdOffer? adOffer,
}) async {
  final before = RewardSnapshot(profile);
  final ok = action();
  if (!context.mounted) return;
  if (!ok) {
    AudioDirector.current?.play('error');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            tr('보상 조건과 수령 상태를 확인하세요.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    return;
  }
  final entries = before.earned(profile);
  AudioDirector.current?.play('reward');
  final message = profile.lastLoot;
  final origin = context.findRenderObject();
  var from = origin is RenderBox && origin.hasSize
      ? origin.localToGlobal(origin.size.center(Offset.zero))
      : null;
  final receiptKey = GlobalKey();
  await showDialog<void>(
    context: context,
    builder: (dialog) => RewardPopup(
      key: receiptKey,
      entries: entries,
      title: title,
      message: entries.isEmpty ? message : '보상이 저장되었습니다.',
      // a doubling offer opens only right after its own claim
      extraAction: adOffer != null && profile.canOffer(adOffer)
          ? AdOfferButton(
              profile: profile,
              offer: adOffer,
              reward: '2배',
              onDone: () => Navigator.of(dialog).pop(),
            )
          : null,
    ),
  );
  if (context.mounted) {
    final receipt = receiptKey.currentContext?.findRenderObject();
    if (receipt is RenderBox && receipt.hasSize) {
      from = receipt.localToGlobal(receipt.size.center(Offset.zero));
    }
    await WidgetsBinding.instance.endOfFrame;
    if (context.mounted) RewardFlights.show(context, entries, from: from);
  }
}

/// Feedback reads the successful change; it never invokes the model action.
void showTransactionFeedback(
  BuildContext context,
  Profile p,
  RewardSnapshot before, {
  RewardEntry? item,
}) {
  final gains = before.earned(p);
  final upgrades = before.improvements(p);
  final costs = before.spent(p);
  if (upgrades.isNotEmpty) {
    AudioDirector.current?.play('upgrade');
  } else if (costs.isNotEmpty) {
    AudioDirector.current?.play('purchase');
  } else if (gains.isNotEmpty || item != null) {
    AudioDirector.current?.play('reward');
  }
  if (gains.isNotEmpty || upgrades.isNotEmpty || item != null) {
    RewardFlights.show(context, [
      ...gains,
      ...upgrades,
      if (item != null &&
          ![...gains, ...upgrades].any((e) => e.name == item.name))
        item,
    ]);
  } else if (costs.isNotEmpty) {
    RewardFlights.show(context, costs, spending: true);
  }
}

class RewardPopup extends StatelessWidget {
  const RewardPopup({
    super.key,
    required this.entries,
    this.title = '보상 획득',
    this.message = '보상이 저장되었습니다.',
    this.extraAction,
  });
  final List<RewardEntry> entries;
  final String title, message;
  final Widget? extraAction;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return GameDialog(
      title: title,
      closeLabel: '보상 닫기',
      actions: [
        ?extraAction,
        GameActionButton(
          label: '확인',
          primary: true,
          icon: Icons.check,
          onPressed: audible(() => Navigator.of(context).pop()),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // v12.8: the chest cat opens the haul over turning gold rays;
          // the smallest phones keep the room for the reward and its button
          if (entries.isNotEmpty && MediaQuery.sizeOf(context).height >= 600)
            const SizedBox(
              height: 112,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  GlowRays(size: 230),
                  SparkleBurst(
                    size: 210,
                    count: 10,
                    color: GameColors.goldSoft,
                  ),
                  PopIn(child: MascotImage(Mascot.supply, size: 104)),
                ],
              ),
            ),
          if (entries.isNotEmpty) RewardGrid(entries: entries),
          gap(16),
          GameHint(message),
        ],
      ),
    );
  }
}

class RewardGrid extends StatelessWidget implements GamePageContent {
  const RewardGrid({super.key, required this.entries});
  final List<RewardEntry> entries;
  @override
  List<Widget> pageParts(BuildContext context, double width) {
    final columns =
        MediaQuery.textScalerOf(context).scale(1) > 1.15 || width < 300 ? 2 : 3;
    return [
      for (var start = 0; start < entries.length; start += columns)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          // a short last row is centred, never left-aligned
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (
                var c = 0;
                c < columns && start + c < entries.length;
                c++
              ) ...[
                if (c > 0) const SizedBox(width: 12),
                SizedBox(
                  width: (width - 12 * (columns - 1)) / columns,
                  child: _card(entries[start + c]),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  /// v12.15: a picture slot with its ×N badge, the name one line under it.
  Widget _card(RewardEntry entry) => RewardReveal(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 76,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ToonRarityFrame(
                  rank: entry.rarity.clamp(0, 5),
                  child: Center(child: RewardIcon(entry: entry, size: 54)),
                ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: AmountBadge(entry.amount, size: 18),
              ),
            ],
          ),
        ),
        gap(6),
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tr(entry.name),
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: GameUi.caption),
            ),
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return LayoutBuilder(
      builder: (context, box) => Column(
        mainAxisSize: MainAxisSize.min,
        children: pageParts(context, box.maxWidth),
      ),
    );
  }
}

class RewardIcon extends StatelessWidget {
  const RewardIcon({super.key, required this.entry, this.size = 36});
  final RewardEntry entry;
  final double size;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (entry.asset != null)
            GameIconImage(entry.asset!, size: size)
          else if (entry.part != null)
            HangarPicture(entry.part!)
          else if (entry.atlas == 'hero')
            SizedBox.square(
              dimension: size,
              child: ShipSprite(hull: entry.index ?? 0),
            )
          else if (entry.atlas == 'equipment' && MenuArt.images.isNotEmpty)
            MenuImage(
              entry.index == 1
                  ? 'game/missile'
                  : const [
                      'module-gun',
                      'module-sensor',
                      'module-core',
                      'module-hull',
                      'module-belt',
                      'module-engine',
                    ][gearCatalog[entry.index!.clamp(0, gearCatalog.length - 1)]
                        .slot],
              size: size,
            )
          else if (entry.atlas == 'ships' &&
              (entry.index ?? 0) >= 3 &&
              MenuArt.images.isNotEmpty)
            ToonTile('ships', entry.index!, size: size)
          else if (entry.atlas == 'equipment' && (entry.index ?? 0) >= 12)
            ToonTile(
              'equipment',
              gearCatalog[entry.index!.clamp(0, gearCatalog.length - 1)].slot *
                  2,
              size: size,
            )
          else if (entry.atlas != null)
            ToonTile(entry.atlas!, entry.index!, size: size)
          else
            RasterIcon(entry.icon, size: size),
        ],
      ),
    );
  }
}
