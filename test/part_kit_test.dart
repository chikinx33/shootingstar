import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/cat_tower.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';

/// What is kept between flights (docs/REBUILD_DESIGN.md, 11.1 and 11.2).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  KitPiece at(String id) => KitPiece.of(id)!;

  test('a new cat has one plain part in every place', () {
    final kit = PartKit.starter();
    expect(kit.fitted.keys, KitPlace.values);
    expect(kit.fitted.values.every((p) => p.grade == 0), isTrue);
    expect(kit.perks, isEmpty);
    expect(kit.merges, 0);
  });

  test('three alike become one of the next grade', () {
    final kit = PartKit.starter()..add(at('laser@0'), 7);
    expect(kit.merges, 2);
    final done = kit.merge(at('laser@0'))!;
    expect([done.made.id, done.fitted], ['laser@1', false]);
    expect([kit.count(at('laser@0')), kit.count(at('laser@1'))], [4, 1]);
    expect(kit.merge(at('laser@1')), isNull);
  });

  test('the part on the craft goes in too, and what it makes stays on', () {
    final kit = PartKit.starter()..levels[KitPlace.tip] = 6;
    final on = kit.fitted[KitPlace.tip]!;
    kit.add(on, 1);
    expect(kit.canMerge(on), isFalse);
    kit.add(on, 1);
    expect(kit.merge(on)!.fitted, isTrue);
    expect(kit.fitted[KitPlace.tip], on.next);
    expect(kit.count(on), 0);
    expect(kit.level(KitPlace.tip), 6, reason: 'the place has the level');
  });

  test('merging everything builds up from the bottom and loses nothing', () {
    final kit = PartKit.starter()
      ..add(at('yarn@0'), 27)
      ..add(at('nose:night@4'), 3)
      ..add(at('paw@5'), 9);
    int worth() => [
      ...kit.bag.entries.map(
        (e) => math.pow(3, at(e.key).grade).toInt() * e.value,
      ),
      ...kit.fitted.values.map((p) => math.pow(3, p.grade).toInt()),
    ].reduce((a, b) => a + b);
    final before = worth();
    expect(kit.mergeAll(), hasLength(9 + 3 + 1 + 1));
    expect(worth(), before);
    expect(kit.count(at('yarn@3')), 1);
    expect(kit.count(at('nose:night@5')), 1);
    expect(kit.count(at('paw@5')), 9, reason: 'nothing lies above the last');
    expect(kit.nextMerge, isNull);
  });

  test('a swapped part goes back in the box', () {
    final kit = PartKit.starter()..add(at('ball@2'));
    final was = kit.fitted[KitPlace.under]!;
    expect(kit.fit(at('ball@2')), isTrue);
    expect(kit.fitted[KitPlace.under]!.id, 'ball@2');
    expect(kit.count(was), 1);
    expect(kit.fit(at('ball@2')), isFalse);
  });

  test('every grade and every level is worth more than the last', () {
    final kit = PartKit.starter();
    for (final kind in KitKind.all) {
      for (var g = 0; g < PartKit.top; g++) {
        final a = KitPiece(kind, g);
        expect(kit.value(a.next), greaterThan(kit.value(a)), reason: a.id);
        expect(kit.value(a, 2), greaterThan(kit.value(a, 1)), reason: a.id);
      }
    }
    for (final place in KitPlace.values.where((p) => p.gear)) {
      kit.fitted[place] = KitPiece(KitKind.at(place).first, 2);
    }
    expect(kit.perks.values, [1, 1, 1, 1]);
    for (final place in KitPlace.values.where((p) => p.gear)) {
      kit.fitted[place] = KitPiece(KitKind.at(place).first, 4);
    }
    expect(kit.perks.values, [2, 2, 2, 2]);
  });

  test('boxes keep their chances and the promised hero', () {
    final kit = PartKit.starter(), rng = math.Random(4);
    final got = List.filled(4, 0);
    var since = 0;
    for (var i = 0; i < 4000; i++) {
      final out = kit.open(rng);
      expect(out, hasLength(PartKit.boxParts));
      for (final p in out) {
        got[p.grade]++;
      }
      since = out.any((p) => p.grade == 3) ? 0 : since + 1;
      expect(since, lessThan(PartKit.sure));
    }
    expect(PartKit.odds.reduce((a, b) => a + b), 100);
    expect(got[0] / 12000, closeTo(.68, .03));
    expect(got[1] / 12000, closeTo(.22, .02));
    expect(got[2] / 12000, closeTo(.065, .01));
    expect(got[3] / 12000, greaterThan(.015));
  });

  test('farther houses bring better parts, a big one never a plain one', () {
    double mean(int world, {bool boss = false}) {
      final kit = PartKit.starter(), rng = math.Random(9);
      var sum = 0;
      for (var i = 0; i < 3000; i++) {
        final p = kit.find(rng, world: world, boss: boss);
        if (boss) expect(p.grade, greaterThan(0));
        sum += p.grade;
      }
      return sum / 3000;
    }

    expect(mean(9), greaterThan(mean(0) + .1));
    expect(mean(0, boss: true), greaterThan(mean(0)));
  });

  test('levels cost churu and wait for the houses', () async {
    final p = await Profile.load();
    p.credits = 5000;
    var paid = 0;
    while (p.raisePlace(KitPlace.wings)) {
      paid += PartKit.price(p.kit.level(KitPlace.wings) - 1);
    }
    expect(p.kit.level(KitPlace.wings), PartKit.cap(0));
    expect(p.credits, 5000 - paid);
    p.clearedStages.add(0);
    expect(p.raisePlace(KitPlace.wings), isTrue);
    p.credits = 0;
    p.clearedStages.addAll([1, 2]);
    expect(p.raisePlace(KitPlace.wings), isFalse);
    p.dispose();
  });

  test('the first win brings what the first merge needs', () async {
    final p = await Profile.load();
    final first = p.kit.fitted[KitPlace.tip]!;
    p.completeRun(
      victory: true,
      stageIndex: 0,
      kills: 40,
      level: 5,
      seconds: 200,
      training: false,
      runId: 'first',
    );
    expect(p.lastFinds, [first, first]);
    expect(p.kit.canMerge(first), isTrue);
    p.completeRun(
      victory: false,
      stageIndex: 1,
      kills: 4,
      level: 1,
      seconds: 40,
      training: false,
      runId: 'short',
    );
    expect(p.lastFinds, isEmpty);
    p.completeRun(
      victory: false,
      stageIndex: 1,
      kills: 40,
      level: 5,
      seconds: 150,
      training: false,
      runId: 'long',
    );
    expect(p.lastFinds, hasLength(1));
    // a flight that pays nothing does not show the last one's parts again
    p.completeRun(
      victory: true,
      stageIndex: 1,
      kills: 40,
      level: 5,
      seconds: 150,
      training: false,
      runId: 'long',
    );
    expect(p.lastFinds, isEmpty);
    p.dispose();
  });

  test('a box takes a key first, then stardust, then nothing', () async {
    final p = await Profile.load();
    p
      ..gearKeys = 1
      ..blueprints = PartKit.boxStardust + 3;
    expect(p.openPartBox(math.Random(1)), hasLength(3));
    expect([p.gearKeys, p.blueprints], [0, PartKit.boxStardust + 3]);
    expect(p.openPartBox(math.Random(1)), hasLength(3));
    expect(p.blueprints, 3);
    expect(p.openPartBox(math.Random(1)), isEmpty);
    p.dispose();
  });

  test('the tower: sixty steps, a big one on every fifth', () async {
    final p = await Profile.load();
    p.credits = 9999999;
    var paid = 0;
    while (p.climbTower()) {
      paid += CatTower.price(p.kit.tower);
      expect(
        CatTower.prize(p.kit.tower).big,
        p.kit.tower % CatTower.perFloor == 0,
      );
    }
    expect(p.kit.tower, CatTower.top);
    expect(p.credits, 9999999 - paid);
    expect(CatTower.count(60, TowerPrize.attack), 24);
    expect(CatTower.count(60, TowerPrize.hull), 24);
    expect(CatTower.count(60, TowerPrize.heart), 3);
    p.dispose();
  });

  test('all of it comes back from a save', () async {
    final p = await Profile.load();
    p.kit
      ..add(at('zap@3'), 2)
      ..fitted[KitPlace.core] = at('repair@4')
      ..levels[KitPlace.nose] = 9
      ..tower = 17
      ..dry = 6;
    p.contentChanged();
    await p.save();
    final q = await Profile.load();
    expect(jsonEncode(q.kit.toJson()), jsonEncode(p.kit.toJson()));
    expect(q.moduleLoadout.parts['S1']!.partId, 'repair');
    // nonsense in a save is dropped, never fatal
    final kit = PartKit.restore({
      'bag': {'zap@9': 4, 'nothing@1': 2, 'zap@1': -3, 'laser@1': 2},
      'fitted': {'nose': 'laser@1'},
      'levels': {'nose': 999},
      'tower': 5000,
    })!;
    expect(kit.bag, {'laser@1': 2});
    expect(kit.fitted[KitPlace.nose]!.place, KitPlace.nose);
    expect(kit.level(KitPlace.nose), PartKit.maxLevel);
    expect(kit.tower, CatTower.top);
    p.dispose();
    q.dispose();
  });

  test('an old save keeps its parts, and its churu comes back once', () async {
    final old = Profile.freshProgress()
      ..remove('kit')
      ..['credits'] = 100
      ..['blueprints'] = 10
      ..['catGear'] = {
        'items': [
          {'id': 1, 'set': 'night', 'slot': 'nose', 'rarity': 3, 'level': 5},
          {'id': 2, 'set': 'bloom', 'slot': 'nose', 'rarity': 1, 'level': 4},
        ],
        'equipped': {'nose': 1},
      };
    SharedPreferences.setMockInitialValues({
      Profile.storageKey: jsonEncode(old),
    });
    final p = await Profile.load();
    expect(p.kit.fitted[KitPlace.nose]!.id, 'nose:night@3');
    expect(p.kit.level(KitPlace.nose), 5);
    expect(p.kit.count(at('nose:bloom@1')), 1);
    expect(p.credits, greaterThan(100), reason: 'the spare one\'s levels');
    expect(p.updateNotices, hasLength(1));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('${Profile.storageKey}.beforePartKit'), isTrue);
    final churu = p.credits;
    await p.save();
    final q = await Profile.load();
    expect(q.credits, churu);
    expect(q.updateNotices.length, lessThanOrEqualTo(1));
    expect(jsonEncode(q.kit.toJson()), jsonEncode(p.kit.toJson()));
    p.dispose();
    q.dispose();
  });
}
