import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/flight_scene_art.dart';
import 'package:shootingstar/art/game_art.dart';
import 'package:shootingstar/art/pixel_stage.dart';
import 'package:shootingstar/art/raster_assets.dart';
import 'package:shootingstar/data/control_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/card_box.dart';

import 'foes_test.dart' show house, kept, quiet;

/// The street forks twice in a flight (docs/REBUILD_DESIGN.md, chapter 3).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);
  final shots = Platform.environment['PIXEL_SHOTS'];

  /// A flight that already has two parts, standing before [roads].
  Future<GameEngine> at(List<Road> roads, {bool night = false}) async {
    final g = await house(3, night: night)
      ..startDisassembled();
    g.deck!.parts.addAll([RunPart(RunKind.yarn), RunPart(RunKind.paw)]);
    g.openFork(roads);
    quiet(g, 4, until: () => g.fork?.stage == ForkStage.wait);
    expect(g.fork!.stage, ForkStage.wait);
    return g;
  }

  /// Flies into road [i] and waits until it has given what it has.
  void enter(GameEngine g, int i) {
    quiet(g, .2);
    g.steerTarget = g.forkSpot(i);
    quiet(g, 3, until: () => g.fork?.paid ?? true);
    expect(g.fork?.taken, i);
    g.steerTarget = null;
  }

  void pick(GameEngine g, [int i = 0]) {
    g.chooseUpgrade(g.choices[i].id);
    quiet(g, 3, until: () => g.choices.isNotEmpty || g.fork == null);
  }

  test('the street stands still at the fork for as long as it takes', () async {
    final g = await at([Road.tower, Road.den]);
    final far = g.elapsed, scroll = g.mapScroll;
    // the picture of the fork lies where its two places are drawn
    for (var i = 0; i < 2; i++) {
      expect(
        (g.forkPlace(i) - g.forkSpot(i)).distance,
        lessThan(PixelStage.cell * 1.5),
      );
    }
    quiet(g, 20);
    expect(g.fork!.stage, ForkStage.wait);
    expect(g.elapsed, far);
    expect(g.mapScroll, scroll);
    expect(g.enemies, isEmpty);
  });

  test('a cat that already stands there has not chosen yet', () async {
    final g = await house(3)
      ..startDisassembled();
    g.openFork([Road.tower, Road.den]);
    quiet(
      g,
      4,
      until: () {
        g.steerTarget = g.forkSpot(1);
        return g.fork?.stage == ForkStage.wait;
      },
    );
    quiet(g, .8);
    expect(g.fork!.stage, ForkStage.wait);
    quiet(g, 1.2);
    expect(g.fork!.taken, 1);
  });

  test('캣타워 gives two hearts, then the street goes on', () async {
    final g = await at([Road.tower, Road.den]);
    g.hp = g.maxHp * .3;
    enter(g, 0);
    expect(g.hp, closeTo(g.maxHp * .7, 1));
    quiet(g, 3, until: () => g.fork == null);
    expect(g.fork, isNull);
    // the fork has gone by under the cat
    expect(g.forkPlace(0).dy, greaterThan(g.screenRect.bottom + 60));
    final before = g.elapsed;
    quiet(g, 1);
    expect(g.elapsed, greaterThan(before));
  });

  test('수상한 상자 costs a heart and gives a part with both changes', () async {
    final g = await at([Road.den, Road.box]);
    enter(g, 1);
    expect(g.hp, closeTo(g.maxHp * .8, 1));
    expect(g.choices, hasLength(3));
    expect(g.rerollChoices, returnsNormally);
    final cards = [for (final c in g.choices) RunCard.of(c.id)];
    expect(cards, everyElement(isA<RareCard>()));
    final card = cards.first as RareCard;
    pick(g);
    final part = g.deck!.parts.firstWhere((p) => p.travel == card.kind);
    expect(part.mods, hasLength(RunPart.slots));
    expect(part.mods.toSet(), hasLength(RunPart.slots));
    expect(g.handKind, HandKind.plain);
  });

  test('골목 상인 sells as long as there is kibble', () async {
    final g = await at([Road.shop, Road.den]);
    g.deck!.kibble = 75;
    enter(g, 0);
    expect(g.handKind, HandKind.shop);
    expect(g.choices, hasLength(3));
    final part = g.choices.first;
    expect(g.priceOf(part.id), 40);
    g.chooseUpgrade(part.id);
    expect(g.deck!.kibble, 35);
    expect(g.deck!.parts, hasLength(3));
    quiet(g, 4, until: () => g.choices.isNotEmpty);
    expect(g.choices.map((c) => c.id), isNot(contains(part.id)));
    final change = g.choices.first;
    g.chooseUpgrade(change.id);
    expect(g.deck!.kibble, 5);
    // nothing left to buy: the stall closes by itself
    quiet(g, 6, until: () => g.fork == null);
    expect(g.choices, isEmpty);
    expect(g.stall, isNull);
    expect(g.fork, isNull);
  });

  test('what is too dear stays on the stall, and one may just leave', () async {
    final g = await at([Road.shop, Road.den]);
    g.deck!.kibble = 25;
    enter(g, 0);
    final dear = g.choices.first;
    g.chooseUpgrade(dear.id);
    expect(g.deck!.kibble, 25);
    expect(g.choices, hasLength(3));
    g.leaveStall();
    quiet(g, 4, until: () => g.fork == null);
    expect(g.fork, isNull);
  });

  test('도둑 소굴: thieves only, triple kibble, and the loot comes back', () async {
    final g = await at([Road.den, Road.tower]);
    final lost = g.keeps[1]..state = KeepState.stolen;
    enter(g, 0);
    expect(g.denPays, isTrue);
    final met = <FoeJob>{};
    var back = false, waves = 0;
    g.developerInvincible = true;
    for (var t = 0.0; t < 40 && g.denPays; t += .025) {
      g.shots.clear();
      if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.first.id);
      for (final e in g.enemies) {
        met.add(e.job!);
        if (identical(e.prey, lost) && lost.state == KeepState.carried) {
          back = true;
        }
        if (e.age > 5) e.hp = 0;
      }
      waves = g.playedWaves.where((w) => w.startsWith('도둑 소굴')).length;
      g.update(.025);
    }
    expect(met, {FoeJob.thief, FoeJob.dust});
    expect(back, isTrue);
    expect(waves, 2);
    expect(g.denPays, isFalse);
  });

  test('고철 더미 gives a part and calls a chief', () async {
    final g = await at([Road.scrap, Road.tower]);
    enter(g, 0);
    expect([
      for (final c in g.choices) RunCard.of(c.id),
    ], everyElement(isA<JoinCard>()));
    pick(g);
    expect(g.deck!.parts, hasLength(3));
    var chief = false;
    for (var t = 0.0; t < 20 && !chief; t += .025) {
      if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.first.id);
      g.update(.025);
      chief = g.enemies.any((e) => e.job == FoeJob.chief);
    }
    expect(chief, isTrue);
  });

  test('병아리 둥지 brings a chick along and makes them all stronger', () async {
    final g = await house(3);
    final nest = GameEngine(
      shipIndex: 0,
      stageIndex: 3,
      aircraft: g.aircraft,
      armament: g.armament,
      armamentLevel: 0,
      attackLevel: 0,
      hullLevel: 0,
      magnetLevel: 0,
      equipmentIndex: -1,
      chickRoster: const [ChickLoadout(0), ChickLoadout(1)],
      seed: 4,
    )..viewportHeight = 760;
    nest.startDisassembled();
    nest.openFork([Road.nest, Road.tower]);
    quiet(nest, 4, until: () => nest.fork?.stage == ForkStage.wait);
    final before = nest.squad.tail.length;
    enter(nest, 0);
    expect(nest.squad.tail, hasLength(before + 1));
    expect(nest.squad.trained, 1);
  });

  test('two forks to a flight, never the same road twice on one', () async {
    for (final (stage, night) in const [(0, false), (4, true), (9, false)]) {
      final g = await house(stage, night: night, seed: 5)
        ..startDisassembled()
        ..developerInvincible = true;
      final met = <List<Road>>[], when = <double>[];
      RoadFork? last;
      for (var t = 0.0; t < 500 && !g.finished; t += 1 / 30) {
        if (g.choices.isNotEmpty) {
          g.handKind == HandKind.shop
              ? g.leaveStall()
              : g.chooseUpgrade(g.choices.first.id);
        }
        final f = g.fork;
        if (f != null && !identical(f, last)) {
          last = f;
          met.add(f.roads);
          when.add(g.elapsed);
          expect(g.boss, isNull);
        }
        g.steerTarget = f?.stage == ForkStage.wait
            ? g.forkSpot(met.length % 2)
            : g.screenToField(const Offset(210, 540));
        for (final e in g.enemies) {
          if (e.age > 4) e.hp = 0;
        }
        g.update(1 / 30);
      }
      expect(met, hasLength(2), reason: 'house $stage, at $when');
      for (final two in met) {
        expect(two.toSet(), hasLength(2));
      }
    }
  });

  for (final (n, night, roads) in const [
    (0, false, [Road.tower, Road.box]),
    (1, false, [Road.shop, Road.scrap]),
    (2, true, [Road.nest, Road.den]),
  ]) {
    for (final height in [
      779.0,
      if (n == 1) ...const [639.0, 800.0],
    ]) {
      testWidgets('on the screen: ${roads.first.title} $height', (t) async {
        t.view.physicalSize = Size(360, height);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({});
        late Profile p;
        late GameEngine g;
        await t.runAsync(() async {
          await (FontLoader(
            'Mulmaru',
          )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
          p = await Profile.load();
          await RasterAssets.load();
          await GameArt.loadBattle();
          await FlightSceneArt.ensureHouse(n == 2 ? 14 : 3);
          g = await house(n == 2 ? 14 : 3, night: night);
        });
        p
          ..onboarded = true
          ..soundEnabled = false
          ..updateControls(const ControlPreferences(followTouch: true));
        g
          ..startDisassembled()
          ..developerInvincible = true;
        g.deck!
          ..parts.addAll([RunPart(RunKind.yarn), RunPart(RunKind.paw)])
          ..servedWave = 0
          ..hands = 3
          ..kibble = 45;
        final app = ShootingstarApp(
          profile: p,
        ).build(t.element(find.byType(View).first)) as MaterialApp;
        await t.pumpWidget(
          RepaintBoundary(
            key: const Key('shot'),
            child: MaterialApp(
              theme: app.theme,
              debugShowCheckedModeBanner: false,
              home: BattleScreen(profile: p, engineFactory: () => g),
            ),
          ),
        );
        Future<void> frames(int n) async {
          for (var i = 0; i < n; i++) {
            await t.pump(const Duration(milliseconds: 16));
          }
        }

        Future<void> shot(String name) async {
          expect(t.takeException(), isNull, reason: name);
          if (shots == null) return;
          await t.runAsync(() async {
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await t.pump();
          await t.runAsync(() async {
            final image = await t
                .firstRenderObject<RenderRepaintBoundary>(
                  find.byKey(const Key('shot')),
                )
                .toImage(pixelRatio: 1.5);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$shots/fork$n-${height.round()}-$name.png')
                .writeAsBytesSync(png!.buffer.asUint8List());
          });
        }

        await frames(4);
        final field = t.getRect(find.byKey(const Key('battle-touch-field')));
        final hand = await t.startGesture(
          field.topCenter + Offset(0, field.height * .74),
        );
        await frames(10);
        g.enemies.clear();
        g.openFork(roads);
        await frames(45);
        await shot('1dash');
        await frames(150);
        expect(g.fork!.stage, ForkStage.wait);
        for (var i = 0; i < 2; i++) {
          final box = t.getRect(find.byKey(ValueKey('fork-sign-$i')));
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(360));
        }
        expect(find.byKey(const Key('fork-hint')), findsOneWidget);
        await shot('2wait');
        // a finger that lifts and touches a place is a pounce into the road
        await hand.up();
        await frames(6);
        final side = n == 0 || height == 639 ? 1 : 0;
        final spot = (g.forkSpot(side) - g.camera) * (360 / 420);
        final again = await t.startGesture(field.topLeft + spot);
        await frames(14);
        await shot('3over');
        for (var i = 0; i < 60 && g.fork!.taken == null; i++) {
          await frames(1);
        }
        expect(g.fork!.taken, side);
        await frames(3);
        await shot('4in');
        await again.up();
        await frames(60);
        await shot('5got');
        if (g.choices.isNotEmpty) {
          expect(find.byType(CardBox), findsOneWidget);
          await t.tap(find.byKey(Key('upgrade-${g.choices.last.id}')));
          await frames(30);
          await shot('6look');
        }
        await t.pumpWidget(const SizedBox());
        p.dispose();
      });
    }
  }
}
