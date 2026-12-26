import 'dart:io';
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
import 'package:shootingstar/ui/battle.dart';

import 'foes_test.dart' show bring, house, kept, quiet;

/// Lift the finger and the cat crouches; touch another spot and it pounces
/// (docs/REBUILD_DESIGN.md, chapter 4).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);
  final shots = Platform.environment['PIXEL_SHOTS'];

  test('two pounces, three at night, one more every four seconds', () async {
    final g = await house(1);
    quiet(g, .1);
    expect(g.pounceMax, 2);
    expect(g.pounceTo(g.position + const Offset(20, 0)), isFalse);
    expect(g.pounces, 2, reason: 'a nudge is not a pounce');
    final start = g.position;
    expect(g.pounceTo(start - const Offset(0, 600)), isTrue);
    quiet(g, .3);
    expect(g.pouncing, isFalse);
    expect(start.dy - g.position.dy, closeTo(CatPounce.reach, 1));
    expect(g.pounceTo(g.position + const Offset(0, 200)), isTrue);
    quiet(g, .2);
    expect(g.pounceTo(g.position + const Offset(100, 0)), isFalse);
    quiet(g, 4);
    expect(g.pounces, inInclusiveRange(1, 1.99));
    expect((await house(1, night: true)).pounceMax, 3);
  });

  test('the clock: a short crouch, then time runs on', () async {
    final g = await house(1);
    var real = 0.0;
    while (g.catClock(.02, held: false) < 1) {
      expect(g.crouching || g.crouch == 0, isTrue);
      real += .02;
    }
    expect(real, closeTo(.8, .05));
    expect(g.catClock(.02, held: false), 1);
    expect(g.crouching, isFalse);
    // patience comes back while flying
    for (var i = 0; i < 200; i++) {
      expect(g.catClock(.02, held: true), 1);
    }
    expect(g.crouch, 1);
    real = 0;
    while (g.catClock(.02, held: false, long: true) < 1) {
      real += .02;
    }
    expect(real, closeTo(2, .05));
    for (var i = 0; i < 500; i++) {
      expect(g.catClock(.02, held: false, waiting: true), CatPounce.waitPace);
    }
  });

  test('nothing hurts on the way, and shots are not swallowed', () async {
    final g = await house(1);
    quiet(g, .1);
    final hp = g.hp;
    for (var i = 1; i < 6; i++) {
      g.danger(g.position - Offset(0, i * 40), 1.57, 1);
    }
    bring(g, FoeJob.sprayer, g.position.dx - g.screenOrigin.dx)
      ..position = g.position - const Offset(0, 130)
      ..step = 1
      ..act = 99;
    expect(g.pounceTo(g.position - const Offset(0, 260)), isTrue);
    quiet(g, .2);
    expect(g.hp, hp);
    expect(g.shots.where((s) => s.hostile), hasLength(5));
  });

  test('one bite for a thief, and what it carried is back in reach', () async {
    final g = await house(0);
    quiet(g, .1);
    final loot = g.keeps[1]..state = KeepState.carried;
    final e = bring(g, FoeJob.thief, 210)
      ..position = g.position - const Offset(0, 180)
      ..step = 2
      ..prey = loot;
    loot.position = e.position + const Offset(0, 46);
    // the finger is a little off; the cat knows what is meant
    final near = e.position + const Offset(30, 30);
    expect(g.pounceTo(near + const Offset(90, 0), touched: near), isTrue);
    quiet(g, 1, until: () => loot.state == KeepState.home);
    expect(e.hp, lessThanOrEqualTo(0));
    expect(g.keepsCaught, 1);
  });

  test('a robot falls over: no guard for three seconds', () async {
    final g = await house(2);
    quiet(g, .1);
    final e = bring(g, FoeJob.robot, 210)
      ..position = g.position - const Offset(0, 200)
      ..step = 1
      ..act = 99;
    expect(g.robotGuards(e), isTrue);
    g.pounceTo(e.position);
    quiet(g, .3);
    expect(e.hp, lessThan(e.maxHp));
    g.position = e.position + const Offset(0, 200);
    expect(g.robotGuards(e), isFalse);
    quiet(g, 3.2);
    expect(e.stun, lessThanOrEqualTo(0));
  });

  test('a pounce across the mending cable cuts it', () async {
    final g = await house(8);
    quiet(g, .1);
    final sick = bring(g, FoeJob.robot, 330)
      ..position = g.position + const Offset(150, -130);
    final fixer = bring(g, FoeJob.fixer, 60)
      ..position = g.position + const Offset(-150, -130)
      ..partner = sick
      ..act = 0;
    g.pounceTo(g.position - const Offset(0, 250));
    quiet(g, .15);
    expect(fixer.act, greaterThan(2));
  });

  Future<void> shot(WidgetTester t, String name) async {
    if (shots == null) return;
    await t.runAsync(() async {
      final box = t.firstRenderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shot')),
      );
      final image = await box.toImage(pixelRatio: 1.5);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  for (final follow in [true, false]) {
    testWidgets('by finger, ${follow ? 'following' : 'dragging'}', (t) async {
      t.view.physicalSize = const Size(360, 779);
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
        await FlightSceneArt.ensureHouse(2);
        g = await house(2, night: !follow);
      });
      p
        ..onboarded = true
        ..soundEnabled = false
        ..updateControls(ControlPreferences(followTouch: follow));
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
      Future<void> frames(int n) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 16));
        }
      }

      await frames(4);
      // before the first touch the flight waits, however long it takes
      final idle = g.elapsed;
      await frames(120);
      expect(g.elapsed - idle, lessThan(.12));
      expect(g.crouching, isFalse);

      final field = t.getRect(find.byKey(const Key('battle-touch-field')));
      final hand = await t.startGesture(field.center + const Offset(0, 170));
      await frames(30);
      expect(g.pouncesMade, 0, reason: 'the first touch only flies');
      await hand.up();
      await frames(6);
      expect(g.crouching, isTrue);
      g.enemies.clear();
      for (final (job, x, y) in const [
        (FoeJob.dust, 150.0, 420.0),
        (FoeJob.robot, 200.0, 390.0),
        (FoeJob.spinner, 330.0, 200.0),
      ]) {
        g.enemies.add(
          g.hire(job, x)
            ..position = g.screenOrigin + Offset(x, y)
            ..step = 1
            ..act = 99,
        );
      }
      g.yarns.add(
        YarnBall(g.screenOrigin + const Offset(120, 520), const Offset(0, 10)),
      );
      await frames(1);
      await shot(t, 'crouch-$follow');
      // the finger goes for the robot itself
      final robot = g.enemies[1].position;
      final at = field.topLeft + (robot - g.camera) * (field.width / 420);
      final other = await t.startGesture(at);
      if (!follow) {
        expect(g.pouncesMade, 0);
        await other.up();
      }
      await frames(1);
      expect(g.pouncesMade, 1);
      expect(g.pouncing, isTrue);
      await frames(5);
      await shot(t, 'pounce-$follow');
      await frames(12);
      expect(g.enemies.where((e) => e.stun > 0), isNotEmpty);
      if (follow) await other.up();
      // the crouch runs out and the flight goes on by itself
      await frames(140);
      final free = g.elapsed;
      await frames(30);
      expect(g.elapsed - free, greaterThan(.3));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });
  }
}
