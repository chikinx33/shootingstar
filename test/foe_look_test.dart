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
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';

/// Every foe, stolen thing and boss on the real screen. Set PIXEL_SHOTS to a
/// folder to keep pictures.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shots = Platform.environment['PIXEL_SHOTS'];

  setUpAll(() async {
    await (FontLoader(
      'Mulmaru',
    )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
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

  /// A resting finger: without one the flight runs in slow motion.
  var finger = 20;
  Future<void> hold(WidgetTester t) async {
    final at = t.getRect(find.byKey(const Key('battle-touch-field')));
    await t.startGesture(at.center + const Offset(0, 180), pointer: finger++);
    await t.pump(const Duration(milliseconds: 16));
  }

  Future<GameEngine> fly(
    WidgetTester t,
    Size size, {
    int stage = 0,
    bool night = false,
    double notch = 0,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.padding = FakeViewPadding(top: notch);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    late Profile p;
    await t.runAsync(() async {
      p = await Profile.load();
      await RasterAssets.load();
      await GameArt.loadBattle();
      await FlightSceneArt.ensureHouse(stage);
    });
    p.onboarded = true;
    p.soundEnabled = false;
    addTearDown(p.dispose);
    final g = GameEngine(
      stageIndex: stage,
      shipIndex: 0,
      aircraft: p.aircraftAssembly,
      supportLevels: p.aircraftSupportLevels,
      attackLevel: 0,
      hullLevel: 0,
      magnetLevel: p.magnetLevel,
      equipmentIndex: -1,
      armament: p.moduleLoadout.signature,
      armamentLevel: p.moduleLoadout.airframeLevel - 1,
      challenge: night,
      seed: 31,
    );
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
    await t.pump(const Duration(milliseconds: 32));
    addTearDown(() => t.pumpWidget(const SizedBox()));
    await hold(t);
    return g;
  }

  /// Flies on without cards and without dying.
  Future<void> pass(WidgetTester t, GameEngine g, double seconds) async {
    for (var s = 0.0; s < seconds; s += .05) {
      if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.first.id);
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  /// Puts [cast] on a still field, each at its own spot and part of its errand.
  void pose(GameEngine g, List<(FoeJob, double, double, int)> cast) {
    g.enemies.clear();
    for (final (job, x, y, step) in cast) {
      g.enemies.add(
        g.hire(job, x)
          ..position = g.screenOrigin + Offset(x, y)
          ..step = step
          ..age = 2
          ..act = 1.3,
      );
    }
  }

  testWidgets('the whole crew on one screen', (t) async {
    final g = await fly(t, const Size(360, 779), stage: 9);
    g.developerInvincible = true;
    await pass(t, g, .4);
    pose(g, const [
      (FoeJob.sprayer, 60, 170, 1),
      (FoeJob.spinner, 150, 170, 1),
      (FoeJob.clipper, 240, 96, 2),
      (FoeJob.alarm, 340, 200, 1),
      (FoeJob.washer, 90, 330, 1),
      (FoeJob.robot, 220, 320, 1),
      (FoeJob.robot, 330, 330, 2),
      (FoeJob.dryer, 384, 440, 2),
      (FoeJob.fixer, 300, 230, 1),
      (FoeJob.iron, 70, 560, 2),
      (FoeJob.dust, 200, 440, 0),
      (FoeJob.laundry, 108, 60, 1),
      (FoeJob.laundry, 160, 60, 1),
    ]);
    g.enemies.last.position += const Offset(0, 180);
    g.enemies[7].blow = const Offset(-100, 0);
    final thief = g.hire(FoeJob.thief, 240)
      ..position = g.screenOrigin + const Offset(250, 470)
      ..step = 2
      ..prey = g.keeps[2];
    g.keeps[2].state = KeepState.carried;
    g.enemies.add(thief);
    g.keeps[0]
      ..state = KeepState.falling
      ..position = g.position + const Offset(-90, -150);
    g.yarns
      ..add(YarnBall(g.position + const Offset(60, -170), const Offset(0, 80)))
      ..add(
        YarnBall(g.position + const Offset(-40, -210), const Offset(40, -400))
          ..back = true,
      );
    g.danger(g.screenOrigin + const Offset(150, 230), 1.4, 120);
    g.danger(g.screenOrigin + const Offset(190, 260), 1.6, 120, big: true);
    await pass(t, g, .3);
    await shot(t, 'crew');
    expect(t.takeException(), isNull);
  });

  testWidgets('a night of shapes and eyes', (t) async {
    final g = await fly(t, const Size(360, 639), stage: 9, night: true);
    g.developerInvincible = true;
    await pass(t, g, 13);
    expect(g.enemies.where((e) => e.job != null), isNotEmpty);
    await shot(t, 'night');
    expect(t.takeException(), isNull);
  });

  testWidgets('a boss wearing what was stolen', (t) async {
    for (final (stage, name) in const [(0, 'worn0'), (1, 'worn1')]) {
      final g = await fly(t, const Size(360, 779), stage: stage);
      g.developerInvincible = true;
      await pass(t, g, .2);
      for (final k in g.keeps) {
        k.state = KeepState.stolen;
      }
      g.elapsed = g.nextBossAt;
      await pass(t, g, 5.6);
      expect(g.wornKeeps, isNotEmpty);
      await shot(t, name);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an ordinary flight', (t) async {
    final g = await fly(t, const Size(360, 779), stage: 7);
    g.developerInvincible = true;
    g.xpNeeded = 1e9;
    for (var i = 0; i < 4; i++) {
      await pass(t, g, i == 0 ? 20 : 11);
      await shot(t, 'minute$i');
    }
    expect(t.takeException(), isNull);
  });
}
