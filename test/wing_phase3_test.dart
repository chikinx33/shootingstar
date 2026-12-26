import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/data/combat_loadout.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/ui/battle_statistics.dart';

GameEngine arena({
  String pilot = 'common',
  String weapon = 'pulse',
  int pet = -1,
}) =>
    GameEngine(
        stageIndex: 0,
        shipIndex: 0,
        attackLevel: 0,
        hullLevel: 0,
        magnetLevel: 0,
        equipmentIndex: 0,
        pilot: pilot,
        armament: weapon,
        petKind: pet,
        petLevel: pet >= 0 ? 1 : 0,
        seed: 17,
      )
      ..upgrades.clear()
      ..hp = 100000
      ..maxHp = 100000
      ..xpNeeded = 1e9;

void advance(GameEngine g, double seconds, {bool quiet = false}) {
  for (int i = 0; i < (seconds / .02).ceil(); i++) {
    g.update(.02);
    if (quiet) {
      g.enemies.clear();
      g.shots.clear();
      g.supplies.clear();
      g.crystals.clear();
    }
  }
}

// Left to itself the grand merge fills in three minutes of flight.
void charge(GameEngine g) =>
    advance(g, CommonUltimate.idleSeconds + .1, quiet: true);

/// Runs until the active ultimate ends, checking it never recharges meanwhile.
void finishUltimate(GameEngine g) {
  for (var i = 0; i < 2000 && g.titanActive; i++) {
    expect(
      g.ultimateCharge,
      0,
      reason: 'no charge while the ultimate is active',
    );
    g.update(.02);
    g.enemies.clear();
    g.shots.clear();
  }
  expect(g.ultimateRemaining, 0);
}

void arm(GameEngine g) {
  g.upgrades['guardian'] = 3;
  g.passives['armor'] = 1;
  g.shots.add(Shot(g.position + const Offset(0, -35), Offset.zero, 9, 4));
  g.update(.001);
  g.enemies.clear();
}

