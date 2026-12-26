import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/dot_screen.dart';
import 'package:shootingstar/data/content.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/catalog_screens.dart';
import 'package:shootingstar/ui/hangar_screen.dart';
import 'package:shootingstar/ui/ship_hangar.dart';

class DotTestBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  Canvas createCanvas(ui.PictureRecorder recorder) =>
      dotCanvas(super.createCanvas(recorder));
}

/// 격납고 (v15.2): one craft, eight places, one box of spare parts.
void main() {
  DotTestBinding();
  final shots = Platform.environment['PIXEL_SHOTS'];

  /// The game on its hangar tab; [full]: a box of spare parts.
  Future<Profile> mount(
    WidgetTester t,
    Size size, {
    bool full = false,
    void Function(Profile p)? set,
  }) async {
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    late Profile p;
    await t.runAsync(() async {
      final font = FontLoader('Mulmaru')
        ..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'));
      await font.load();
      p = await Profile.load();
    });
    p
      ..onboarded = true
      ..soundEnabled = false;
    if (full) {
      p.credits = 5230;
      p.blueprints = 86;
      for (final (i, id) in const [
        'nose:night', 'armor:bloom', 'wings:bloom', 'engines:night', //
        'nose:bloom', 'wings:night', 'laser', 'zap', 'yarn', 'paw',
        'repair', 'sensor', 'armor:night', 'vulcan',
      ].indexed) {
        p.kit.add(KitPiece(KitKind.of(id)!, i % 5), 1 + i % 2);
      }
    }
    set?.call(p);
    await t.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: ShootingstarApp(profile: p),
      ),
    );
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.bySemanticsLabel(RegExp('격납고')).last);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(HangarScreen), findsOneWidget);
    // no sound device here
    expect(t.takeException(), anyOf(isNull, isA<MissingPluginException>()));
    return p;
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (shots == null) return;
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 40));
    }
    // the wait lets the missing sound device answer
    expect(t.takeException(), anyOf(isNull, isA<MissingPluginException>()));
    await t.runAsync(() async {
      final box = t.firstRenderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shot')),
      );
      final png = await (await box.toImage(pixelRatio: 1.5))
          .toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Finder slot(String id) => find.byKey(Key('hangar-slot-$id'));
  Finder spares() =>
      find.byWidgetPredicate((w) => '${w.key}'.contains('hangar-piece-'));
  final main = find.byKey(const Key('hangar-main'));
  final side = find.byKey(const Key('hangar-side'));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 100));
  }

  for (final size in const [Size(360, 639), Size(360, 779), Size(360, 800)]) {
    testWidgets('everything has its place at ${size.height}', (t) async {
      await mount(t, size, full: true);
      final h = size.height.round();
      await shot(t, 'hangar-$h');
      final box = t.getRect(find.byKey(const Key('hangar-shelf')));
      for (final id in [for (final s in KitPlace.values) s.id]) {
        final r = t.getRect(slot(id));
        expect(r.size.shortestSide, greaterThanOrEqualTo(48), reason: id);
        expect(r.bottom, lessThan(box.top), reason: id);
        expect(r.overlaps(t.getRect(slot(id == 'W1' ? 'W2' : 'W1'))), isFalse);
      }
      for (final f in [main, side]) {
        expect(t.getRect(f).top, greaterThan(box.bottom));
        expect(t.getSize(f).height, greaterThanOrEqualTo(48));
      }
      await tap(t, slot('wings'));
      await tap(t, spares().first);
      await shot(t, 'hangar-$h-spare');
      expect(t.takeException(), isNull);
      await tap(t, side);
      await shot(t, 'hangar-$h-sheet');
      expect(t.takeException(), isNull);
    });
  }

  Finder piece(String id) => find.byKey(ValueKey('hangar-piece-$id'));

  testWidgets('a spare goes on and the place keeps its level', (t) async {
    final p = await mount(
      t,
      const Size(360, 639),
      set: (p) {
        p.credits = 5000;
        p.kit
          ..add(KitPiece.of('nose:night@2')!)
          ..levels[KitPlace.nose] = 3;
      },
    );
    await tap(t, slot('nose'));
    expect(spares(), findsOneWidget);
    await tap(t, piece('nose:night@2'));
    await tap(t, main);
    expect(p.kit.fitted[KitPlace.nose]!.id, 'nose:night@2');
    expect(p.kit.level(KitPlace.nose), 3);
    expect(piece('nose:sunshine@0'), findsOneWidget);
    // the button now grows the place
    await tap(t, main);
    expect(p.kit.level(KitPlace.nose), 4);
    expect(p.credits, 5000 - PartKit.price(3));
    // no further than the houses looked after allow
    await tap(t, main);
    await tap(t, main);
    expect(p.kit.level(KitPlace.nose), p.placeCap);
    expect(find.text('집을 더 지켜라냥!'), findsOneWidget);
    // the sheet tells what every grade brings
    await tap(t, side);
    expect(find.byType(PartSheet), findsOneWidget);
    await tap(t, find.byTooltip('닫기').last);
    expect(find.byType(PartSheet), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a part is held by the paw and dropped on the craft', (t) async {
    final p = await mount(
      t,
      const Size(360, 779),
      set: (p) => p.kit.add(KitPiece.of('laser@1')!),
    );
    await tap(t, slot('W1'));
    final hand = await t.startGesture(t.getCenter(piece('laser@1')));
    await hand.moveBy(const Offset(0, -30));
    await t.pump();
    await hand.moveTo(t.getCenter(find.byKey(const Key('hangar-craft'))));
    await t.pump();
    await shot(t, 'drag');
    await hand.up();
    await t.pump(const Duration(milliseconds: 700));
    expect(p.kit.fitted[KitPlace.tip]!.id, 'laser@1');
    expect(piece('vulcan@0'), findsOneWidget);
    // three alike merge out of the box, picked or all at once
    p.kit.add(KitPiece.of('yarn@0')!, 3);
    p.contentChanged();
    await t.pump();
    await tap(t, slot('W2'));
    await tap(t, piece('yarn@0'));
    await tap(t, main);
    expect(p.kit.count(KitPiece.of('yarn@1')!), 1);
    expect(p.kit.count(KitPiece.of('yarn@0')!), 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('no money, and a piece gone elsewhere', (t) async {
    final p = await mount(
      t,
      const Size(360, 639),
      set: (p) => p
        ..credits = 0
        ..kit.add(KitPiece.of('nose:night@1')!),
    );
    await tap(t, slot('nose'));
    await tap(t, main);
    expect(p.kit.level(KitPlace.nose), 1);
    // another device's save takes the picked piece away
    await tap(t, piece('nose:night@1'));
    p.kit.bag.clear();
    p.contentChanged();
    await t.pump();
    expect(find.text('강화'), findsOneWidget);
    expect(t.takeException(), isNull);
    // with an empty box the button leads to the shop
    await tap(t, slot('nose'));
    await tap(t, find.byKey(const Key('hangar-craft')));
    await tap(t, main);
    expect(find.byType(HangarScreen), findsNothing);
    expect(find.byType(SupplyShop), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the craft is changed, and springs back when pushed', (t) async {
    final p = await mount(
      t,
      const Size(360, 800),
      full: true,
      set: (p) => p.unlockedShips.add(1),
    );
    final before = p.exportProgress().toString();
    await t.drag(find.byKey(const Key('hangar-craft')), const Offset(60, 40));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 100));
    expect(p.exportProgress().toString(), before);
    await tap(t, side);
    expect(find.byType(ShipHangar), findsOneWidget);
    p.selectShip(1);
    Navigator.pop(t.element(find.byType(ShipHangar)));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 800));
    expect(find.text(ships[1].name), findsOneWidget);
    await shot(t, 'second-ship');
    expect(t.takeException(), isNull);
  });

  testWidgets('looks', (t) async {
    final p = await mount(t, const Size(360, 779));
    await shot(t, 'new-player');
    await tap(t, slot('wings'));
    await shot(t, 'new-player-wings');
    p.clearedStages.add(0);
    p.selectStage(0, night: true);
    await t.pump();
    await shot(t, 'night');
    await tap(t, find.byKey(const Key('hangar-power')));
    await shot(t, 'night-power');
    expect(t.takeException(), isNull);
  }, skip: shots == null);
}
