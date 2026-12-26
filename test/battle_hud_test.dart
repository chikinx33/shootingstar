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
import 'package:shootingstar/ui/paw_button.dart';

/// The battlefield fills the phone and everything on it floats. Set
/// PIXEL_SHOTS to a folder to keep pictures.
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

  void meetBoss(GameEngine g) {
    g.elapsed = g.nextBossAt;
    g.enemies.clear();
    g.shots.clear();
  }

  for (final (size, notch) in const [
    (Size(360, 639), 0.0),
    (Size(360, 779), 0.0),
    (Size(360, 800), 36.0),
  ]) {
    testWidgets('the street fills the phone at ${size.height}', (t) async {
      final g = await fly(t, size, notch: notch);
      await pass(t, g, 9);
      final field = t.getRect(find.byKey(const Key('battle-playing-viewport')));
      expect(field, Offset.zero & size);
      final hud = t.getRect(find.byKey(const Key('battle-hud-panel')));
      expect(hud.top, notch, reason: 'below the notch');
      expect(hud.height, lessThan(80));
      final pause = t.getRect(find.byTooltip('일시정지'));
      expect(pause.width, closeTo(48, .01));
      expect(pause.height, closeTo(48, .01));
      expect(pause.top, greaterThanOrEqualTo(notch));
      expect(pause.right, lessThanOrEqualTo(size.width));
      await shot(t, 'street-${size.height.round()}');
      meetBoss(g);
      await pass(t, g, .8);
      expect(g.boss, isNotNull);
      expect(find.byKey(const Key('boss-intro-card')), findsOneWidget);
      await shot(t, 'name-${size.height.round()}');
      await pass(t, g, 1.4);
      expect(find.byKey(const Key('boss-intro-card')), findsNothing);
      expect(find.byKey(const Key('combat-boss')), findsOneWidget);
      g.hp = g.maxHp * .52;
      g.boss!.hp = g.boss!.maxHp * .72;
      await pass(t, g, 1);
      await shot(t, 'boss-${size.height.round()}');
      await t.tap(find.byTooltip('일시정지'), pointer: 9);
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(g.paused, isTrue);
      for (final key in ['pause-battle-statistics', 'pause-return']) {
        final r = t.getRect(find.byKey(Key(key)));
        expect(r.height, greaterThanOrEqualTo(48));
        expect(r.bottom, lessThan(size.height));
      }
      await shot(t, 'pause-${size.height.round()}');
      await t.tap(find.text('계속 비행'));
      await t.pump(const Duration(milliseconds: 100));
      expect(g.paused, isFalse);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('hearts, the paw and the words over the fight', (t) async {
    final g = await fly(t, const Size(360, 779), stage: 12, night: true);
    await pass(t, g, 14);
    String said(String key) =>
        t.getSemantics(find.byKey(Key(key))).label.replaceAll('\n', ' ');
    final handle = t.ensureSemantics();
    g.hp = g.maxHp * .5;
    await t.pump(const Duration(milliseconds: 16));
    expect(said('combat-hp'), contains('${g.hp.ceil()}/${g.maxHp.ceil()}'));
    handle.dispose();
    await shot(t, 'hurt');
    g.hp = 1;
    await pass(t, g, .1);
    await shot(t, 'last');
    g.hp = g.maxHp;
    PawButton paw() => t.widget(find.byType(PawButton));
    expect(paw().ready, isFalse);
    g.developerPrepare(
      scene: 0,
      enemyCount: 0,
      shotCount: 0,
      sparkCount: 0,
      startSeconds: 14,
      ultimateReady: true,
    );
    await pass(t, g, .3);
    expect(paw().ready, isTrue);
    g.pickupNotice = '중간 보스 보급 · 총알·미사일 강화 · 회복';
    g.noticeTime = 1.5;
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'paw');
    await t.tap(find.byType(PawButton), pointer: 9);
    await t.pump(const Duration(milliseconds: 200));
    expect(g.ultimateRemaining, greaterThan(0));
    await pass(t, g, .3);
    await shot(t, 'ultimate');
    await hold(t);
    await pass(t, g, 2);
    meetBoss(g);
    await pass(t, g, 3.2);
    await shot(t, 'boss-night');
    g.bossParts.toList().forEach((e) => e.hp = 0);
    await pass(t, g, .4);
    g.hp = g.maxHp;
    for (var i = 0; i < 160 && !g.resolvingBoss; i++) {
      if (i.isEven) g.boss?.hp = 1;
      g.hp = g.maxHp;
      await pass(t, g, .05);
    }
    expect(g.resolvingBoss, isTrue);
    await pass(t, g, 1);
    await shot(t, 'king');
    await pass(t, g, 2.1);
    await shot(t, 'clear');
    expect(t.takeException(), isNull);
  });
}
