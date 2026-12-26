import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/toon_assets.dart';
import '../art/menu_art.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../data/profile.dart';
import '../data/ship_modules.dart';
import '../data/collection_book.dart';
import '../data/content_catalog.dart';
import 'components.dart';
import '../art/dot_screen.dart';
import 'kraft.dart';
import 'part_tile.dart';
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
  GameIcons.gearTicket,
  GameIcons.collectTicket,
];

/// View-only receipt: actual positive changes after a successful model action.
/// Closing or rebuilding this widget never calls a claim or writes progress.
class RewardSnapshot {
  RewardSnapshot(Profile p)
    : balances = [p.credits, p.blueprints, p.gearKeys, p.collections.keys],
      gearIds = p.inventory.map((g) => g.id).toSet(),
      chicks = [...p.nest.rescued],
      relicShards = [...p.collections.shards],
      relicLevels = [...p.collections.levels],
      gearLevels = {for (final g in p.inventory) g.id: (g.level, g.rank)},
      research = [p.attackLevel, p.hullLevel, p.magnetLevel],
      parts = {...p.kit.bag};
  final List<int> balances;
  final Set<int> gearIds;

  /// Spare parts by KitPiece.id.
  final Map<String, int> parts;
  final List<int> chicks, relicShards;
  final List<int> relicLevels;
  final Map<int, (int, int)> gearLevels;
  final List<int> research;

  List<RewardEntry> spent(Profile p) {
    final after = RewardSnapshot(p);
    const names = ['츄르', '별가루', '상자 열쇠', '수집품 보급권'];
    const icons = [
      Icons.hexagon,
      Icons.description,
      Icons.vpn_key,
      Icons.auto_awesome,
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
  ];

  List<RewardEntry> earned(Profile p) {
    final after = RewardSnapshot(p);
    const names = ['츄르', '별가루', '상자 열쇠', '수집품 보급권'];
    const icons = [
      Icons.hexagon,
      Icons.description,
      Icons.vpn_key,
      Icons.auto_awesome,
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
      for (var id = 0; id < chicks.length; id++)
        if (p.nest.rescued[id] > chicks[id])
          RewardEntry(
            petNames[id],
            p.nest.rescued[id] - chicks[id],
            Icons.pets,
            asset: 'assets/art/pets_v14/pet_$id.webp',
          ),
    ];
  }
}

Future<void> claimWithRewardPopup(
  BuildContext context,
  Profile profile,
  bool Function() action, {
  String title = '선물이다냥!',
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
      message: entries.isEmpty ? message : '',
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

/// What was just taken, on a sheet of cardboard the cat looks over: nothing
/// but the pictures and one button to put it away.
class RewardPopup extends StatelessWidget {
  const RewardPopup({
    super.key,
    required this.entries,
    this.title = '선물이다냥!',
    this.message = '',
  });
  final List<RewardEntry> entries;
  final String title, message;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final screen = MediaQuery.sizeOf(context);
    return KraftHeld(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // the smallest phones keep the room for the things themselves
          if (screen.height >= 600)
            const SizedBox(
              height: 38 * Dots.cell,
              child: OverflowBox(
                maxHeight: 46 * Dots.cell,
                alignment: Alignment.topCenter,
                child: HangarPicture('cat-sit-1', cells: Size(44, 46)),
              ),
            ),
          Flexible(
            child: KraftBox(
              tape: true,
              stamp: true,
              padding: const EdgeInsets.fromLTRB(12, 22, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr(title),
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: GameType.style(GameType.title, color: Kraft.ink),
                  ),
                  if (message.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      tr(message),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GameType.style(GameType.body, color: Kraft.soft),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (entries.isNotEmpty)
                    Flexible(child: RewardGrid(entries: entries)),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 62,
                    width: 200,
                    child: CheeseButton(
                      key: const Key('reward-done'),
                      label: '챙기기',
                      onPressed: audible(() => Navigator.of(context).pop()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The things on their tiles, up to three in a row and smaller when there
/// are many of them.
class RewardGrid extends StatelessWidget {
  const RewardGrid({super.key, required this.entries});
  final List<RewardEntry> entries;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final many = entries.length > 3;
    final columns = entries.length > 9 ? 5 : math.min(3, entries.length);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = math.min(104.0, box.maxWidth / columns);
        return Wrap(
          alignment: WrapAlignment.center,
          runSpacing: many ? 4 : 8,
          children: [
            for (final (i, entry) in entries.indexed)
              SizedBox(
                width: wide,
                child: RewardReveal(
                  key: ValueKey('reward-$i'),
                  after: i * 60,
                  child: _tile(entry, named: columns <= 3),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(RewardEntry entry, {required bool named}) => Semantics(
    label: '${tr(entry.name)} ${entry.amount}',
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 24 * Dots.cell,
          height: 24 * Dots.cell,
          child: CustomPaint(
            painter: PartTilePainter(
              face: Kraft.rarity[entry.rarity.clamp(0, 5)],
            ),
            child: Stack(
              children: [
                Center(
                  child: RewardIcon(entry: entry, size: 20 * Dots.cell),
                ),
                Positioned(
                  right: 4,
                  bottom: 2,
                  child: Text(
                    '×${entry.amount}',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: GameType.style(GameType.body, color: Kraft.white)
                        .copyWith(
                          shadows: GameType.rim(GameType.body, Kraft.dark),
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (named)
          SizedBox(
            height: 22,
            child: Text(
              tr(entry.name),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              textAlign: TextAlign.center,
              style: GameType.style(GameType.body, color: Kraft.ink),
            ),
          ),
      ],
    ),
  );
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
