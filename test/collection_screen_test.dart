import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/ui/collection_screen.dart';
import 'package:shootingstar/ui/components.dart';
import 'package:shootingstar/ui/item_slots.dart';

import 'ui_actions.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('an older save leaves no collection of the save before it', () async {
    final p = await Profile.load();
    p.collections.keys = 9;
    p.collections.shards[0] = 3;
    expect(p.collections.upgrade(0), true);
    final older = Profile.freshProgress();
    (older['content'] as Map).remove('collections');
    await p.replaceProgress(older);
    expect(p.collections.keys, 0);
    expect(p.collections.discoveredCount, 0);
    expect(p.collections.shards.every((n) => n == 0), true);
    p.dispose();
  });

  testWidgets(
    'small phone collections show real costs and review fragment crafting',
    (tester) async {
      tester.view.physicalSize = const Size(360, 639);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final p = await Profile.load();
      p.collections.keys = 1;
      p.collections.dust = 3;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: CollectionScreen(profile: p),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final supply = find.byWidgetPredicate(
        (w) => w is GameActionButton && w.label == '유물 조사 · 탐사권 1',
      );
      await tapUi(tester, supply);
      expect(p.collections.keys, 0);
      expect(p.collections.shards[0], 3);
      await tapUi(tester, find.widgetWithText(GameActionButton, '확인'));
      expect(tester.widget<GameActionButton>(supply).onPressed, isNull);
      await tapUi(tester, find.text('보관함'));
      await tapUi(
        tester,
        find.byWidgetPredicate(
          (w) => w is GameItemSlot && w.title == '초신성 프리즘',
        ),
      );
      await tapUi(tester, find.bySemanticsLabel('초신성 프리즘 상세').last);
      expect(tester.takeException(), isNull);
      final craft = find.byWidgetPredicate(
        (w) => w is GameActionButton && w.label == '조각 제작 · 가루 3',
      );
      await tapUi(tester, craft);
      expect(find.text('선택 조각 제작'), findsOneWidget);
      expect(p.collections.dust, 3);
      expect(p.collections.shards[0], 3);
      await tapUi(tester, find.text('취소'));
      await tester.pumpAndSettle();
      expect(p.collections.dust, 3);
      await tapUi(tester, craft);
      await tester.pumpAndSettle();
      await tapUi(tester, find.text('가루 3개 사용'));
      await tester.pumpAndSettle();
      expect(p.collections.dust, 0);
      expect(p.collections.shards[0], 4);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await p.save();
      p.dispose();
    },
  );
}
