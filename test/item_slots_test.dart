import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/item_slots.dart';
import 'package:shootingstar/ui/catalog_screens.dart';
import 'package:shootingstar/ui/ship_hangar.dart';
import 'package:shootingstar/ui/evolution_codex.dart';

void main() {
  for (final size in [
    const Size(360, 639),
    const Size(360, 640),
    const Size(360, 779),
    const Size(360, 800),
  ]) {
    for (final scale in [1.0]) {
      testWidgets('3+ column slots and real supply/gear details $size $scale', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final p = Profile.developerCopy(await Profile.load());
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
              home: Scaffold(body: child),
            ),
          );
          await tester.pumpAndSettle();
        }

        // v12.8.1 the supply tab is a shelf of big crate cards, v12.10 the
        // weapon tab is the airframe slot screen and v12.15 the exchange is
        // product cards, so none is a slot grid. v13: the shop is a starter
        // card over two-column product cards and the chicks a fixed 3 x 3.

        for (final (child, prepare) in <(Widget, Future<void> Function()?)>[
          (ShipHangar(profile: p), null),
          (const EvolutionCodex(), null),
        ]) {
          await mount(child);
          await prepare?.call();
          final slots = find.byType(GameItemSlot);
          expect(slots.evaluate().length, greaterThanOrEqualTo(3));
          final a = tester.getRect(slots.at(0)),
              b = tester.getRect(slots.at(1)),
              c = tester.getRect(slots.at(2));
          expect(a.top, b.top);
          expect(b.top, c.top);
          expect(a.right, lessThan(b.left));
          expect(c.right, lessThanOrEqualTo(size.width));
          expect(tester.takeException(), isNull);
        }
        // The shop opens on the box of parts.
        await mount(SupplyShop(profile: p));
        await tester.tap(find.text('상자'));
        await tester.pumpAndSettle();
        final owned = p.kit.owned;
        await tester.tap(find.byKey(const Key('open-part-box')));
        await tester.pumpAndSettle();
        expect(p.kit.owned, owned + 3);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        p.dispose();
      });
    }
  }
}
