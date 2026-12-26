import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/chick_nest.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/ui/chick_room.dart';

/// The nest: chicks come home from won houses, grow by being rescued again
/// and are called forward in their attic.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void win(Profile p, String id, int stage, {bool night = false}) =>
      p.completeRun(
        runId: id,
        victory: true,
        stageIndex: stage,
        kills: 100,
        level: 5,
        seconds: 200,
        bossesDefeated: 1,
        training: false,
        challenge: night,
      );

  test('a won house frees a missing chick, two after a night', () async {
    final p = await Profile.load();
    expect(p.nest.rescued, [1, 0, 0, 0, 0, 0, 0, 0, 0]);
    win(p, 'a', 0);
    expect((p.lastRescue, p.lastRescueCount), (1, 1));
    expect(p.nest.rescued[1], 1);
    // the second seat was free, the third chick has to be asked
    expect(p.deployedChicks, [0, 1]);
    win(p, 'b', 0);
    expect(p.nest.rescued[2], 1);
    expect(p.deployedChicks, [0, 1]);
    // the same flight frees nobody twice
    win(p, 'b', 0);
    expect(p.nest.rescued.fold(0, (a, b) => a + b), 3);
    for (var i = 3; i < 9; i++) {
      p.nest.add(i);
    }
    // all at home: every house has its own
    p.rescueChick(13, night: true);
    expect((p.lastRescue, p.lastRescueCount), (4, 2));
    expect(p.nest.rescued[4], 3);
    expect(p.nest.feathers(4), 1);
    await p.save();
    final q = await Profile.load();
    expect(q.nest.rescued, p.nest.rescued);
    p.dispose();
    q.dispose();
  });

  test('five feathers are what the old levels, ranks and hearts were', () {
    expect(ChickNest.strength(5), closeTo(1.7 * 1.18, 1e-9));
    expect(ChickNest.restOf(5), closeTo(.12, 1e-9));
    expect(ChickNest.feathersFor(2), 0);
    expect(ChickNest.feathersFor(3), 1);
    expect(ChickNest.feathersFor(21), 5);
  });

  test('no chick of an old save gets weaker', () {
    final nest = ChickNest.fromOld({
      'petLevels': [20, 0, 1, 70, 5, 0, 0, 0, 0],
      'petRanks': [0, 0, 0, 5, 1, 0, 0, 0, 0],
      'petShards': [2, 0, 7, 0, 0, 0, 0, 0, 0],
      'petEggs': 2,
      'petBond': {
        'awakening': [0, 0, 0, 3, 0, 0, 0, 0, 0],
      },
    });
    expect(ChickNest.strength(nest.feathers(0)), greaterThanOrEqualTo(1.19));
    expect(nest.feathers(3), 5);
    expect(nest.rescued[2], 8); // seven genes and the chick itself
    // the two tickets brought home two of the missing ones
    expect(nest.rescued[1], 1);
    expect(nest.rescued[5], 1);
    expect(nest.rescued[6], 0);
  });

  testWidgets('chicks are called forward and take their cushions', (t) async {
    t.view.physicalSize = const Size(360, 557);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final p = await Profile.load();
    p.nest.rescued.setAll(0, [2, 1, 1, 0, 0, 1, 0, 0, 0]);
    var flown = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChickRoom(profile: p, onFly: () => flown++),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 500));
    final seat = find.byKey(const Key('pet-deploy'));
    for (final k in [5, 2]) {
      await t.tap(find.byKey(ValueKey('chick-$k')));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(Dialog), findsNothing);
      await t.tap(seat);
      await t.pump(const Duration(milliseconds: 500));
      expect(p.deployedChicks, contains(k));
    }
    // two seats: the one aboard longest made room
    expect(p.deployedChicks, [5, 2]);
    await t.tap(seat);
    await t.pump(const Duration(milliseconds: 500));
    expect(p.deployedChicks, [5]);
    // four are missing: the note on the wall says where they are found
    await t.tap(find.byKey(const Key('chick-poster')));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('chick-fly')));
    expect(flown, 1);
    // with all of them at home the note is gone
    for (final k in [3, 4, 6, 7, 8]) {
      p.nest.add(k);
    }
    p.contentChanged();
    await t.pump();
    expect(find.byKey(const Key('chick-poster')), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    p.dispose();
  });
}
