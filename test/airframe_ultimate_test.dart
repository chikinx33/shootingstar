import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/data/aircraft_assembly.dart';
import 'package:shootingstar/data/ship_modules.dart';
import 'package:shootingstar/game/engine.dart';

/// v12.16 (user 2026-10-27): the craft sheds its parts at take-off and earns
/// them back on level-ups. (The grand merge: titan_test.dart.)
GameEngine craft(int ship, {Map<String, OwnedModulePart>? parts}) => GameEngine(
  stageIndex: 0,
  shipIndex: ship,
  aircraft: AircraftAssembly(
    hull: ship,
    modules: ModuleSnapshot(
      ship,
      1,
      parts ??
          {
            'W1': OwnedModulePart('w1', 'gun_vulcan', 1),
            'W2': OwnedModulePart('w2', 'missile_hawk', 1),
          },
    ),
  ),
  attackLevel: 0,
  hullLevel: 0,
  magnetLevel: 0,
  equipmentIndex: -1,
  seed: 7,
);

void main() {
  test(
    'a sortie sheds its parts and earns them back one level-up at a time',
    () {
      final g = craft(0)..xpNeeded = 1e9;
      g.startDisassembled();
      expect(g.assembleInFlight, isTrue);
      expect(g.detachedLayers, containsAll(['gun_l', 'missile_l', 'wing_l']));
      // shed weapons do not fire
      for (var i = 0; i < 90; i++) {
        g.update(1 / 60);
      }
      expect(g.shots.any((s) => s.weapon.startsWith('part:')), isFalse);
      // a level-up offers one shed part, picked at random
      final merge = g.mergeChoiceFor('W1');
      expect(g.rollMergeChoice()!.id, startsWith('merge:'));
      g.choices = [merge];
      g.chooseUpgrade(merge.id);
      expect(g.mergingPart, 'W1');
      final hp = g.hp;
      g.shots.add(Shot(g.position, Offset.zero, 50, 4, life: 1));
      g.update(1 / 60);
      expect(g.hp, hp, reason: 'untouchable while soaring to merge');
      // v12.17: the merge runs on the real clock — a lifted finger (5%
      // combat speed) does not slow it; it ends in 1.2 s
      for (var i = 0; i < 75; i++) {
        g.update(.05 / 60, presentationDelta: 1 / 60);
      }
      expect(g.attached, contains('W1'));
      expect(g.mergingPart, isNull);
      expect(g.detachedLayers.contains('gun_l'), isFalse);
      expect(g.shedParts, isNot(contains('W1')));
    },
  );

  test('shed weapons cannot grow or hide an attached copy', () {
    final g = craft(
      0,
      parts: {
        'W1': OwnedModulePart('front', 'gun_vulcan', 1),
        'W3': OwnedModulePart('rear', 'gun_vulcan', 1),
      },
    )..startDisassembled();
    g.growthEnhance['part:W1'] = 1;
    g.growthEnhance['part:W3'] = 2;
    Iterable<String> cards() =>
        g.growthChoices().map((c) => c.id).where((id) => id.contains('|part:'));
    expect(cards(), isEmpty);
    g.attached.add('W3');
    expect(cards(), unorderedEquals(['enh|part:W3', 'evo|part:W3']));
    g.growthEnhance['part:W1'] = 3;
    g.growthEvolve['part:W1'] = 3;
    expect(cards(), isNot(contains('ult|part:W1')));
    g.attached.add('W1');
    expect(cards(), contains('ult|part:W1'));
  });

  test('without wings gems are only taken by touch; magnet skill waits', () {
    final g = craft(0)..xpNeeded = 1e9;
    g.startDisassembled();
    expect(g.collectionRadius, lessThan(30));
    g.attached.add('wings');
    expect(g.collectionRadius, greaterThan(40));
  });

  test('every kill pays a little experience at once', () {
    final g = craft(0)..xpNeeded = 1e9;
    g.developerPrepare(scene: 6, enemyCount: 6, shotCount: 0);
    final before = g.xp;
    for (final e in g.enemies) {
      e.hp = 0;
    }
    g.update(1 / 60);
    expect(g.xp, greaterThan(before));
  });

  test('engines built outside a sortie keep the whole craft', () {
    final g = craft(0);
    expect(g.assembleInFlight, isFalse);
    expect(g.detachedLayers, isEmpty);
    expect(g.rollMergeChoice(), isNull);
  });
}
