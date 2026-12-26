import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/ship_modules.dart';
import 'package:shootingstar/data/aircraft_assembly.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/game/experience_crystals.dart';
import 'package:shootingstar/ui/card_box.dart';
import 'package:shootingstar/ui/battle_statistics.dart';


GameEngine arena(String mount, {String part = 'gun_vulcan', int level = 3}) =>
    GameEngine(
      stageIndex: 0,
      shipIndex: 0,
      aircraft: AircraftAssembly(
        hull: 0,
        modules: ModuleSnapshot(0, 1, {
          mount: OwnedModulePart('test-instance', part, level),
        }),
      ),
      attackLevel: 0,
      hullLevel: 0,
      magnetLevel: 0,
      equipmentIndex: -1,
      seed: 66,
    )..xpNeeded = 1e8;
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  // v12.11: each slot takes only the device drawn there
  test('same gun produces actual outward and rear fan projectiles', () {
    for (final mount in ['W1', 'W3']) {
      final g = arena(mount);
      g.enemies.add(Foe(g.position + const Offset(120, 0), 10000, 0, 10, 0));
      g.update(.001);
      final shots = g.shots
          .where((s) => s.weapon.startsWith('part:$mount:'))
          .toList();
      expect(
        shots,
        hasLength(
          mount == 'W1'
              ? 2
              : mount == 'W3'
              ? 3
              : 1,
        ),
        reason: mount,
      );
      if (mount == 'W1') {
        expect(shots.first.velocity.dx, lessThan(0));
        expect(shots.last.velocity.dx, greaterThan(0));
        expect(shots.every((s) => s.velocity.dy < 0), isTrue);
      } else {
        expect(shots.every((s) => s.velocity.dy > 0), isTrue);
      }
      expect(shots.every((s) => s.kind == 0), isTrue);
    }
  });
  test('ground masks, empty mounts, checkpoint and module choices follow new loadout', () {
    final g = arena('W1');
    final ground = Foe(
      g.position,
      1000,
      0,
      10,
      0,
      plane: AircraftTarget.ground,
    );
    expect(g.partSourceHits('part:W1:gun_vulcan', ground), isFalse);
    expect(g.partSourceHits('part:W2:missile_hawk', ground), isTrue);
    expect(g.partSourceHits('module-main', ground), isFalse);
    g.update(.02);
    final copy = BattleCheckpoint.restore(
      jsonDecode(jsonEncode(g.checkpoint())),
    );
    expect(copy.moduleLoadout!.toJson(), g.moduleLoadout!.toJson());
    g.choices = [const UpgradeChoice('part:W1', 'W1 강화', '파츠 강화', 'gun')];
    g.chooseUpgrade('part:W1');
    expect(g.upgrades['part:W1'], 1);
    expect(g.missingPartners, isEmpty);
    expect(g.canEvolve('part:W1'), isFalse);
    g.upgrades['part:W1'] = 2;
    final strengthened = BattleCheckpoint.restore(
      jsonDecode(jsonEncode(g.checkpoint())),
    );
    expect(strengthened.upgrades['part:W1'], 2);
    final invalid =
        jsonDecode(jsonEncode(g.checkpoint())) as Map<String, dynamic>;
    (invalid['upgrades'] as Map)['part:W2'] = 1;
    expect(() => BattleCheckpoint.restore(invalid), throwsFormatException);
    g.xpNeeded = 1;
    g.xp = 1;
    g.crystals.add(ExperienceCrystal.at(g.position, 1));
    g.update(.02);
    expect(g.choices, isNotEmpty);
    final decision = BattleCheckpoint.restore(
      jsonDecode(jsonEncode(g.checkpoint())),
    );
    expect(decision.choices.map((c) => c.id), g.choices.map((c) => c.id));
    expect(
      g.choices
          .where((c) => c.id.startsWith('part:'))
          .every((c) => c.id == 'part:W1'),
      isTrue,
    );
    final empty = GameEngine(
      stageIndex: 0,
      shipIndex: 0,
      aircraft: AircraftAssembly(modules: ModuleSnapshot(0, 1, {})),
      attackLevel: 0,
      hullLevel: 0,
      magnetLevel: 0,
      equipmentIndex: -1,
    );
    empty.update(.01);
    expect(empty.shots.any((s) => s.weapon == 'module-main'), isTrue);
    expect(empty.shots.any((s) => s.weapon.startsWith('part:')), isFalse);
  });
  test('the craft itself has no level any more: the hangar does it all', () {
    GameEngine make(int level) => GameEngine(
      stageIndex: 0,
      shipIndex: 0,
      aircraft: AircraftAssembly(
        modules: ModuleSnapshot(0, level, {
          'W1': const OwnedModulePart('same', 'gun_vulcan', 3),
        }),
      ),
      attackLevel: 0,
      hullLevel: 0,
      magnetLevel: 0,
      equipmentIndex: -1,
    );
    final a = make(1), b = make(10);
    expect(b.damageFactor, a.damageFactor);
    expect(b.maxHp, a.maxHp);
    expect(b.partStats('W1').damage, closeTo(a.partStats('W1').damage, 1e-9));
  });
  test('wing missiles keep homing and hit the ground', () {
    final g = arena('W2', part: 'missile_hawk');
    final target = Foe(
      g.position + const Offset(0, -110),
      10000,
      0,
      18,
      0,
      plane: AircraftTarget.ground,
    );
    g.enemies.add(target);
    for (var i = 0; i < 90; i++) g.update(1 / 60);
    expect(g.damageByWeapon['part:W2:missile_hawk'] ?? 0, greaterThan(0));
    expect(target.hp, lessThan(target.maxHp));
  });
  testWidgets(
    'part growth card, details and statistics accept the actual mounted skill id',
    (tester) async {
      final g = arena('W3');
      g.choices = [
        const UpgradeChoice(
          'enh|part:W3',
          '발칸 건',
          '강화 1/3 · 피해 +25%',
          'part:W3',
          growth: 'enh',
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CardBox(
              game: g,
              onChoose: g.chooseUpgrade,
              onReroll: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // the first touch only looks, the second takes the card
      await tester.tap(find.byKey(const Key('upgrade-enh|part:W3')));
      await tester.pump(const Duration(milliseconds: 32));
      await tester.tap(find.byKey(const Key('upgrade-enh|part:W3')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2100));
      expect(g.enh('part:W3'), 1);
      expect(g.combatSkill('part:W3').name, contains('발칸'));
      expect(g.evolutionHint('part:W3'), contains('장착 파츠'));
      expect(g.synergyDetails.join(), contains('W3'));
      expect(tester.takeException(), isNull);
      // A real chest grants one free weapon growth step (v12).
      g.choices = [];
      g.supplies.add(Supply(g.position, 3));
      g.update(.01);
      expect(g.pickupNotice, contains('무기 성장'));
      final report = BattleStatisticsSnapshot.fromGame(g);
      expect(report.weapons.any((w) => w.name.contains('발칸')), isTrue);
    },
  );
}
