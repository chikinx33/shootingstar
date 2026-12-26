part of 'profile.dart';

/// What the player does with the parts, and where an old save's went.
extension ModuleProfile on Profile {
  ModuleSnapshot get moduleLoadout =>
      ModuleSnapshot(selectedShip.clamp(0, 2), 1, kit.mounts);

  /// Every part on the craft as its layers know it: place → kind.
  Map<String, String> get craftLook => {
    for (final p in kit.fitted.values) p.place.id: p.kind.set,
  };

  /// How far a place may be raised right now.
  int get placeCap => PartKit.cap(clearedStages.length);
  bool canRaise(KitPlace place) =>
      kit.level(place) < placeCap && credits >= PartKit.price(kit.level(place));

  bool raisePlace(KitPlace place) {
    if (!canRaise(place)) return false;
    credits -= PartKit.price(kit.level(place));
    kit.levels[place] = kit.level(place) + 1;
    _grew();
    return true;
  }

  bool fitPart(KitPiece piece) {
    if (!kit.fit(piece)) return false;
    _changed();
    return true;
  }

  KitMerge? mergePart(KitPiece piece) {
    final done = kit.merge(piece);
    if (done != null) {
      _favor(Favor.merge);
      _grew();
    }
    return done;
  }

  List<KitMerge> mergeParts() {
    final done = kit.mergeAll();
    if (done.isNotEmpty) {
      _favor(Favor.merge, done.length);
      _grew(done.length);
    }
    return done;
  }

  bool get canClimb =>
      kit.tower < CatTower.top && credits >= CatTower.price(kit.tower + 1);

  bool climbTower() {
    if (!canClimb) return false;
    credits -= CatTower.price(kit.tower + 1);
    kit.tower++;
    _grew();
    return true;
  }

  void _grew([int times = 1]) {
    merges += times;
    _changed();
  }

  /// A box takes a key, or stardust when there is none.
  bool get canOpenBox => gearKeys > 0 || blueprints >= PartKit.boxStardust;
  List<KitPiece> openPartBox([math.Random? rng]) {
    if (!canOpenBox) return const [];
    if (gearKeys > 0) {
      gearKeys--;
    } else {
      blueprints -= PartKit.boxStardust;
    }
    final out = kit.open(rng ?? math.Random());
    lastLoot = '';
    _favor(Favor.box);
    _changed();
    return out;
  }

  // ----------------------------------------------------------- an old save
  /// Reads the equipment, weapon parts and craft levels of a save from
  /// before the kit: every part keeps its kind and grade, what was worn
  /// stays on, its level goes to the place, and the rest is paid back.
  PartKit _kitFromOld(Map<String, dynamic> data) {
    final kit = PartKit.starter();
    var churu = 0, dust = 0;
    final gear = CatGearState.restore(data['catGear']);
    for (final item in gear.items) {
      final piece = KitPiece(
        KitKind.of('${item.slot.name}:${item.set}')!,
        item.rarity,
      );
      if (gear.isEquipped(item)) {
        kit.fitted[piece.place] = piece;
        kit.levels[piece.place] = item.level.clamp(1, PartKit.maxLevel);
      } else {
        kit.give(piece.kind, piece.grade);
        churu += item.spentChuru;
        dust += item.spentStardust;
      }
    }
    churu += gear.retiredChuru;
    dust += gear.retiredStardust;
    int cost(int level) => 30 * (level - 1) + 15 * level * (level - 1) ~/ 2;
    int plans(int level) {
      var sum = 0;
      for (var l = 1; l < level; l++) {
        sum += 1 + l ~/ 5;
      }
      return sum;
    }

    ModuleFleet? fleet;
    try {
      fleet = ModuleFleet.restore(data['moduleFleet']);
    } catch (_) {
      // nothing to read: the plain parts of a new craft stay on
    }
    if (fleet != null) {
      final on = fleet.loadouts[selectedShip] ?? const <String, String>{};
      final worn = <String>{};
      for (final e in on.entries) {
        final part = fleet.owned[e.value], place = KitPlace.of(e.key);
        final kind = part == null ? null : KitKind.ofPart(part.partId);
        if (kind == null || kind.place != place) continue;
        worn.add(e.value);
        kit.fitted[place!] = KitPiece(kind, KitKind.gradeOf(part!.level));
        kit.levels[place] = part.level.clamp(1, PartKit.maxLevel);
      }
      for (final part in fleet.owned.values) {
        if (worn.contains(part.instanceId)) continue;
        final kind = KitKind.ofPart(part.partId);
        if (kind == null) {
          churu += 20 + part.level * 5;
          dust += 1 + part.level ~/ 3;
          continue;
        }
        kit.give(kind, KitKind.gradeOf(part.level));
        if (part.instanceId.startsWith('legacy-')) continue;
        churu += cost(part.level);
        dust += plans(part.level);
      }
      for (final level in fleet.airframeLevels.values) {
        churu += cost(level);
        dust += plans(level);
      }
      kit.seen = fleet.convertedGear.fold(0, math.max);
    } else if (data['content'] case {'petLevels': final List<dynamic> pets}) {
      // from before the craft had parts: a chick worked as a support device
      for (final (i, id) in const ['capacitor', 'repair', 'shield'].indexed) {
        if (i < pets.length && pets[i] is int && pets[i] > 0) {
          kit.give(KitKind.ofPart(id)!, 0);
        }
      }
    }
    for (final ranks in techStock) {
      for (final n in ranks) {
        dust += n;
      }
    }
    for (final ranks in techStock) {
      ranks.fillRange(0, ranks.length, 0);
    }
    equippedTech.clear();
    if (churu + dust > 0 && !developerMode) {
      credits = (credits + churu).clamp(0, 9999999);
      blueprints = (blueprints + dust).clamp(0, 999999);
      addUpdateNotice(
        '부품이 새로 바뀌었다냥! 셋을 합치면 등급이 오른다. 쓴 재화는 돌려준다냥. 츄르 $churu, 별가루 $dust',
      );
    }
    return kit;
  }
}
