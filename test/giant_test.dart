import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/data/cat_tower.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';

import 'foe_pace_test.dart' show grown, prey, steer;

const print_ = bool.fromEnvironment('PACE');

/// 거대 보스 소동 flown by the steady hand of foe_pace_test.
Future<GameEngine> hunt(
  int houses, {
  int seed = 1,
  int round = 7,
  int ship = 0,
  bool pounces = true,
  bool still = false,
  void Function(GameEngine)? see,
}) async {
  final p = await grown(houses)
    ..unlockedShips.add(ship)
    ..selectShip(ship);
  final g =
      GameEngine(
          stageIndex: 3,
          shipIndex: ship,
          aircraft: p.aircraftAssembly,
          supportLevels: p.aircraftSupportLevels,
          attackLevel: 0,
          hullLevel: 0,
          gearDamage: p.kit.attack + CatTower.attack(p.kit.tower),
          gearHull: p.kit.hull + CatTower.hull(p.kit.tower),
          growth: RunGrowth.of(p.kit),
          hurtGuard: p.kit.guard,
          bonusPickup: p.kit.pickup,
          damageReduction: .07 * (p.kit.perks[KitPerk.fur] ?? 0),
          magnetLevel: p.magnetLevel,
          equipmentIndex: -1,
          armament: p.moduleLoadout.signature,
          sortie: Sortie.giant,
          round: round,
          seed: seed,
        )
        ..viewportHeight = 760
        ..startDisassembled();
  var rested = 0.0;
  for (var clock = 0.0; clock < 400 && !g.finished; clock += 1 / 30) {
    if (g.choices.isNotEmpty) {
      final c = [...g.choices]..sort((a, b) => a.id.compareTo(b.id));
      final fuse = c.where((e) => e.id.startsWith('fuse'));
      g.chooseUpgrade(fuse.isEmpty ? c[g.level % c.length].id : fuse.first.id);
    }
    g.steerTarget = still ? null : steer(g);
    if (pounces && clock > rested) {
      final at = prey(g);
      if (at != null && g.pounceTo(at, touched: at)) rested = clock + 1.6;
    }
    if (g.ultimateReady && g.boss != null) g.activateCommonUltimate();
    g.update(1 / 30);
    see?.call(g);
  }
  return g;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('everybody is given the same part, and never one that misses', () {
    for (var round = 0; round < 60; round++) {
      final a = GiantFight.partOf(round);
      expect(a.kind, isNot(RunKind.paw));
      expect(a.mods.toSet(), hasLength(2));
      expect(RunMod.fits(a.kind), containsAll(a.mods));
      expect(GiantFight.partOf(round).id, a.id);
      expect(a.kind, isNot(GiantFight.partOf(round + 1).kind));
    }
  });

  test('it comes after the cards, runs three programs and leaves', () async {
    final programs = <int>{};
    var doors = 0, open = false;
    var shots = 0, last = 0;
    final g = await hunt(
      8,
      pounces: false,
      see: (g) {
        if (g.boss == null) return;
        expect(g.deck!.parts, isNotEmpty);
        expect(g.bossPhase, 0);
        expect(g.told, greaterThanOrEqualTo(last));
        last = g.told;
        if (g.giantDone) return;
        programs.add(g.giantProgram);
        if (g.giantOpen && !open) {
          doors++;
          expect(g.shots.where((s) => s.hostile), isEmpty);
          expect(g.dangerLines, isEmpty);
        }
        open = g.giantOpen;
        if (g.shots.any((s) => s.hostile)) shots++;
      },
    );
    expect(programs, {0, 1, 2});
    expect(doors, 3);
    expect(shots, greaterThan(300));
    expect(g.victory, isTrue);
    expect(g.keeps, isEmpty);
    expect(g.supplies.length, lessThan(6));
  });

  test('a cat that sits still is washed away', () async {
    final g = await hunt(8, pounces: false, still: true);
    expect(g.finished, isTrue);
    expect(g.victory, isFalse);
    expect(g.giantClock, inInclusiveRange(10, 90));
    expect(g.told, greaterThan(0));
  });

  test('what a weekend is worth', () async {
    for (final (houses, ship) in const [(8, 0), (8, 1), (24, 2), (60, 0)]) {
      for (var round = 1; round <= (print_ ? 4 : 1); round++) {
        final g = await hunt(houses, ship: ship, round: round);
        if (print_) {
          // ignore: avoid_print
          print(
            'houses $houses cat $ship ${GiantFight.partOf(round).id}: '
            '${g.told} in ${g.combatTime.round()}s clock ${g.giantClock.round()} '
            'hands ${g.deck!.hands} fused ${g.deck!.fused} hp ${g.hp.round()}/${g.maxHp.round()} '
            'hurt ${g.damageTakenBySource.map((k, v) => MapEntry(k, v.round()))} '
            '${g.damageByWeapon.map((k, v) => MapEntry(k, v.round()))}',
          );
        }
        expect(g.finished, isTrue);
        expect(g.told, greaterThan(100));
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
