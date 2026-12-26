import 'dart:math' as math;

import 'ui_actions.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/content_catalog.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/hangar_screen.dart';
import 'package:shootingstar/ui/reward_popup.dart';

void main() {
  test('receipts show capped actual awards and typed supply without aliasing stock', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Profile.load();
    p.credits = 9999997;
    final capped = RewardSnapshot(p);
    p.mail.add(RewardMail('m', '검사', credits: 30));
    expect(p.openMail(const ['m']), isTrue);
    expect(capped.earned(p).singleWhere((e) => e.name == '츄르').amount, 2);
    p.gearKeys = 1;
    final box = RewardSnapshot(p);
    expect(p.openPartBox(math.Random(3)), hasLength(3));
    final parts = box.earned(p);
    expect(parts.every((e) => e.part != null), isTrue);
    expect(parts.fold(0, (n, e) => n + e.amount), 3);
    final chick = RewardSnapshot(p);
    p.rescueChick(0, night: true);
    expect(chick.earned(p).single.amount, 2);
    expect(chick.earned(p).single.asset, contains('pet_1'));
    p.dispose();
  });
  for (final size in [
    const Size(360, 639),
    const Size(360, 640),
    const Size(360, 779),
    const Size(360, 800),
  ]) {
    for (final scale in [1.0]) {
      testWidgets('detail, pets, daily and earned receipts at $size / $scale', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final p = await Profile.load();
        p.credits = 5000;
        p.blueprints = 100;
        p.grantItem(0);
        p.grantItem(0);
        final inventoryIds = p.inventory.map((g) => g.id).toList();
        final equipped = [...p.equippedGear];
        final app = ShootingstarApp(
          profile: p,
        ).build(tester.element(find.byType(View).first)) as MaterialApp;

        Future<void> mount(Widget child) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            MaterialApp(
              theme: app.theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: child,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        Future<void> reveal(Finder finder) => revealUi(tester, finder);

        Future<void> tap(Finder finder) async {
          await reveal(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // growing gear in the hangar leaves the legacy GearItem stock alone
        await mount(HangarPage(profile: p));
        final cost = PartKit.price(p.kit.level(KitPlace.nose));
        await tap(find.byKey(const Key('hangar-slot-nose')));
        await tap(find.byKey(const Key('hangar-main')));
        expect(p.kit.level(KitPlace.nose), 2);
        expect(p.credits, 5000 - cost);
        expect(p.inventory.map((g) => g.id).toList(), inventoryIds);

        await p.save();
        final restored = await Profile.load();
        expect(restored.inventory.map((g) => g.id).toList(), inventoryIds);
        expect(restored.equippedGear, equipped);
        expect(restored.kit.level(KitPlace.nose), 2);
        await tester.pumpWidget(const SizedBox());
        p.dispose();
        restored.dispose();
      });
    }
  }
}
