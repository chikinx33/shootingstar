import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/flight_scene_art.dart';
import 'package:shootingstar/art/game_art.dart';
import 'package:shootingstar/art/pixel_stage.dart';
import 'package:shootingstar/art/raster_assets.dart';
import 'package:shootingstar/data/houses.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/battle_painter.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/ui/battle_hud.dart';
import 'package:shootingstar/ui/campaign_selector.dart';
import 'package:shootingstar/ui/dot_hud.dart';
import 'package:shootingstar/ui/house_tree.dart';
import 'package:shootingstar/ui/launch_assembly.dart';

/// v14: the first house (1-1) is fought on a real 135-dot-wide screen.
/// Set PIXEL_SHOTS to a folder to keep the rendered frames.
Future<GameEngine> run({bool night = false, int stage = 0}) async {
  SharedPreferences.setMockInitialValues({});
  final p = await Profile.load();
  return GameEngine(
    stageIndex: stage,
    shipIndex: p.selectedShip,
    aircraft: p.aircraftAssembly,
    supportLevels: p.aircraftSupportLevels,
    attackLevel: 0,
    hullLevel: 0,
    magnetLevel: p.magnetLevel,
    equipmentIndex: -1,
    armament: p.moduleLoadout.signature,
    armamentLevel: p.moduleLoadout.airframeLevel - 1,
    challenge: night,
    chickRoster: const [ChickLoadout(0), ChickLoadout(3)],
    seed: 31,
  )..viewportHeight = 900;
}

const size = Size(810, 810 / 420 * 900); // six pixels a dot

Future<ui.Image> frame(GameEngine g, {String? keep}) async {
  final recorder = ui.PictureRecorder();
  BattlePainter(g).paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final folder = Platform.environment['PIXEL_SHOTS'];
  if (keep != null && folder != null) {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$keep.png').writeAsBytesSync(png!.buffer.asUint8List());
  }
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> art() async {
    await RasterAssets.load();
    await GameArt.loadBattle();
    await FlightSceneArt.ensureHouse(0);
    expect(PixelStage.ready, isTrue);
  }

  void step(GameEngine g, double seconds) {
    for (var t = 0.0; t < seconds; t += 1 / 60) {
      g.hp = g.maxHp;
      if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.first.id);
      g.update(1 / 60);
    }
  }

  test(
    'only the first house moved to dots; its night is the hard run',
    () async {
      expect(drawnInDots(0), isTrue);
      expect(drawnInDots(1), isFalse);
      final day = await run(), night = await run(night: true);
      expect((day.pixelStage, day.nightStage), (true, false));
      expect((night.pixelStage, night.nightStage), (true, true));
      expect((await run(stage: 1, night: true)).nightStage, isFalse);
    },
  );

  test('guarding 1-1 by day opens its night', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Profile.load();
    int fly({required bool night, required String id}) => p.completeRun(
      victory: true,
      stageIndex: 0,
      kills: 80,
      level: 5,
      seconds: 200,
      training: false,
      runId: id,
      challenge: night,
      bossesDefeated: 1,
    );
    expect(p.nightOpen(0), isFalse);
    p.selectStage(0, night: true);
    expect(p.nightSortie, isFalse);
    expect(fly(night: true, id: 'early'), 0);
    fly(night: false, id: 'day');
    expect(p.nightOpen(0), isTrue);
    expect(p.nightOpen(1), isFalse, reason: '1-2 is not drawn in dots yet');
    p.selectStage(0, night: true);
    expect(p.nightSortie, isTrue);
    expect(p.exportProgress()['nightSortie'], isTrue);
    final plans = p.blueprints;
    fly(night: true, id: 'night');
    expect(p.blueprints, greaterThanOrEqualTo(plans + 5));
    expect(p.clearedChallenges, contains(0));
    expect(p.selectedStage, 0);
    p.selectStage(0);
    expect(p.nightSortie, isFalse);
  });

  Future<void> keep(WidgetTester tester, String name) async {
    final folder = Platform.environment['PIXEL_SHOTS'];
    if (folder == null) return;
    await tester.runAsync(() async {
      final box = tester.firstRenderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shot')),
      );
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> phone(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(405, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(home: Scaffold(body: child)),
      ),
    );
  }

  testWidgets('the battle band and the sortie are in dots', (tester) async {
    await tester.runAsync(art);
    final g = (await tester.runAsync(() => run(night: true)))!;
    step(g, 12);
    await phone(
      tester,
      Column(
        children: [
          BattleHud(
            game: g,
            title: '민지네 집',
            timer: '0:12 / 4:00',
            onPause: () {},
            onDetails: () {},
          ),
          Expanded(
            child: CustomPaint(painter: BattlePainter(g), size: Size.infinite),
          ),
        ],
      ),
    );
    expect(find.byType(DotHud), findsOneWidget);
    expect(find.byTooltip('일시정지'), findsOneWidget);
    expect(find.byKey(const Key('combat-hp')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await keep(tester, 'hud');
    for (final (at, name) in [(700, 'intro-1'), (2400, 'intro-2')]) {
      await phone(
        tester,
        SortieIntro(
          key: ValueKey(name),
          hull: 0,
          hidden: const {},
          shed: InFlightAssembly.allLayers,
          assets: const {},
          target: const Offset(210, 640),
          onDone: () {},
          stage: 0,
          dots: false,
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(Duration(milliseconds: at));
      expect(tester.takeException(), isNull);
      await keep(tester, name);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the house popup offers day and night', (tester) async {
    await tester.runAsync(art);
    SharedPreferences.setMockInitialValues({});
    final p = (await tester.runAsync(Profile.load))!;
    Future<void> open() async {
      await phone(tester, CampaignSelector(profile: p));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(HouseNode).first);
      await tester.pumpAndSettle();
    }

    await open();
    await tester.tap(find.byKey(const ValueKey('time-night')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수호묘 출동!'));
    await tester.pumpAndSettle();
    expect(p.nightSortie, isFalse, reason: 'locked until the day is won');

    p.clearedStages.add(0);
    p.cycleClears.add(0);
    p.selectStage(1);
    await phone(tester, CampaignSelector(key: UniqueKey(), profile: p));
    await tester.pumpAndSettle();
    expect(find.text('밤 열림'), findsOneWidget);
    await open();
    await tester.tap(find.byKey(const ValueKey('time-night')));
    await tester.pumpAndSettle();
    await keep(tester, 'popup');
    await tester.tap(find.text('수호묘 출동!'));
    await tester.pumpAndSettle();
    expect(p.nightSortie, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('every battle frame is made of whole, equal dots', () async {
    await art();
    for (final night in [false, true]) {
      final g = await run(night: night);
      final tag = night ? 'night' : 'day';
      step(g, 9);
      final image = await frame(g, keep: '$tag-1');
      final bytes = (await image.toByteData())!;
      int at(int x, int y) => bytes.getUint32((y * 810 + x) * 4);
      // rows without lettering: all six pixels of a dot share one colour
      var odd = 0, seen = <int>{};
      for (var row = 40; row < 270; row += 3) {
        for (var col = 0; col < 135; col++) {
          final c = at(col * 6 + 1, row * 6 + 1);
          seen.add(c);
          if (at(col * 6 + 4, row * 6 + 4) != c) odd++;
        }
      }
      expect(odd / (77 * 135), lessThan(.02), reason: tag);
      expect(seen.length, greaterThan(20));
      step(g, 30);
      await frame(g, keep: '$tag-2');
      while (g.boss == null && g.elapsed < g.duration) {
        step(g, 1);
      }
      step(g, 5);
      await frame(g, keep: '$tag-boss');
    }
  });
}
