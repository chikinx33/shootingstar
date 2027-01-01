import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/content_catalog.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/collection_screen.dart';
import 'package:shootingstar/ui/components.dart';
import 'package:shootingstar/ui/reward_popup.dart';
import 'package:shootingstar/ui/snack_truck.dart';

import 'ui_actions.dart';

import 'package:shootingstar/ui/item_slots.dart';

void main() {
  for (final size in [
    const Size(360, 639),
    const Size(360, 640),
    const Size(360, 779),
    const Size(360, 800),
  ]) {
    for (final scale in [1.0]) {
      testWidgets('fixed lobby and catalog transactions $size / $scale', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final p = await Profile.load();
        p.onboarded = true;
        p.soundEnabled = false;
        p.credits = 7000;
        p.clearedStages.add(0);
        p.collections.keys = 1;
        p.collections.dust = 3;
        p.mail.add(
          RewardMail(
            'fixed-ui-mail',
            '원정 지원',
            credits: 70,
            plans: 3,
            gearKeys: 1,
          ),
        );
        final originalIds = p.inventory.map((g) => g.id).toList();
        final app = ShootingstarApp(
          profile: p,
        ).build(tester.element(find.byType(View).first)) as MaterialApp;
        Future<void> mount(Widget child, {bool notch = false}) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            MaterialApp(
              theme: app.theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  padding: notch
                      ? const EdgeInsets.only(top: 24, bottom: 20)
                      : EdgeInsets.zero,
                ),
                child: child!,
              ),
              home: child,
            ),
          );
          await settleScreen(tester);
          expect(tester.takeException(), isNull);
        }

        Finder action(String label) => find.byWidgetPredicate(
          (w) => w is GameActionButton && w.label == label,
        );
        await mount(app.home!, notch: true);
        expect(find.byType(Scrollable), findsNothing);
        final controls = [
          find.byKey(const Key('launch')),
          find.byKey(const Key('lobby-night')),
          find.bySemanticsLabel('동네 지도'),
          for (final label in ['내 기체', '병아리', '내 영역', '우편', '오늘의 부탁'])
            find.bySemanticsLabel(RegExp('^$label( · .*)?\$')),
        ];
        final field = tester.getRect(
          find.byKey(const Key('fixed-lobby-field')),
        );
        final before = controls.map(tester.getRect).toList();
        for (var i = 0; i < controls.length; i++) {
          expect(before[i].top, greaterThanOrEqualTo(24));
          expect(before[i].bottom, lessThanOrEqualTo(size.height - 20));
          expect(
            controls[i].hitTestable(),
            findsOneWidget,
            reason: 'control $i field $field bounds $before',
          );
          if (i >= 3) {
            expect(
              field.contains(before[i].bottomRight - const Offset(.1, .1)),
              isTrue,
            );
          }
          for (var j = 0; j < i; j++) {
            expect(before[i].overlaps(before[j]), isFalse);
          }
        }
        final unchanged = jsonEncode(p.exportProgress());
        await tester.dragFrom(field.center, const Offset(0, -150));
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: field.center,
            scrollDelta: const Offset(0, 400),
          ),
        );
        await settleScreen(tester);
        expect(controls.map(tester.getRect).toList(), before);
        expect(jsonEncode(p.exportProgress()), unchanged);
        // the snack truck: one thing is picked, one button deals
        await mount(Scaffold(body: SnackTruck(profile: p)));
        expect(find.byType(Scrollable), findsNothing);
        final credits = p.credits, parts = p.kit.owned;
        await tester.tap(find.byKey(const ValueKey('ware-fine')));
        await settleScreen(tester);
        await tester.tap(find.byKey(const Key('truck-deal')));
        await tester.pump();
        expect(p.credits, credits - 70);
        expect(p.kit.owned, parts + 1);
        expect(find.byType(RewardPopup), findsNothing);
        await tester.pump(const Duration(seconds: 2));
        for (final ware in const [
          'starter',
          'fund',
          'monthly',
          'supporter',
          'rare',
        ]) {
          await tester.tap(find.byKey(ValueKey('ware-$ware')));
          await tester.pump();
          expect(find.byKey(const Key('truck-deal')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await mount(CollectionScreen(profile: p));
        expect(find.byType(Scrollable), findsNothing);
        await tapUi(tester, action('유물 조사 · 탐사권 1'));
        expect(p.collections.keys, 0);
        expect(p.collections.shards[0], 3);
        expect(
          tester
              .widget<RewardPopup>(find.byType(RewardPopup))
              .entries
              .single
              .amount,
          3,
        );
        await tapUi(tester, find.byKey(const Key('reward-done')));
        await tapUi(tester, find.text('보관함'));
        final collectionHeader = tester.getRect(find.text('수집품').last);
        await tester.drag(find.byType(ListView), const Offset(0, -240));
        await settleScreen(tester);
        expect(tester.getRect(find.text('수집품').last), collectionHeader);
        await tapUi(
          tester,
          find.byWidgetPredicate(
            (w) => w is GameItemSlot && w.title == '초신성 프리즘',
          ),
        );
        await tapUi(tester, action('초신성 프리즘 상세'));
        expect(
          find.descendant(
            of: find.byType(GameDialog),
            matching: find.byType(Scrollable),
          ),
          findsNothing,
        );
        await tapUi(tester, action('조각 제작 · 가루 3'));
        await tapUi(tester, action('취소'));
        expect(p.collections.dust, 3);
        expect(p.collections.shards[0], 3);
        await tapUi(tester, action('조각 제작 · 가루 3'));
        await tapUi(tester, action('가루 3개 사용'));
        expect(p.collections.dust, 0);
        expect(p.collections.shards[0], 4);
        await tester.pumpWidget(const SizedBox());
        await p.save();
        final restored = await Profile.load();
        expect(restored.inventory.map((g) => g.id).toList(), originalIds);
        expect(restored.collections.shards[0], 4);
        expect(
          restored.mail.singleWhere((m) => m.id == 'fixed-ui-mail').claimed,
          isFalse,
        );
        expect(tester.takeException(), isNull);
        p.dispose();
        restored.dispose();
      });
    }
  }
}
