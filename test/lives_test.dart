import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/cat_memories.dart';
import 'package:shootingstar/data/nine_lives.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/data/shop_ledger.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/ui/nap_sheet.dart';
import 'package:shootingstar/ui/ship_hangar.dart';

import 'foes_test.dart' show house;

/// Nine lives and the memories of a cat (docs/REBUILD_DESIGN.md, chapter 11).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Mulmaru',
    )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
  });

  const min = 60 * 1000;
  Future<Profile> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return Profile.load();
  }

  var flights = 0;
  void fly(
    Profile p, {
    bool win = false,
    int seconds = 200,
    bool night = false,
    bool training = false,
  }) => p.completeRun(
    victory: win,
    stageIndex: 0,
    kills: 30,
    level: 1,
    seconds: seconds,
    training: training,
    challenge: night,
    bossesDefeated: win ? 9 : 0,
    runId: 'life-${flights++}',
    kept: 1,
  );

  /// Past the first two days.
  void grown(Profile p) => p.lives.graceUntil = 0;

  test('lives come back one by one, twenty minutes each', () {
    final l = NineLives();
    expect(l.count(0), 9);
    expect(l.lose(0), isTrue);
    expect(l.lose(5 * min), isTrue);
    expect((l.count(5 * min), l.next(5 * min)), (7, 15 * min));
    expect(l.count(20 * min), 8);
    expect(l.count(40 * min), 9);
    for (var i = 0; i < 9; i++) {
      expect(l.lose(50 * min), isTrue);
    }
    expect((l.count(50 * min), l.lose(50 * min)), (0, false));
    expect(l.giveBack(50 * min), isTrue);
    expect(l.count(50 * min), 1);
    // however the clock was turned, never more than nine are missing
    final old = NineLives.restore({'fullAt': 1 << 50, 'grace': 1 << 50}, 0);
    expect(old.count(NineLives.each), 1);
    expect(old.safe(NineLives.grace), isFalse);
    expect(NineLives.restore(null, 0).safe(NineLives.grace - 1), isTrue);
    expect(NineLives.restore('x', 0).count(0), 9);
  });

  test(
    'only a lost flight costs one, and never in the first two days',
    () async {
      final p = await fresh();
      fly(p);
      expect((p.livesLeft, p.lifeLost), (9, false));
      grown(p);
      fly(p, seconds: 9);
      fly(p, training: true);
      fly(p, win: true);
      expect((p.livesLeft, p.lifeLost), (9, false));
      fly(p);
      expect((p.livesLeft, p.lifeLost), (8, true));
      await p.save();
      final q = await Profile.load();
      expect(q.livesLeft, 8);
      expect(q.lives.safe(q.lifeClock), isFalse);
      // an advert gives one back; with all nine there is nothing to give
      expect(q.grantAdOffer(AdOffer.life), isTrue);
      expect(q.livesLeft, 9);
      expect(q.grantAdOffer(AdOffer.life), isFalse);
    },
  );

  test('a won flight leaves its cat a memory, prints cost memories', () async {
    final p = await fresh();
    fly(p, win: true);
    expect((p.memories.piecesOf(0), p.newMemories), (1, 1));
    fly(p, win: true, night: true);
    expect((p.memories.piecesOf(0), p.newMemories), (3, 2));
    fly(p);
    expect(p.newMemories, 0);
    expect(p.stampCat(0), isTrue);
    expect((p.memories.piecesOf(0), p.memories.printsOf(0)), (0, 1));
    expect(p.stampCat(0), isFalse);
    expect(p.memories.piecesOf(1), 0, reason: 'memories are its own');
    p.memories.add(1, 99);
    expect(p.stampCat(1), isFalse, reason: 'not with us yet');
    p.memories.add(0, CatMemories.whole);
    for (var i = 1; i < 5; i++) {
      expect(p.stampCat(0), isTrue);
    }
    expect((p.memories.need(0), p.memories.next(0)), (0, null));
    expect(p.memories.piecesOf(0), 3);
    await p.save();
    expect((await Profile.load()).memories.printsOf(0), 5);
  });

  test('the level an old save had comes back as memories', () async {
    final p = await fresh();
    final raw = p.exportProgress()
      ..remove('memories')
      ..remove('lives')
      ..['pilotLevel'] = 12;
    SharedPreferences.setMockInitialValues({
      Profile.storageKey: jsonEncode(raw),
    });
    final q = await Profile.load();
    expect(q.memories.piecesOf(0), 12);
    expect(q.lives.safe(q.lifeClock), isTrue);
  });

  test('each print does to the pounce what it says', () async {
    Future<GameEngine> cat(int ship, int prints) =>
        house(0, ship: ship, prints: prints);
    final none = await cat(0, 0), all = await cat(0, 5);
    expect(all.pounceMax, none.pounceMax + 1);
    // prints 1 and 4: quicker again
    for (final g in [none, all]) {
      g
        ..update(.02)
        ..developerInvincible = true;
    }
    double after(GameEngine g) {
      g.position = g.screenOrigin + const Offset(200, 600);
      expect(g.pounceTo(g.position - const Offset(0, 120)), isTrue);
      for (var i = 0; i < 40; i++) {
        g.update(.025);
      }
      return g.pounceMax - g.pounces;
    }

    expect(after(all), lessThan(after(none)));
    final cloud = await cat(1, 3), kami = await cat(2, 3);
    expect(cloud.pawFar, 480);
    expect((await cat(1, 2)).pawFar, 400);
    kami
      ..update(.02)
      ..position = kami.screenOrigin + const Offset(200, 600);
    kami.pounceTo(kami.position - const Offset(0, 120));
    expect(kami.shade!.left, closeTo(4, .1));
  });

  for (final height in [639.0, 779.0]) {
    testWidgets('the cat page stamps a print $height', (t) async {
      t.view.physicalSize = Size(360, height);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = (await t.runAsync(fresh))!..memories.add(0, 4);
      await t.pumpWidget(MaterialApp(home: ShipHangar(profile: p)));
      await t.pump();
      expect(find.text(PawPrint.quick.line), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('cat-print-2')));
      await t.pump();
      expect(find.text(PawPrint.ways[0]), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('cat-stamp-0')));
      await t.pump();
      expect((p.memories.printsOf(0), p.memories.piecesOf(0)), (1, 1));
      expect(find.text(PawPrint.quick.line), findsOneWidget);
      expect(find.text('1/6'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });

    testWidgets('no lives: a nap instead of a flight $height', (t) async {
      t.view.physicalSize = Size(360, height);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = (await t.runAsync(fresh))!;
      grown(p);
      p.lives.fullAt = p.lifeClock + 9 * NineLives.each - 1000;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: NapSheet(profile: p)),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      expect(find.text('낮잠'), findsOneWidget);
      expect(find.byKey(const Key('nap-clock')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });
  }
}
