import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Mulmaru',
    )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
  });
  for (final height in [639.0, 779.0, 800.0]) {
    for (final scale in [1.0]) {
      testWidgets('skill decisions and selected HUD fit $height at $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(360, height);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final p = await Profile.load();
        p.onboarded = true;
        p.soundEnabled = false;
        final g = GameEngine(
          stageIndex: 0,
          shipIndex: 0,
          attackLevel: 0,
          hullLevel: 0,
          magnetLevel: 0,
          equipmentIndex: 0,
          armament: 'revolver',
          seed: 17,
        );
        // v12.4.1: the level-up only opens when a gem reaches the cat.
        g.xp = g.xpNeeded;
        g.crystals.add(g.position);
        g.update(.001);
        final app = ShootingstarApp(
          profile: p,
        ).build(tester.element(find.byType(View).first)) as MaterialApp;
        await tester.pumpWidget(
          MaterialApp(
            theme: app.theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: BattleScreen(profile: p, engineFactory: () => g),
          ),
        );
        // v12.7 skill cards deal in from the bottom over ~1.15 s.
        await tester.pump(const Duration(milliseconds: 1300));
        final card = find.byKey(Key('upgrade-${g.choices.first.id}'));
        await tester.ensureVisible(card);
        await tester.pump();
        expect(tester.getSize(card).height, greaterThanOrEqualTo(70));
        // the first touch only looks, the second takes the card
        await tester.tap(card);
        await tester.pump(const Duration(milliseconds: 32));
        await tester.tap(card);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2100));
        final hud = tester.getRect(find.byKey(const Key('battle-hud-panel')));
        final field = tester.getRect(
          find.byKey(const Key('battle-playing-viewport')),
        );
        expect(field.top, 0);
        expect(hud.top, field.top);
        expect(field.height, greaterThan(100));
        expect(g.choices, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        p.dispose();
      });
    }
  }
}
