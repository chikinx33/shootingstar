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

/// A house with a full gauge and [ship]'s robot ready to come together.
Future<GameEngine> full(int ship, {bool night = false}) async {
  final g = await house(2, ship: ship, night: night);
  quiet(g, .1);
  g.developerPrepare(scene: 0, ultimateReady: true);
  return g;
}

/// Plays the scene out, up to the stomp.
void land(GameEngine g) {
  for (var i = 0; i < 400 && g.titanScene != null; i++) {
    g.update(.01);
  }
  expect(g.titanUp, isTrue);
}

/// The grand merge (docs/REBUILD_DESIGN.md, 6.5).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);
  final shots = Platform.environment['PIXEL_SHOTS'];
  final only = Platform.environment['TITAN_ONLY'];

  test('the gauge fills with deeds, and only slowly without them', () async {
    final g = await house(2);
    quiet(g, 20);
    final idle = g.ultimateCharge;
    expect(idle, closeTo(20 * 100 / CommonUltimate.idleSeconds, 1));
    // a thing caught
    g.keeps[1]
      ..state = KeepState.falling
      ..position = g.position - const Offset(0, 60);
    quiet(g, 1);
    expect(g.keepsCaught, 1);
    expect(g.ultimateCharge, greaterThan(idle + CommonUltimate.keepWorth));
    // a yarn ball batted back and a foe bitten in one pounce
    final before = g.ultimateCharge;
    g.yarns.add(YarnBall(g.position - const Offset(0, 90), const Offset(0, 1)));
    bring(g, FoeJob.dust, 210)
      ..position = g.position - const Offset(0, 170)
      ..hp = 10
      ..maxHp = 10;
    expect(g.pounceTo(g.position - const Offset(0, 200)), isTrue);
    quiet(g, .1);
    expect(g.chargeMotes, isNotEmpty, reason: 'it flies there first');
    quiet(g, .6);
    expect(
      g.ultimateCharge - before,
      greaterThan(CommonUltimate.swatWorth + CommonUltimate.biteWorth),
    );
  });

  test('the field stands still while the pieces come together', () async {
    final g = await full(0);
    final foe = bring(g, FoeJob.robot, 300, 200);
    final shot = Shot(
      g.position - const Offset(0, 200),
      const Offset(0, 200),
      9,
      4,
      life: 9,
    );
    g.shots.add(shot);
    final heard = <String>[];
    g.onEvent = heard.add;
    final at = shot.position, time = g.combatTime, there = foe.position;
    expect(g.activateCommonUltimate(), isTrue);
    expect(g.titanScene!.whole, isTrue);
    expect(g.activateCommonUltimate(), isFalse);
    for (var t = 0.0; t < g.titanScene!.length - .1; t += .01) {
      g.update(.01);
    }
    expect((shot.position, foe.position, g.combatTime), (at, there, time));
    expect(heard.where((e) => e == 'titan-lock'), hasLength(4));
    expect(
      heard,
      containsAllInOrder(['titan-rise', 'titan-head', 'titan-leap']),
    );
    land(g);
    expect(heard.last, 'titan-slam');
    expect(g.shots.where((s) => s.hostile), isEmpty);
    expect(g.ultimateRemaining, TitanCat.daySeconds);
  });

  test('later ones snap together, and nights are longer', () async {
    final g = await full(0, night: true);
    g.activateCommonUltimate();
    final first = g.titanScene!.length;
    land(g);
    expect(g.ultimateRemaining, TitanCat.nightSeconds);
    quiet(g, TitanCat.nightSeconds + .5);
    expect(g.titanActive, isFalse);
    g.chargeMotes.addAll([
      for (var i = 0; i < 20; i++) ChargeMote(g.position, 5),
    ]);
    quiet(g, .5);
    expect(g.activateCommonUltimate(), isTrue);
    expect(g.titanScene!.length, lessThan(first / 1.8));
  });

  test('nothing hurts it, and it pounces as often as it likes', () async {
    final g = await full(0);
    g.activateCommonUltimate();
    land(g);
    final hp = g.hp;
    for (var i = 0; i < 6; i++) {
      final side = i.isEven ? 1.0 : -1.0;
      expect(g.pounceTo(g.position + Offset(120 * side, 0)), isTrue);
      for (var k = 0; k < 6; k++) {
        g.shots.add(Shot(g.position, Offset.zero, 50, 4, life: 1));
        g.update(.03);
      }
    }
    expect(g.hp, hp);
    expect(g.ultimateCharge, 0, reason: 'nothing charges while it is out');
  });

  test('its paws find foes by themselves, guard or no guard', () async {
    for (var ship = 0; ship < 3; ship++) {
      kept.clear();
      final g = await full(ship);
      final near = bring(g, FoeJob.robot, 210)
        ..position = g.position - const Offset(0, 200)
        ..step = 1
        ..act = 99;
      final far = bring(g, FoeJob.sprayer, 210)
        ..position = g.position - const Offset(90, 380)
        ..step = 1
        ..act = 99;
      g.activateCommonUltimate();
      land(g);
      final a = near.hp, b = far.hp;
      quiet(g, 1.4);
      expect(near.hp, lessThan(a), reason: 'ship $ship');
      expect(far.hp < b, ship == 1, reason: 'only 왕구름 reaches there');
    }
  });

  test('its time over it stomps once more and is the craft again', () async {
    final g = await full(2);
    g.activateCommonUltimate();
    land(g);
    final heard = <String>[];
    g.onEvent = heard.add;
    quiet(g, TitanCat.daySeconds + .05);
    expect(heard, contains('titan-end'));
    expect(g.titanActive, isFalse);
    expect(g.titanLeave, greaterThan(0));
    quiet(g, .6);
    expect(g.titanLeave, 0);
    expect(g.pounces, g.pounceMax);
    quiet(g, 5);
    expect(g.ultimateCharge, greaterThan(1), reason: 'it charges again');
  });

  for (var ship = 0; ship < 3; ship++) {
    final height = const [779.0, 639.0, 800.0][ship];
    testWidgets('on the screen: ${CommonUltimate.ultimateNames[ship]}', (
      t,
    ) async {
      t.view.physicalSize = Size(360, height);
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
        g = await house(
          stage,
          night: night,
          ship: ship,
          chicks: [ChickLoadout(ship), ChickLoadout(ship + 4)],
        );
      });
      p
        ..onboarded = true
        ..soundEnabled = false
        ..updateControls(const ControlPreferences(followTouch: true));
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
          File('$shots/titan$ship-${'$clock'.padLeft(3, '0')}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      await frames(4);
      final field = t.getRect(find.byKey(const Key('battle-touch-field')));
      final hand = await t.startGesture(field.center + const Offset(20, 170));
      await frames(40);
      void fill() {
        for (final (job, x, y) in const [
          (FoeJob.dust, 90.0, 150.0),
          (FoeJob.dust, 160.0, 230.0),
          (FoeJob.sprayer, 320.0, 170.0),
          (FoeJob.robot, 230.0, 110.0),
          (FoeJob.thief, 60.0, 330.0),
        ]) {
          g.enemies.add(
            g.hire(job, x)
              ..position = g.screenOrigin + Offset(x, y)
              ..step = 1
              ..act = 1.2,
          );
        }
      }

      // the chicks have been freed long ago
      for (final kid in g.squad.roster) {
        g.squad.tail.add(Chick(kid, g.position)..state = ChickState.tail);
      }
      fill();
      g.developerPrepare(scene: 0, ultimateReady: true);
      await frames(6);
      await shot();
      await hand.up();
      await t.tap(find.byKey(const Key('common-ultimate')));
      await frames(1);
      expect(g.titanScene, isNotNull);
      clock = 0;
      // the whole scene in even steps
      final last = (g.titanScene!.length / .016).ceil();
      while (g.titanScene != null && clock < last + 20) {
        await frames(only == null ? 8 : 5);
        await shot();
      }
      expect(g.titanUp, isTrue);
      final again = await t.startGesture(field.center + const Offset(0, 190));
      for (var i = 0; i < 12; i++) {
        await frames(i < 6 ? 5 : 9);
        if (i == 5) fill();
        if (i == 7) await again.moveBy(const Offset(-70, -60));
        await shot();
      }
      expect(g.damageByWeapon['common-ultimate'] ?? 0, greaterThan(0));
      // near the end it blinks, then it comes apart
      for (var i = 0; i < 700 && g.ultimateRemaining > .3; i++) {
        g.choices.clear();
        await frames(1);
      }
      await shot();
      for (var i = 0; i < 40 && g.titanUp; i++) {
        await frames(1);
      }
      for (var i = 0; i < 6; i++) {
        await shot();
        await frames(6);
      }
      expect(g.titanActive, isFalse);
      // deeds fly to the gauge, and the second one snaps together
      g.enemies.clear();
      for (var i = 0; i < 20; i++) {
        g.chargeMotes.add(
          ChargeMote(g.position + Offset(-190 + i * 19, -280), 5)
            ..age = -(i ~/ 4) * .08,
        );
      }
      clock = 1000;
      for (var i = 0; i < 6; i++) {
        await frames(9);
        await shot();
      }
      expect(g.ultimateCharge, 100);
      g.choices.clear();
      await again.up();
      await t.tap(find.byKey(const Key('common-ultimate')));
      await frames(1);
      expect(g.titanScene!.whole, isFalse);
      while (g.titanScene != null && clock < 1300) {
        await frames(8);
        await shot();
      }
      expect(g.titanUp, isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    }, skip: only != null && only != '$ship');
  }
}