void main() {
  test('common charges one capped resource in combat; other pilot abilities remain separate', () {
    final g = arena();
    expect(g.activateCommonUltimate(), false);
    advance(g, 20.1, quiet: true);
    expect(g.ultimateCharge, closeTo(20.1 * 100 / 180, .05));
    expect(g.ultimateReady, false);
    expect(g.activateCommonUltimate(), false);
    advance(g, 161, quiet: true);
    expect(g.ultimateCharge, 100);
    expect(g.ultimateReady, true);
    advance(g, 2, quiet: true);
    expect(g.ultimateCharge, 100);
    expect(g.activateCommonUltimate(), true);
    expect(g.ultimateCharge, 0);
    expect(g.ultimateRemaining, greaterThan(0));
    expect(g.activateCommonUltimate(), false);
    finishUltimate(g);
    advance(g, .2, quiet: true);
    expect(g.ultimateCharge, closeTo(.2 * 100 / 180, .03));
    final other = arena(pilot: 'yang');
    charge(other);
    expect(other.hasCommonUltimate, false);
    expect(other.ultimateCharge, 0);
    expect(other.activateCommonUltimate(), false);
    expect(other.activatePilotAbility(), true);
    expect(g.activatePilotAbility(), false);
  });
  test('pause, choice and finish freeze charge and prevent spending', () {
    final g = arena();
    g.setPaused(true);
    charge(g);
    expect(g.ultimateCharge, 0);
    g.setPaused(false);
    g.choices = [GameEngine.catalog.first];
    charge(g);
    expect(g.ultimateCharge, 0);
    g.choices.clear();
    advance(g, 90, quiet: true);
    expect(g.ultimateCharge, closeTo(50, .1));
    charge(g);
    expect(g.ultimateCharge, 100);
    g.setPaused(true);
    expect(g.ultimateReady, false);
    expect(g.activateCommonUltimate(), false);
    g.setPaused(false);
    g.choices = [GameEngine.catalog.first];
    expect(g.ultimateReady, false);
    expect(g.activateCommonUltimate(), false);
    g.choices.clear();
    g.finished = true;
    expect(g.ultimateReady, false);
    expect(g.activateCommonUltimate(), false);
    expect(g.ultimateCharge, 100);
  });
  test('the robot pauses with the combat and hunts all around', () {
    final g = arena();
    charge(g);
    expect(g.ultimateKind, 0);
    expect(g.activateCommonUltimate(), true);
    while (g.titanScene != null) {
      g.update(.02);
    }
    final foes = [
      for (final at in const [
        Offset(0, -160),
        Offset(180, -60),
        Offset(-160, 120),
      ])
        Foe(g.position + at, 1e6, 0, 12, 0),
    ];
    g.enemies.addAll(foes);
    final remaining = g.ultimateRemaining;
    g.setPaused(true);
    advance(g, 2);
    g.setPaused(false);
    expect(g.ultimateRemaining, remaining);
    g.choices = [GameEngine.catalog.first];
    advance(g, 2);
    g.choices.clear();
    expect(g.ultimateRemaining, remaining);
    advance(g, 8.5);
    for (final foe in foes) {
      expect(foe.hp, lessThan(foe.maxHp));
    }
    expect(g.damageByWeapon['common-ultimate'], greaterThan(0));
    expect(g.ultimateRemaining, 0);
    expect(g.ultimateDescription, contains('사용 1회'));
  });
  test('ultimate respects closed boss gates and does not grant evolution, slots or persistent resources', () {
    final g = arena();
    charge(g);
    final boss = Foe(g.position + const Offset(0, -120), 1000, 0, 30, 3)
      ..hp = 650.01;
    g.enemies.add(boss);
    g.activateCommonUltimate();
    advance(g, 6);
    expect(boss.hp, greaterThanOrEqualTo(650));
    expect(g.upgrades, isEmpty);
    expect(g.passives, isEmpty);
    expect(g.evolved, isEmpty);
    expect(arena().ultimateCharge, 0);
    expect(
      damageSourceLabel('common-ultimate', armament: '펄스', pilot: '기본'),
      contains('대합체'),
    );
  });
  test('shield counter needs guardian level3 and armor and is pilot/weapon independent', () {
    final g = arena(pilot: 'king', weapon: 'revolver');
    g.upgrades['guardian'] = 2;
    g.passives['armor'] = 1;
    expect(g.synergyReady('shield-counter'), false);
    g.upgrades['guardian'] = 3;
    expect(g.synergyReady('shield-counter'), true);
    g.passives.remove('armor');
    expect(g.synergyReady('shield-counter'), false);
  });
  test('a live hostile guardian interception arms once, not friendly, expired, zero damage or excluded shots', () {
    for (final kind in [4, 19, 20, 21]) {
      final g = arena();
      g.upgrades['guardian'] = 3;
      g.passives['armor'] = 1;
      for (int i = 0; i < 10; i++)
        g.shots.add(
          Shot(g.position + const Offset(0, -35), Offset.zero, 9, kind),
        );
      g.update(.001);
      expect(g.synergyTriggers('shield-counter'), 1, reason: 'kind $kind');
      expect(g.shieldCounterPending, true);
    }
    for (final shot in [
      Shot(Offset.zero, Offset.zero, 9, 0),
      Shot(Offset.zero, Offset.zero, 9, 4, life: 0),
      Shot(Offset.zero, Offset.zero, 0, 4),
      Shot(Offset.zero, Offset.zero, 9, 22),
      Shot(Offset.zero, Offset.zero, 9, 23),
    ]) {
      final g = arena();
      g.upgrades['guardian'] = 3;
      g.passives['armor'] = 1;
      shot.position = g.position + const Offset(0, -35);
      g.shots.add(shot);
      g.update(.001);
      expect(g.shieldCounterPending, false);
    }
  });
  test('an inactive guardian shield does not arm a counter', () {
    final g = arena()..combatTime = 2;
    arm(g);
    expect(g.shieldCounterPending, false);
  });
  test('counter empowers one entire N volley, then expires and cannot stack within cooldown', () {
    final g = arena();
    arm(g);
    expect(g.shieldCounterPending, true);
    final frozen = g.combatTime;
    g.setPaused(true);
    advance(g, 4);
    g.setPaused(false);
    g.choices = [GameEngine.catalog.first];
    advance(g, 4);
    g.choices.clear();
    expect(g.combatTime, frozen);
    g.upgrades['gun'] = 1;
    g.mainCount = 2;
    g.update(.001);
    final volley = g.shots.where((s) => s.kind == 0).toList();
    expect(volley.length, 3);
    expect(
      volley.every((s) => (s.damage - 17 * g.damageFactor * 1.5).abs() < .001),
      true,
    );
    expect(g.shieldCounterPending, false);
    g.shots.clear();
    advance(g, .4);
    expect(
      g.shots
          .where((s) => s.kind == 0)
          .every((s) => (s.damage - 17 * g.damageFactor).abs() < .001),
      true,
    );
    expect(g.synergyTriggers('shield-counter'), 1);
    final timeout = arena();
    arm(timeout);
    advance(timeout, 3.1, quiet: true);
    expect(timeout.shieldCounterPending, false);
    timeout.shots.add(
      Shot(timeout.position + const Offset(0, -35), Offset.zero, 9, 4),
    );
    advance(timeout, .2);
    expect(timeout.synergyTriggers('shield-counter'), 1);
  });
  test(
    'all ten armaments deliver the counter through their existing attack path',
    () {
      for (final spec in armaments) {
        final damages = <double>[];
        for (final counter in [false, true]) {
          final g = arena(weapon: spec.id);
          if (counter)
            arm(g);
          else {
            g.update(.001);
            g.enemies.clear();
          }
          g.upgrades['gun'] = 1;
          g.enemies.add(
            Foe(g.position + const Offset(0, -80), 100000, 0, 12, 0),
          );
          g.update(.001);
          final shots = g.shots
              .where((s) => !s.hostile && s.damage > 0)
              .toList();
          final score = shots.isNotEmpty
              ? shots.map((s) => s.damage).reduce((a, b) => a > b ? a : b)
              : g.damageByWeapon.values.fold(0.0, (a, b) => a + b);
          damages.add(score);
          if (counter) expect(g.shieldCounterPending, false, reason: spec.id);
        }
        expect(damages.first, greaterThan(0), reason: spec.id);
        expect(
          damages.last,
          closeTo(damages.first * 1.5, .001),
          reason: spec.id,
        );
      }
    },
  );
  // v12.17: the target-only main guns are gone; every cat gun fires forward.
  test('armed counter snapshots freeze new details', () {
    final g = arena();
    arm(g);
    expect(g.shieldCounterPending, true);
    final snap = BattleStatisticsSnapshot.fromGame(g);
    expect(snap.synergies.any((s) => s.contains('방패 역습 · 활성')), true);
    expect(snap.ultimate, contains(g.ultimateName));
    expect(snap.ultimate, contains('왕치즈'));
    g.upgrades.clear();
    expect(snap.synergies.any((s) => s.contains('활성')), true);
  });
}
