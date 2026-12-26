import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/dot_screen.dart';
import 'package:shootingstar/art/hangar_art.dart';
import 'package:shootingstar/art/ship_sprite_art.dart';
import 'package:shootingstar/data/cat_tower.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/ui/cat_tower_screen.dart';
import 'package:shootingstar/ui/hangar_screen.dart';
import 'package:shootingstar/ui/part_box.dart';

/// Merging, climbing and opening a box while they move: the model changes at
/// the right beat, a touch hurries them, and nothing is left running.
/// GROWTH_SHOTS=folder writes the frames down.
void main() {
  final shots = Platform.environment['GROWTH_SHOTS'];

  Future<Profile> open(
    WidgetTester tester,
    Widget Function(Profile) build, {
    void Function(Profile)? setUp,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    ShipSpriteArt.moving = true;
    addTearDown(() => ShipSpriteArt.moving = null);
    SharedPreferences.setMockInitialValues({});
    late Profile p;
    await tester.runAsync(() async {
      await (FontLoader(
        'Mulmaru',
      )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
      p = await Profile.load();
      await HangarArt.load();
    });
    setUp?.call(p);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: (_, child) => DotScreen(child: child!),
          home: Material(child: build(p)),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    return p;
  }

  Future<void> film(WidgetTester tester, String name, List<int> at) async {
    var now = 0;
    for (final ms in at) {
      await tester.pump(Duration(milliseconds: ms - now));
      now = ms;
      if (shots == null) continue;
      await tester.runAsync(() async {
        final image = await tester
            .firstRenderObject<RenderRepaintBoundary>(
              find.byKey(const Key('shot')),
            )
            .toImage(pixelRatio: 1.5);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/film-$name-${'$ms'.padLeft(4, '0')}.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  }

  testWidgets('three on the craft and in the box become one better part', (
    tester,
  ) async {
    final p = await open(
      tester,
      (p) => HangarPage(profile: p),
      setUp: (p) => p.kit.add(KitPiece.of('vulcan@0')!, 2),
    );
    await tester.tap(find.byKey(const ValueKey('hangar-piece-vulcan@0')));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.byKey(const Key('hangar-main')));
    await film(tester, 'merge', [40, 160, 300, 420, 540, 640, 700]);
    expect(p.kit.fitted[KitPlace.tip]!.grade, 1);
    await film(tester, 'merged', [40, 120, 300, 700, 1140, 1240, 1500, 1700]);
    expect(find.byKey(const Key('merge-show')), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('everything there is merges in a row that speeds up', (
    tester,
  ) async {
    final p = await open(
      tester,
      (p) => HangarPage(profile: p),
      setUp: (p) => p.kit
        ..add(KitPiece.of('laser@0')!, 9)
        ..add(KitPiece.of('nose:night@2')!, 3)
        ..add(KitPiece.of('fish@1')!, 6),
    );
    expect(p.kit.nextMerge, isNotNull);
    await tester.tap(find.byKey(const Key('hangar-main')));
    await film(tester, 'all', [for (var ms = 60; ms < 4200; ms += 220) ms]);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(p.kit.nextMerge, isNull);
    expect(p.kit.count(KitPiece.of('laser@2')!), 1);
    expect(p.kit.count(KitPiece.of('nose:night@3')!), 1);
    expect(find.byKey(const Key('merge-show')), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a touch hurries the merge along', (tester) async {
    final p = await open(
      tester,
      (p) => HangarPage(profile: p),
      setUp: (p) => p.kit.add(KitPiece.of('laser@0')!, 9),
    );
    await tester.tap(find.byKey(const Key('hangar-main')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const Key('merge-show')));
    await tester.pump(const Duration(milliseconds: 20));
    expect(p.kit.count(KitPiece.of('laser@2')!), 1);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const Key('merge-show')), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the cat hops up the tower and pays on landing', (tester) async {
    final p = await open(
      tester,
      (p) => CatTowerScreen(profile: p, onChallenge: () {}),
      setUp: (p) => p
        ..credits = 9999
        ..kit.tower = 3,
    );
    await tester.tap(find.byKey(const Key('tower-climb')));
    await film(tester, 'hop', [20, 80, 140, 200, 260, 330]);
    expect(p.kit.tower, 3);
    await film(tester, 'land', [60, 100, 160, 300, 600, 1000]);
    expect(p.kit.tower, 4);
    // the fifth is a big one
    await tester.tap(find.byKey(const Key('tower-climb')));
    await film(tester, 'big', [200, 400, 440, 500, 700, 1200, 1800, 2300]);
    expect(p.kit.tower, 5);
    // quick paws: each touch lands and goes on
    final had = p.credits;
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('tower-climb')));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(p.kit.tower, 9);
    expect(
      had - p.credits,
      [6, 7, 8, 9].map(CatTower.price).reduce((a, b) => a + b),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('without churu the cat stays where it is', (tester) async {
    final p = await open(
      tester,
      (p) => CatTowerScreen(profile: p, onChallenge: () {}),
      setUp: (p) => p.credits = 0,
    );
    await tester.tap(find.byKey(const Key('tower-climb')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(p.kit.tower, 0);
    await film(tester, 'foot', [40]);
    p
      ..credits = 99999
      ..kit.tower = CatTower.top - 1;
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byKey(const Key('tower-climb')));
    await tester.pump(const Duration(milliseconds: 500));
    await film(tester, 'top', [40, 1900]);
    expect(p.kit.tower, CatTower.top);
    expect(p.canClimb, isFalse);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the box shakes, bursts and shows the best part last', (
    tester,
  ) async {
    await open(
      tester,
      (p) => Builder(
        builder: (context) => Center(
          child: TextButton(
            key: const Key('go'),
            onPressed: () {
              final rng = math.Random(5), kit = PartKit.starter();
              showPartBox(
                context,
                [
                  for (var i = 0; i < 9; i++) ...kit.open(rng).take(1),
                  KitPiece.of('paw@3')!,
                ]..removeRange(2, 9),
              );
            },
            child: const SizedBox(width: 99, height: 99),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('go')));
    await tester.pump();
    await film(tester, 'box', [
      60, 180, 330, 520, 680, 730, 800, 900, 1050, 1200, 1330, 1450, 1900, //
    ]);
    expect(find.byKey(const Key('part-box-done')), findsOneWidget);
    await tester.tap(find.byKey(const Key('part-box-done')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('part-box-show')), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
