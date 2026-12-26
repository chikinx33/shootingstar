import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/flight_scene_art.dart';
import 'package:shootingstar/art/game_art.dart';
import 'package:shootingstar/art/raster_assets.dart';
import 'package:shootingstar/data/control_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/art/town_art.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/item_slots.dart';
import 'package:shootingstar/ui/ship_hangar.dart';

import 'foes_test.dart' show bring, house, kept, quiet;

/// The three cats pounce with the same finger and make three things of it
/// (docs/REBUILD_DESIGN.md, chapter 7).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);
  final shots = Platform.environment['PIXEL_SHOTS'];

  test('치즈 snaps up the small one and flings it at the next', () async {
    final g = await house(2);
    quiet(g, .1);
    expect(g.catWay, CatWay.fling);
    final near = bring(g, FoeJob.dust, 210)
      ..position = g.position - const Offset(0, 120);
    final robot = bring(g, FoeJob.robot, 330)
      ..position = g.position + const Offset(110, -380)
      ..step = 1
      ..act = 99;
    expect(g.pounceTo(g.position - const Offset(0, 160)), isTrue);
    quiet(g, .15);
    expect(near.hp, lessThanOrEqualTo(0));
    expect(g.flung, hasLength(1));
    expect(robot.hp, robot.maxHp);
    quiet(g, 1, until: () => robot.hp < robot.maxHp);
    expect(robot.hp, lessThan(robot.maxHp), reason: 'guard or no guard');
    expect(robot.stun, greaterThan(.5));
    quiet(g, 1);
    expect(g.flung, isEmpty);
  });

  test('구름 stays put: the paw fetches a thing from far off', () async {
    final g = await house(0, ship: 1);
    quiet(g, .1);
    final loot = g.keeps[1]..state = KeepState.carried;
    final thief = bring(g, FoeJob.thief, 210)
      ..position = g.position + const Offset(60, -330)
      ..step = 2
      ..prey = loot;
    loot.position = thief.position + const Offset(0, 46);
    expect(g.fetchable, [thief.position]);
    final start = g.position, finger = thief.position;
    g.steerTarget = finger;
    expect(g.pounceTo(finger, touched: finger), isTrue);
    expect(g.pouncing, isTrue);
    quiet(g, .5);
    expect(thief.hp, lessThanOrEqualTo(0));
    expect(g.keepsCaught, 1);
    expect(loot.state, KeepState.home);
    expect(g.longPaw, isNull);
    expect((g.position - start).distance, lessThan(1), reason: 'it stays');
    // it follows again, and is under the finger once that has moved enough
    g.steerTarget = finger - const Offset(60, 0);
    quiet(g, .4);
    expect((g.position - start).distance, inInclusiveRange(20, 150));
    for (var i = 0; i < 12; i++) {
      g.steerTarget = finger + Offset(0, i.isEven ? 0 : 60);
      quiet(g, .1);
    }
    g.steerTarget = finger + const Offset(0, 60);
    quiet(g, .4);
    expect((g.position - g.steerTarget!).distance, lessThan(3));
  });

  test('구름 still hops where there is nothing to touch', () async {
    final g = await house(0, ship: 1);
    quiet(g, .1);
    final start = g.position;
    final to = start - const Offset(0, 600);
    expect(g.pounceTo(to, touched: to), isTrue);
    expect(g.longPaw, isNull);
    quiet(g, .3);
    expect((start - g.position).distance, closeTo(CatPounce.reach, 1));
  });

  test('까미 leaves a shadow: they aim at it, it eats, it bursts', () async {
    final g = await house(2, ship: 2);
    quiet(g, .1);
    final start = g.position;
    final e = bring(g, FoeJob.sprayer, 330)
      ..position = start + const Offset(40, -150)
      ..step = 1
      ..act = 99;
    expect(g.pounceTo(start + const Offset(-170, 0)), isTrue);
    quiet(g, .2);
    expect(g.lure, start);
    expect(g.shade, isNotNull);
    g.shots.removeWhere((s) => s.hostile);
    final hp = g.hp;
    for (var i = 0; i < 4; i++) {
      final at = start + Offset(40.0 - i * 20, -140);
      g.danger(at, math.atan2(start.dy - at.dy, start.dx - at.dx), 260);
    }
    quiet(g, 1.2);
    expect(g.shade!.eaten, 4);
    expect(g.shots.where((s) => s.hostile), isEmpty);
    e
      ..homeX = start.dx - g.screenOrigin.dx
      ..position = start + const Offset(0, -80);
    final before = e.hp;
    quiet(g, 2.5, until: () => g.shade == null);
    expect(g.shade, isNull);
    expect(e.hp, lessThan(before));
    expect(g.hp, hp);
    expect(g.lure, g.position);
  });

  test('a yarn ball that finds the shadow is batted back', () async {
    final g = await house(2, ship: 2);
    quiet(g, .1);
    final start = g.position;
    g.pounceTo(start + const Offset(-170, 0));
    quiet(g, .2);
    g.yarns.add(YarnBall(start - const Offset(0, 90), const Offset(0, 200)));
    quiet(g, 1, until: () => g.yarnsReturned > 0);
    expect(g.yarnsReturned, 1);
  });

  for (var ship = 0; ship < 3; ship++) {
    testWidgets('on the screen: ${CatWay.values[ship].name}', (t) async {
      t.view.physicalSize = const Size(360, 779);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      late Profile p;
      late GameEngine g;
      final stage = const [2, 3, 5][ship], night = ship == 2;
      await t.runAsync(() async {
        await (FontLoader(
          'Mulmaru',
        )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
        p = await Profile.load();
        await RasterAssets.load();
        await GameArt.loadBattle();
        await FlightSceneArt.ensureHouse(stage);
        g = await house(stage, night: night, ship: ship);
      });
      p
        ..onboarded = true
        ..soundEnabled = false
        ..updateControls(const ControlPreferences(followTouch: true));
      g.developerInvincible = true;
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
      var clock = 0;
      Future<void> frames(int n) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 16));
          clock++;
        }
      }

      Future<void> shot() async {
        if (shots == null) return;
        await t.runAsync(() async {
          final box = t.firstRenderObject<RenderRepaintBoundary>(
            find.byKey(const Key('shot')),
          );
          final image = await box.toImage(pixelRatio: 1.5);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/way$ship-${'$clock'.padLeft(3, '0')}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      await frames(4);
      final field = t.getRect(find.byKey(const Key('battle-touch-field')));
      final hand = await t.startGesture(field.center + const Offset(0, 170));
      await frames(30);
      await hand.up();
      g.enemies.clear();
      final cat = g.position - g.screenOrigin;
      Foe put(FoeJob job, Offset at) {
        final e = g.hire(job, at.dx)
          ..position = g.screenOrigin + at
          ..step = 1
          ..act = 1.2;
        e.hp = e.maxHp = 900;
        g.enemies.add(e);
        return e;
      }

      final Offset aim;
      if (ship == 0) {
        aim = put(FoeJob.dust, cat + const Offset(-70, -200)).position;
        put(FoeJob.robot, const Offset(300, 170)).act = 99;
      } else if (ship == 1) {
        final loot = g.keeps[2]..state = KeepState.carried;
        final thief = put(FoeJob.thief, cat + const Offset(110, -330))
          ..step = 2
          ..prey = loot;
        loot.position = thief.position + const Offset(0, 46);
        put(FoeJob.sprayer, const Offset(110, 210));
        aim = thief.position;
      } else {
        put(FoeJob.sprayer, const Offset(300, 200)).act = .3;
        put(FoeJob.sprayer, const Offset(110, 230)).act = .5;
        put(FoeJob.spinner, const Offset(220, 120)).act = .6;
        aim = g.position + const Offset(-130, -70);
      }
      await frames(6);
      expect(g.crouching, isTrue);
      clock = 0;
      await shot();
      final at = field.topLeft + (aim - g.camera) * (field.width / 420);
      final other = await t.startGesture(at);
      await frames(1);
      expect(g.pouncesMade, 1);
      for (final n
          in ship == 2
              ? [9, 30, 40, 50, 50, 8]
              : const [2, 2, 3, 4, 3, 3, 4, 8]) {
        await frames(n);
        await shot();
      }
      switch (ship) {
        case 0:
          expect(g.enemies.any((e) => e.hp < e.maxHp), isTrue);
        case 1:
          expect(g.keepsCaught, 1);
      }
      await other.up();
      await frames(2);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });
  }

  for (final height in const [639.0, 720.0, 779.0, 800.0]) {
    testWidgets('each cat shows its pounce where it is picked $height', (
      t,
    ) async {
      t.view.physicalSize = Size(360, height);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      late Profile p;
      await t.runAsync(() async {
        await (FontLoader(
          'Mulmaru',
        )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
        p = await Profile.load();
        await RasterAssets.load();
        await GameArt.loadBattle();
        for (final n in const ['cheese', 'gureum', 'kami']) {
          await TownArt.fetch('cats_v11/${n}_side');
        }
      });
      final app = ShootingstarApp(
        profile: p,
      ).build(t.element(find.byType(View).first)) as MaterialApp;
      await t.pumpWidget(
        RepaintBoundary(
          key: const Key('shot'),
          child: MaterialApp(
            theme: app.theme,
            debugShowCheckedModeBanner: false,
            home: ShipHangar(profile: p),
          ),
        ),
      );
      for (var ship = 0; ship < 3; ship++) {
        await t.tap(find.byType(GameItemSlot).at(ship));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byKey(ValueKey('ship-pounce-$ship')), findsOneWidget);
        expect(find.text(CatWay.values[ship].title), findsOneWidget);
        if (shots != null) {
          await t.runAsync(() async {
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
        }
        await t.pump(Duration(milliseconds: const [700, 460, 1050][ship]));
        if (shots != null) {
          await t.runAsync(() async {
            final image = await t
                .firstRenderObject<RenderRepaintBoundary>(
                  find.byKey(const Key('shot')),
                )
                .toImage(pixelRatio: 1.5);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$shots/pick$ship-${height.round()}.png')
                .writeAsBytesSync(png!.buffer.asUint8List());
          });
        }
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });
  }
}
