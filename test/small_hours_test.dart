import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/data/cat_tower.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/game/engine.dart';

import 'foe_pace_test.dart' show grown, prey, steer;

import 'package:shootingstar/data/profile.dart';

const print_ = bool.fromEnvironment('PACE');

/// 새벽 세 시 flown by the steady hand of foe_pace_test until it falls.
Future<(GameEngine, List<String>, double)> night(
  int houses, {
  int seed = 1,
  int round = 7,
  int ship = 0,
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
          challenge: true,
          sortie: Sortie.hours,
          round: round,
          seed: seed,
        )
        ..viewportHeight = 760
        ..startDisassembled();
  final waves = <String>[];
  var clock = 0.0, rested = 0.0;
  for (; clock < 1500 && !g.finished; clock += 1 / 30) {
    if (g.choices.isNotEmpty) {
      final c = [
        for (final e in g.choices)
          if ((g.priceOf(e.id) ?? 0) <= g.deck!.kibble) e,
      ]..sort((a, b) => a.id.compareTo(b.id));
      final fuse = c.where((e) => e.id.startsWith('fuse'));
      if (c.isEmpty) {
        g.leaveStall();
      } else {
        g.chooseUpgrade(
          fuse.isEmpty ? c[g.level % c.length].id : fuse.first.id,
        );
      }
    }
    g.steerTarget = g.fork?.stage == ForkStage.wait
        ? g.forkSpot((g.forksMet + seed) % 2)
        : steer(g);
    if (clock > rested) {
      final at = prey(g);
      if (at != null && g.pounceTo(at, touched: at)) rested = clock + 1.6;
    }
    if (g.ultimateReady && g.enemies.where((e) => e.hp > 0).length > 2) {
      g.activateCommonUltimate();
    }
    final before = g.reached;
    g.update(1 / 30);
    if (g.reached > before) waves.add(g.playedWaves.last);
  }
  return (g, waves, clock);
}

late Profile owner;

GameEngine flight(int round, int seed, {Sortie sortie = Sortie.hours}) =>
    GameEngine(
        aircraft: owner.aircraftAssembly,
        supportLevels: owner.aircraftSupportLevels,
        armament: owner.moduleLoadout.signature,
        growth: RunGrowth.of(owner.kit),
        stageIndex: 3,
        shipIndex: 0,
        attackLevel: 0,
        hullLevel: 0,
        magnetLevel: 0,
        equipmentIndex: -1,
        challenge: true,
        sortie: sortie,
        round: round,
        seed: seed,
      )
      ..viewportHeight = 760
      ..startDisassembled();

/// Flies on without ever falling until wave [last]; what [see] is told each
/// frame. The cards taken differ with [taste].
void sail(GameEngine g, int last, {int taste = 0, void Function()? see}) {
  for (var t = 0.0; t < 900 && g.reached < last; t += 1 / 30) {
    g.hp = g.maxHp;
    if (g.choices.isNotEmpty) {
      final c = [
        for (final e in g.choices)
          if ((g.priceOf(e.id) ?? 0) <= g.deck!.kibble) e,
      ];
      c.isEmpty ? g.leaveStall() : g.chooseUpgrade(c[taste % c.length].id);
    }
    g.steerTarget = g.fork?.stage == ForkStage.wait
        ? g.forkSpot(taste % 2)
        : null;
    g.update(1 / 30);
    see?.call();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => owner = await grown(5));

  test('a week is the same for everybody, whatever cards fall', () {
    final a = flight(7, 1), b = flight(7, 99), c = flight(8, 1);
    sail(a, 12);
    sail(b, 12, taste: 1);
    sail(c, 12);
    expect(a.reached, 12);
    expect(b.playedWaves, a.playedWaves);
    for (final (seed, taste) in const [(5, 2), (23, 0), (41, 1)]) {
      final d = flight(7, seed);
      sail(d, 12, taste: taste);
      expect(d.playedWaves, a.playedWaves);
    }
    expect(c.playedWaves, isNot(a.playedWaves));
  });

  test('nothing to guard, no boss, and the cat runs wild now and then', () {
    final g = flight(7, 3);
    var dashes = 0, most = 0.0;
    g.onEvent = (e) => dashes += e == 'zoomies' ? 1 : 0;
    sail(g, 14, see: () => most = math.max(most, g.zoomies));
    expect(g.keeps, isEmpty);
    expect(g.bossArrivals, 0);
    expect(dashes, 3); // waves 3, 8 and 13
    expect(most, SmallHours.dash);
    final house = flight(7, 3, sortie: Sortie.house);
    sail(house, 1);
    expect(house.keeps, isNotEmpty);
    expect(house.smallHours, isFalse);
  });

  test('whoever got past comes round again', () {
    // the first waves are soft enough that one week may see nobody get past
    for (final week in const [7, 8, 9]) {
      final g = flight(week, 3);
      var back = 0;
      sail(
        g,
        16,
        see: () {
          if (g.enemies.any((e) => e.waveId == -1 && e.job != null)) back++;
        },
      );
      expect(back, greaterThan(0), reason: 'week $week');
    }
  });

  test('how long the night lasts', () async {
    for (final (houses, ship) in const [(5, 0), (5, 1), (24, 2), (60, 0)]) {
      for (var seed = 1; seed <= (print_ ? 2 : 1); seed++) {
        final (g, _, clock) = await night(houses, ship: ship, seed: seed);
        if (print_) {
          // ignore: avoid_print
          print(
            'houses $houses cat $ship: wave ${g.reached} in '
            '${clock.round()}s kills ${g.kills} hands ${g.deck!.hands} '
            'fused ${g.deck!.fused} parts ${g.deck!.parts.length} forks ${g.forksMet} '
            'by ${g.damageTakenBySource.map((k, v) => MapEntry(k, v.round()))} hull ${g.maxHp.round()} caught ${g.pouncesMade}',
          );
        }
        expect(g.finished, isTrue);
        expect(g.reached, inInclusiveRange(6, 60));
        expect(math.max(0, g.bossArrivals), 0);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
