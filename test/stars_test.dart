import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/ship_sprite_art.dart';
import 'package:shootingstar/art/town_art.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/data/star_book.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/fixed_lobby.dart';
import 'package:shootingstar/ui/result_yard.dart';

import 'foes_test.dart' show house, kept, quiet;

/// A star is a thing that stayed (docs/REBUILD_DESIGN.md, chapter 5).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);

  Future<Profile> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return Profile.load();
  }

  var flights = 0;
  int fly(Profile p, int stage, int mask, {bool night = false}) =>
      p.completeRun(
        victory: true,
        stageIndex: stage,
        kills: 60,
        level: 1,
        seconds: 600,
        training: false,
        challenge: night,
        bossesDefeated: 9,
        runId: 'flight-${flights++}',
        kept: mask,
      );

  test('the best flight of a house counts, by day and by night', () {
    final book = StarBook();
    expect(book.record(3, 5), 2);
    expect(book.record(3, 2), 0, reason: 'fewer things than before');
    expect(book.mask(3), 5);
    expect(book.record(3, 7), 1);
    expect(book.record(3, 1, night: true), 1);
    expect(book.total, 4);
    final again = StarBook.restore(book.toJson(), {1, 2}, {});
    expect((again.of(3), again.of(3, night: true), again.of(1)), (3, 1, 0));
    // a save from before the stars: one for every house looked after
    final old = StarBook.restore(null, {0, 1}, {0});
    expect((old.of(0), old.of(1), old.of(0, night: true)), (1, 1, 1));
    expect(
      StarBook.restore(
        {
          'day': {'0': 99, 'x': 1, '1': 3},
          'night': 4,
        },
        {},
        {},
      ).total,
      2,
    );
  });

  test('new stars pay once, and every tenth is a box key', () async {
    final p = await fresh();
    FleetRewardOf star(Profile p) => (
      p.lastCampaignReward!.entries
          .where((e) => e.$1 == '새 별')
          .fold(0, (n, e) => n + e.$2.credits),
      p.lastCampaignReward!.entries
          .where((e) => e.$1 == '새 별')
          .fold(0, (n, e) => n + e.$2.gearKeys),
    );
    fly(p, 0, 3);
    expect(star(p), (40, 0));
    fly(p, 0, 3);
    expect(star(p), (0, 0));
    expect(p.newStars, 0);
    fly(p, 0, 7);
    expect(star(p), (20, 0));
    fly(p, 1, 7);
    fly(p, 2, 7);
    expect(p.stars.total, 9);
    final dust = p.blueprints;
    fly(p, 0, 1, night: true);
    expect(p.blueprints - dust, greaterThanOrEqualTo(4), reason: 'star + 3');
    expect(star(p), (0, 1), reason: 'the tenth star');
    await p.save();
    final q = await Profile.load();
    expect((q.stars.total, q.stars.mask(0)), (10, 7));
    // no star at all still opens the next house
    fly(p, 3, 0);
    expect(p.canStage(4), isTrue);
    expect(p.stars.of(3), 0);
  });

  test('guarded houses earn while nobody plays', () async {
    final p = await fresh();
    final now = DateTime.now();
    expect(p.territoryIncome, 40);
    p.clearedStages.addAll([0, 1, 2]);
    p.stars.record(1, 7);
    expect(p.territoryIncome, 44);
    p.lastPatrol = now
        .subtract(const Duration(hours: 9))
        .millisecondsSinceEpoch;
    final before = p.credits;
    expect(p.claimPatrol(now), isTrue);
    expect(p.credits - before, 44 * 8);
  });

  Future<GameEngine> bossAt(double hp) async {
    final g = await house(0)
      ..developerInvincible = true;
    quiet(g, .1);
    g.elapsed = g.nextBossAt;
    for (var i = 0; i < 400 && g.boss == null; i++) {
      g.update(.025);
    }
    kept.add(g.boss!);
    quiet(g, 3);
    g.boss!.hp = g.boss!.maxHp * hp;
    g.update(.025);
    return g;
  }

  Foe arm(GameEngine g) => g.enemies.singleWhere((e) => e.partKind == 4);

  test('a boss reaches for what is left and bolts it on', () async {
    final g = await bossAt(.4);
    expect(arm(g).prey!.state, KeepState.home);
    final k = arm(g).prey!;
    kept.add(arm(g));
    g.position = g.screenOrigin + const Offset(400, 500);
    for (var i = 0; i < 600 && k.state != KeepState.worn; i++) {
      g.shots.clear();
      g.boss!.hp = g.boss!.maxHp * .4;
      g.update(.025);
    }
    expect(k.state, KeepState.worn);
    expect(g.keepsMask & 1 << g.keeps.indexOf(k), 0);
    // beaten with it still on: that star is gone
    g.boss!.hp = 0;
    for (var i = 0; i < 40; i++) {
      g.update(.025);
    }
    expect(k.state, KeepState.stolen);
  });

  test('a claw that is struck down lets go', () async {
    final g = await bossAt(.4);
    final claw = arm(g), k = claw.prey!;
    kept.add(claw);
    for (var i = 0; i < 400 && claw.step < 2; i++) {
      g.shots.clear();
      g.update(.025);
    }
    expect(k.state, KeepState.carried);
    claw.hp = 0;
    for (var i = 0; i < 400 && k.state != KeepState.home; i++) {
      g.shots.clear();
      g.enemies.removeWhere((e) => e.partKind == 0 && e != g.boss);
      g.update(.025);
    }
    expect(k.state, KeepState.home);
    expect(g.keepsMask, 7);
  });

  testWidgets('the things come home one by one, each lighting a star', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await (FontLoader(
        'Mulmaru',
      )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
      await TownArt.load(0);
    });
    final p = (await tester.runAsync(fresh))!;
    p.soundEnabled = false;
    final g = (await tester.runAsync(() => house(0)))!
      ..update(.02)
      ..finished = true
      ..victory = true;
    g.keeps[1].state = KeepState.stolen;
    ShipSpriteArt.moving = true;
    addTearDown(() => ShipSpriteArt.moving = null);
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(profile: p, engineFactory: () => g),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final yard = tester.widget<ResultYard>(find.byType(ResultYard));
    expect((yard.kept, yard.win, yard.stars), (5, true, true));
    expect(ResultScene.landings(5), hasLength(2));
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    // a star is still to be had here
    expect(find.byKey(const Key('result-again')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the messenger chick hands over the churu on the spot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final p = (await tester.runAsync(fresh))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: p,
            builder: (context, _) => FixedLobby(
              profile: p,
              top: 56,
              onLaunch: () {},
              onMap: () {},
              onBoard: () {},
              onMail: () {},
              onCat: () {},
              onHangar: () {},
              onNest: () {},
            ),
          ),
        ),
      ),
    );
    final chick = find.bySemanticsLabel(RegExp('^내 영역'));
    final start = p.credits;
    p.lastPatrol = DateTime.now().millisecondsSinceEpoch;
    await tester.tap(chick);
    await tester.pump();
    expect(find.text('아직 모으는 중이다삐약!'), findsOneWidget);
    expect(p.credits, start);
    p.lastPatrol = DateTime.now().millisecondsSinceEpoch - 3 * 3600 * 1000;
    await tester.tap(chick);
    await tester.pump();
    expect(p.credits - start, 120);
    expect(find.text('내 영역에서 모아 왔다삐약!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

typedef FleetRewardOf = (int, int);
