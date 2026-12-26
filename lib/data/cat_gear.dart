import 'dart:math' as math;

/// v11 airframe equipment: the cat's "RPG armour". Four body slots whose
/// sprites replace the matching layers of the ship (see ShipSpriteArt), each
/// with a set, a rarity and a level. Weapons stay in the module bays.
/// v12.11: the shield device moved to the weapons as the support slot.
enum CatGearSlot { nose, armor, wings, engines }

const catGearSlotNames = {
  CatGearSlot.nose: '기수',
  CatGearSlot.armor: '동체 장갑',
  CatGearSlot.wings: '날개',
  CatGearSlot.engines: '추진기',
};

/// File name of each slot's sprite inside a set folder.
const catGearFiles = {
  CatGearSlot.nose: 'nose.webp',
  CatGearSlot.armor: 'armor.webp',
  CatGearSlot.wings: 'wing_left.webp',
  CatGearSlot.engines: 'engine_left.webp',
};

/// A look of the equipment.
class CatGearSet {
  const CatGearSet(this.id, this.name);
  final String id;
  final String name;
  String asset(CatGearSlot slot) =>
      'assets/art/ship_parts/$id/${catGearFiles[slot]}';
}

const catGearSets = [
  CatGearSet('sunshine', '선샤인'),
  CatGearSet('night', '나이트 가드'),
  CatGearSet('bloom', '벚꽃 블룸'),
];

CatGearSet catGearSet(String id) =>
    catGearSets.firstWhere((s) => s.id == id, orElse: () => catGearSets.first);

class CatGearItem {
  CatGearItem({
    required this.id,
    required this.set,
    required this.slot,
    required this.rarity,
    this.level = 1,
    this.locked = false,
  });

  final int id;
  final String set;
  final CatGearSlot slot;
  final int rarity;
  int level;
  bool locked;

  int get maxLevel => 10 + rarity * 10;
  bool get maxed => level >= maxLevel;
  String get name => '${catGearSet(set).name} ${catGearSlotNames[slot]}';

  /// What its levels cost, and what a retired piece of it gives back.
  int get spentChuru {
    var spent = 0;
    for (var l = 1; l < level; l++) {
      spent += 40 + 18 * l * (rarity + 1);
    }
    return spent;
  }

  int get spentStardust {
    var spent = 0;
    for (var l = 1; l < level; l++) {
      if (l % 5 == 4) spent += 2 + rarity * 2;
    }
    return spent;
  }

  int get refundChuru => 20 + rarity * 30 + spentChuru;
  int get refundStardust => const [1, 2, 4, 8, 16][rarity] + spentStardust;

  static CatGearItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final slot = CatGearSlot.values
        .where((s) => s.name == raw['slot'])
        .firstOrNull;
    final id = raw['id'], set = raw['set'], rarity = raw['rarity'];
    if (slot == null || id is! int || set is! String || rarity is! int) {
      return null;
    }
    if (!catGearSets.any((s) => s.id == set)) return null;
    final r = rarity.clamp(0, 4);
    final item = CatGearItem(id: id, set: set, slot: slot, rarity: r);
    final level = raw['level'];
    item.level = level is int ? level.clamp(1, item.maxLevel) : 1;
    item.locked = raw['locked'] == true;
    return item;
  }
}

/// The equipment of a save from before the kit; only read, to turn it into
/// [PartKit] parts.
class CatGearState {
  CatGearState(this.items, this.equipped, this.nextId);

  final List<CatGearItem> items;
  final Map<CatGearSlot, int> equipped;
  int nextId;

  /// A new pilot starts in the full common Sunshine set.
  factory CatGearState.starter() {
    final state = CatGearState([], {}, 1);
    for (final slot in CatGearSlot.values) {
      final item = state.add('sunshine', slot, 0);
      state.equipped[slot] = item.id;
    }
    return state;
  }

  CatGearItem add(String set, CatGearSlot slot, int rarity) {
    final item = CatGearItem(
      id: nextId++,
      set: set,
      slot: slot,
      rarity: rarity.clamp(0, 4),
    );
    items.add(item);
    return item;
  }

  CatGearItem? item(int id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  CatGearItem? equippedIn(CatGearSlot slot) {
    final id = equipped[slot];
    return id == null ? null : item(id);
  }

  bool isEquipped(CatGearItem i) => equipped[i.slot] == i.id;

  /// Shield devices found in an old save (v12.11 moved them to the weapon
  /// support slot): how many and their full refund, paid once by Profile.
  int retiredShields = 0, retiredChuru = 0, retiredStardust = 0;

  static CatGearState restore(Object? raw) {
    if (raw is! Map) return CatGearState.starter();
    final list = raw['items'] as List? ?? const [];
    final items = <CatGearItem>[
      for (final i in list)
        if (CatGearItem.fromJson(i) case final item?) item,
    ];
    var shields = 0, churu = 0, dust = 0;
    for (final i in list) {
      if (i is! Map || i['slot'] != 'shield') continue;
      // priced as the same rarity/level piece of any slot
      final piece = CatGearItem.fromJson({...i, 'slot': 'nose'});
      if (piece == null) continue;
      shields++;
      churu += piece.refundChuru;
      dust += piece.refundStardust;
    }
    final ids = items.map((i) => i.id).toSet();
    final equipped = <CatGearSlot, int>{};
    final map = raw['equipped'];
    if (map is Map) {
      for (final slot in CatGearSlot.values) {
        final id = map[slot.name];
        if (id is int && ids.contains(id)) {
          final item = items.firstWhere((i) => i.id == id);
          if (item.slot == slot) equipped[slot] = id;
        }
      }
    }
    final maxId = items.fold<int>(0, (m, i) => math.max(m, i.id));
    final next = raw['nextId'];
    final state = CatGearState(
      items,
      equipped,
      math.max(next is int ? next : 1, maxId + 1),
    );
    final out = items.isEmpty ? CatGearState.starter() : state;
    return out
      ..retiredShields = shields
      ..retiredChuru = churu
      ..retiredStardust = dust;
  }
}
