import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/dot_screen.dart';
import 'package:shootingstar/data/content.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/campaign_selector.dart';
import 'package:shootingstar/ui/chick_room.dart';
import 'package:shootingstar/ui/hangar_screen.dart';
import 'package:shootingstar/ui/favor_board.dart';
import 'package:shootingstar/ui/ship_hangar.dart';
import 'package:shootingstar/ui/town_scene.dart';

class DotTestBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  Canvas createCanvas(ui.PictureRecorder recorder) =>
      dotCanvas(super.createCanvas(recorder));
}

void main() {
  DotTestBinding();
  final shots = Platform.environment['PIXEL_SHOTS'];

  Future<Profile> mount(WidgetTester t, Size size, {int cleared = 0}) async {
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
    p.onboarded = true;
    for (var i = 0; i < cleared; i++) {
      p.clearedStages.add(i);
    }
    await t.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: ShootingstarApp(profile: p),
      ),
    );
    await t.pumpAndSettle();
    return p;
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (shots == null) return;
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.runAsync(() async {
      final box = t.firstRenderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shot')),
      );
      final png = await (await box.toImage(pixelRatio: 1.5))
          .toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  double street(WidgetTester t) =>
      (t.widget<CustomPaint>(find.byKey(const Key('town-street'))).painter!
              as TownPainter)
          .state
          .slide
          .value;

  testWidgets('the street slides to open houses and springs back from others', (
    t,
  ) async {
    final p = await mount(t, const Size(360, 639), cleared: 2);
    expect(p.selectedStage, 0);
    await shot(t, 'house-0-639');
    final road = find.byKey(const Key('town-street'));
    // half way: both houses are on the screen and nothing is chosen yet
    final finger = await t.startGesture(const Offset(300, 200));
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(-24, 0));
      await t.pump();
    }
    expect(street(t), greaterThan(.4));
    expect(p.selectedStage, 0);
    await shot(t, 'sliding');
    await finger.up();
    await t.pumpAndSettle();
    expect(p.selectedStage, 1);
    expect(street(t), 1);
    await t.tap(find.bySemanticsLabel('다음 집으로'));
    await t.pumpAndSettle();
    expect(p.selectedStage, 2);
    expect(find.text(stages[2].name), findsOneWidget);
    // house 3 is still dark: the cat says so and the street comes back
    await t.fling(road, const Offset(-200, 0), 900);
    await t.pump();
    expect(find.text('여기부터 지키고 가자냥!'), findsOneWidget);
    await shot(t, 'closed');
    await t.pump(const Duration(seconds: 3));
    expect(find.text('여기부터 지키고 가자냥!'), findsNothing);
    expect(p.selectedStage, 2);
    expect(street(t), 2);
    // night only where the day was won
    await t.tap(find.byKey(const Key('lobby-night')));
    await t.pump(const Duration(seconds: 3));
    expect(p.nightSortie, isFalse);
    await t.tap(find.bySemanticsLabel('이전 집'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('lobby-night')));
    await t.pumpAndSettle();
    expect(p.selectedStage, 1);
    expect(p.nightSortie, isTrue);
    await shot(t, 'house-1-night');
    // the night stays on while walking to a house that has one
    await t.tap(find.bySemanticsLabel('이전 집'));
    await t.pumpAndSettle();
    expect(p.selectedStage, 0);
    expect(p.nightSortie, isTrue);
    await shot(t, 'house-0-night');
    // decoding pictures in real time also wakes the missing audio plugin
    expect(t.takeException(), anyOf(isNull, isA<MissingPluginException>()));
    await t.pumpWidget(const SizedBox());
    p.dispose();
  });

  testWidgets('day and night always match the switch, whatever interrupts', (
    t,
  ) async {
    final p = await mount(t, const Size(360, 639), cleared: 2);
    double dusk() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<TownPainter>()
        .first
        .state
        .dusk
        .value;
    Future<void> wait([int ms = 1500]) async {
      for (var i = 0; i < ms ~/ 50; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    p.selectStage(0, night: false);
    await wait();
    final toggle = find.byKey(const Key('lobby-night'));
    final next = find.bySemanticsLabel('다음 집으로');
    await t.tap(toggle);
    await wait();
    expect((p.nightSortie, dusk()), (true, 1.0));
    await t.tap(toggle);
    await wait();
    expect((p.nightSortie, dusk()), (false, 0.0));
    // the night does not follow to a house that is not kept by day yet
    await t.tap(toggle);
    await wait();
    await t.tap(next);
    await wait();
    expect((p.selectedStage, p.nightSortie, dusk()), (1, true, 1.0));
    await t.tap(next);
    await wait();
    expect((p.selectedStage, p.nightSortie, dusk()), (2, false, 0.0));
    // switched in the middle of the way
    await t.tap(find.bySemanticsLabel('이전 집'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(toggle);
    await wait();
    expect(dusk(), p.nightSortie ? 1.0 : 0.0);
    // caught by hand while still sliding: the choice follows the street
    p.selectStage(0, night: false);
    await wait();
    await t.tap(next);
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 250));
    await t.drag(find.byKey(const Key('town-street')), const Offset(30, 0));
    await wait();
    final shown = t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<TownPainter>()
        .first
        .state
        .slide
        .value;
    expect(p.selectedStage, shown.round());
  });

  testWidgets('the board stands only after the first house', (t) async {
    final board = find.bySemanticsLabel(RegExp('^오늘의 부탁'));
    final p = await mount(t, const Size(360, 639));
    expect(board, findsNothing);
    p.clearedStages.add(0);
    p.contentChanged();
    await t.pump();
    expect(board, findsOneWidget);
    await t.pumpWidget(const SizedBox());
    p.dispose();
  });

  testWidgets('things in the yard open their screens', (t) async {
    final p = await mount(t, const Size(360, 639), cleared: 1);
    // the other tabs' mascots cheer on for a while: do not wait for them
    Future<void> arrive() async {
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
    }

    Future<void> town() async {
      await t.tap(find.text('동네').last);
      await arrive();
    }

    for (final (label, sheet) in const [
      ('오늘의 부탁', FavorBoard),
      ('우편', Mailbox),
    ]) {
      await t.tap(find.bySemanticsLabel(RegExp('^$label( · .*)?\$')));
      await arrive();
      expect(find.byType(sheet), findsOneWidget);
      Navigator.pop(t.element(find.byType(sheet)));
      await arrive();
    }
    await t.tap(find.bySemanticsLabel('병아리'));
    await arrive();
    expect(find.byType(ChickRoom), findsOneWidget);
    await town();
    await t.tap(find.bySemanticsLabel('내 기체'));
    await arrive();
    expect(find.byType(HangarScreen), findsOneWidget);
    await town();
    await t.tap(find.byKey(const Key('lobby-house-name')));
    await arrive();
    expect(find.byType(CampaignSelector), findsOneWidget);
    await t.tap(find.text('선택 완료'));
    await arrive();
    await t.tap(find.byKey(const Key('lobby-ship-select')));
    await arrive();
    expect(find.byType(ShipHangar), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    p.dispose();
  });

  testWidgets('the guide lives in the settings', (t) async {
    final p = await mount(t, const Size(360, 639));
    await t.tap(find.byTooltip('설정'));
    await t.pumpAndSettle();
    await shot(t, 'settings');
    await t.tap(find.text('비행 가이드'));
    await t.pumpAndSettle();
    expect(find.text('비행 준비 완료'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    p.dispose();
  });

  for (final (stage, size) in const [
    (4, Size(360, 779)),
    (12, Size(360, 800)),
    (17, Size(360, 640)),
  ]) {
    testWidgets('house $stage on ${size.height.round()} fits', (t) async {
      final p = await mount(t, size, cleared: stage);
      p.selectStage(stage);
      await t.pumpAndSettle();
      expect(street(t), stage);
      expect(find.text(stages[stage].name), findsOneWidget);
      await shot(t, 'house-$stage');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });
  }
}
