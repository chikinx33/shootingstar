part of 'engine.dart';

/// What the hangar and the cat tower give a flight (docs/REBUILD_DESIGN.md,
/// 11.1 and 11.2). An engine built without it flies plain parts.
class RunGrowth {
  const RunGrowth({
    this.grades = const {},
    this.might = const {},
    this.perks = const {},
    this.redraws = 0,
    this.hearts = 0,
    this.habits = 0,
    this.kibble = 0,
    this.paws = 0,
    this.thanks = false,
    this.ready = false,
    this.prints = 0,
  });

  factory RunGrowth.of(PartKit kit, {int prints = 0}) {
    int big(TowerPrize p) => CatTower.count(kit.tower, p);
    final guns = {
      for (final p in kit.fitted.values)
        if (p.place.weapon) RunKind.values.byName(p.kind.set): p,
    };
    return RunGrowth(
      grades: {for (final e in guns.entries) e.key: e.value.grade},
      might: {for (final e in guns.entries) e.key: kit.value(e.value)},
      perks: kit.perks,
      redraws: big(TowerPrize.redraw),
      hearts: big(TowerPrize.heart),
      habits: big(TowerPrize.habit),
      kibble: big(TowerPrize.kibble) * 30,
      paws: big(TowerPrize.paw),
      thanks: big(TowerPrize.thanks) > 0,
      ready: big(TowerPrize.ready) > 0,
      prints: prints,
    );
  }

  /// Grade of the weapons on the craft, and how strong they are for it.
  final Map<RunKind, int> grades;
  final Map<RunKind, double> might;

  /// Perk → 1, or 2 for the best equipment.
  final Map<KitPerk, int> perks;
  final int redraws, hearts, habits, kibble, paws;
  final bool thanks, ready;

  /// Paw prints of the cat that flies.
  final int prints;
  int print(PawPrint p) => prints > p.index ? 1 : 0;

  int perk(KitPerk p) => perks[p] ?? 0;

  /// The changes a weapon has of its own.
  List<RunMod> gifts(RunKind k) {
    final grade = grades[k] ?? 0;
    final own = KitKind.of(k.name)!.gifts;
    return [
      if (grade >= 2) RunMod.values.byName(own[0]),
      if (grade >= 4) RunMod.values.byName(own[1]),
    ];
  }
}

extension GrowthAtWork on GameEngine {
  /// The place on the craft a part hangs in, if it does.
  String? bayOf(RunKind k) {
    final id = KitKind.of(k.name)?.partId;
    for (final e in (moduleLoadout?.parts ?? const {}).entries) {
      if (e.value.partId == id) return e.key;
    }
    return null;
  }

  /// A new part with what its grade gives it.
  RunPart newPart(RunKind k) => RunPart(
    k,
    gifts: growth.gifts(k),
    myth: (growth.grades[k] ?? 0) >= PartKit.top,
  );

  /// The card a part comes on: from the fourth grade it brings one change
  /// along, and the first part of a flight another from the cat tower.
  RunCard joinCard(RunKind k) {
    final more =
        ((growth.grades[k] ?? 0) >= 3 ? 1 : 0) +
        (growth.ready && deck!.parts.isEmpty ? 1 : 0);
    if (more == 0) return JoinCard(k);
    final gifts = growth.gifts(k);
    final fits = [
      for (final m in RunMod.fits(k))
        if (!gifts.contains(m)) m,
    ]..shuffle(random);
    return RareCard(k, fits.take(math.min(more, RunPart.slots)).toList());
  }

  /// At the start of a real sortie.
  void _packGrowth() {
    final d = deck!;
    d.kibble += growth.kibble;
    d.free = growth.redraws;
    if (firstFlight) return;
    final habits = [
      for (final h in CatHabit.values)
        if (h != CatHabit.belly) h,
    ]..shuffle(random);
    d.habits.addAll(habits.take(growth.habits));
    d.brought = d.habits.length;
  }

  /// What the equipment does to the cat's blows right now.
  double get perkPower {
    var v = 1.0;
    if (hp < maxHp * .4) v *= 1 + .15 * growth.perk(KitPerk.brave);
    if (_dashTime > 0) v *= 1 + .18 * growth.perk(KitPerk.dash);
    return v;
  }

  /// Down, and up again: once in a flight, with the best back thrusters.
  bool _standUp() {
    final n = growth.perk(KitPerk.again);
    if (n == 0 || _stoodUp) return false;
    _stoodUp = true;
    hp = maxHp * .25 * n;
    _hurt = 2.5;
    pickupNotice = '벌떡 일어났다냥!';
    noticeTime = 1.8;
    visuals.emit(CombatCueKind.heal, position, radius: 90);
    onEvent?.call('equip');
    return true;
  }
}
