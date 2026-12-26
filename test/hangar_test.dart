import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/dot_screen.dart';
import 'package:shootingstar/data/cat_gear.dart';
import 'package:shootingstar/data/content.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/data/ship_modules.dart';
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
      const all = CatGearSlot.values;
      for (var i = 0; i < 11; i++) {
        p.catGear.add(catGearSets[i % 3].id, all[(i * 3 + i ~/ 4) % 4], i % 5);
      }
      for (final (i, part) in [
        'gun_vulcan',
        'missile_hawk',
        'mortar_cat',
        'repair',
        'sensor',
      ].indexed) {
        p.shipModules.owned['spare-$i'] = OwnedModulePart(
          'spare-$i',
          part,
          3 + i,
        );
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
      for (final id in [for (final s in HangarSlot.all) s.id]) {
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

  testWidgets('a spare goes on, grows, and the old one goes in the box', (
    t,
  ) async {
    late CatGearItem night;
    final p = await mount(
      t,
      const Size(360, 639),
      set: (p) {
        p.credits = 5000;
        p.blueprints = 100;
        night = p.catGear.add('night', CatGearSlot.nose, 2);
      },
    );
    final old = p.catGear.equippedIn(CatGearSlot.nose)!;
    await tap(t, slot('nose'));
    expect(spares(), findsOneWidget);
    await tap(t, find.byKey(ValueKey('hangar-piece-g${night.id}')));
    await tap(t, main);
    expect(p.catGear.equippedIn(CatGearSlot.nose), night);
    expect(find.byKey(ValueKey('hangar-piece-g${old.id}')), findsOneWidget);
    // the button now grows what was just put on
    final cost = night.upgradeChuru;
    await tap(t, main);
    expect([night.level, p.credits], [2, 5000 - cost]);

    // the worn piece can only be locked; the spare can be taken apart
    await tap(t, side);
    expect(find.byKey(const Key('hangar-apart')), findsNothing);
    await tap(t, find.byTooltip('닫기').last);
    await tap(t, spares());
    await tap(t, side);
    final apart = find.byKey(const Key('hangar-apart'));
    await tap(t, find.byKey(const Key('hangar-lock')));
    await t.tap(apart);
    await tap(t, apart);
    expect(p.catGear.item(old.id), isNotNull, reason: 'locked');
    await tap(t, find.byKey(const Key('hangar-lock')));
    final credits = p.credits, refund = old.dismantleChuru;
    await tap(t, apart);
    expect(p.catGear.item(old.id), isNotNull, reason: 'asks once more');
    await tap(t, apart);
    expect(p.catGear.item(old.id), isNull);
    expect(p.credits, credits + refund);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('남는 게 없다냥!'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('weapons come off, go back by hand and give their refund', (
    t,
  ) async {
    late OwnedModulePart spare;
    final p = await mount(
      t,
      const Size(360, 779),
      set: (p) => spare = p.shipModules.add('gun_vulcan', level: 3),
    );
    final first = p.moduleLoadout.parts['W1']!.instanceId;
    await tap(t, slot('W1'));
    await tap(t, side);
    await tap(t, find.byKey(const Key('hangar-off')));
    expect(p.moduleLoadout.parts['W1'], isNull);
    // held by the paw and dropped on the craft
    final piece = find.byKey(ValueKey('hangar-piece-p$first'));
    final hand = await t.startGesture(t.getCenter(piece));
    await hand.moveBy(const Offset(0, -30));
    await t.pump();
    await hand.moveTo(t.getCenter(find.byKey(const Key('hangar-craft'))));
    await t.pump();
    await shot(t, 'drag');
    await hand.up();
    await t.pump(const Duration(milliseconds: 700));
    expect(p.moduleLoadout.parts['W1']!.instanceId, first);

    await tap(t, find.byKey(ValueKey('hangar-piece-p${spare.instanceId}')));
    await tap(t, side);
    final credits = p.credits, dust = p.blueprints;
    final apart = find.byKey(const Key('hangar-apart'));
    await tap(t, apart);
    await tap(t, apart);
    expect(p.shipModules.owned.containsKey(spare.instanceId), isFalse);
    expect([p.credits, p.blueprints], [credits + 35, dust + 2]);
    expect(t.takeException(), isNull);
  });

  testWidgets('no money, an empty place, and a piece gone elsewhere', (
    t,
  ) async {
    final p = await mount(t, const Size(360, 639), set: (p) => p.credits = 0);
    final level = p.moduleLoadout.airframeLevel;
    await tap(t, main);
    expect(p.moduleLoadout.airframeLevel, level);
    // another device's save takes the shown piece away
    await tap(t, slot('nose'));
    await tap(t, side);
    p.catGear.items.removeWhere((i) => i.slot == CatGearSlot.nose);
    p.catGear.equipped.remove(CatGearSlot.nose);
    p.contentChanged();
    await t.pump();
    expect(t.takeException(), isNull);
    await tap(t, find.byTooltip('닫기').last);
    expect(side, findsNothing);
    await tap(t, main);
    expect(find.byType(HangarScreen), findsNothing);
    expect(find.byType(SupplyShop), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the craft grows, is changed, and springs back when pushed', (
    t,
  ) async {
    final p = await mount(
      t,
      const Size(360, 800),
      full: true,
      set: (p) => p.unlockedShips.add(1),
    );
    final level = p.moduleLoadout.airframeLevel;
    await tap(t, main);
    expect(p.moduleLoadout.airframeLevel, level + 1);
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
