import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/paw_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Mulmaru',
    )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
  });
  for (final height in [639.0, 779.0, 800.0]) {
    for (final scale in [1.0]) {
      testWidgets(
        'common ultimate controls and two synergy lines fit $height / $scale',
        (tester) async {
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
            seed: 17,
          );
          g.upgrades.clear();
          g.xpNeeded = 1e9;
          g.hp = g.maxHp = 100000;
          // the gauge alone takes three minutes of flight
          for (int i = 0; i < 9010; i++) {
            g.update(.02);
            g.enemies.clear();
            g.shots.clear();
            g.supplies.clear();
          }
          g.upgrades.addAll({'gun': 1, 'laser': 1, 'guardian': 3});
          g.passives['armor'] = 1;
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
          await tester.pump(const Duration(milliseconds: 32));
          final button = find.byKey(const Key('common-ultimate'));
          // v12.16: small round button riding beside the craft
          expect(g.ultimateReady, isTrue);
          expect(tester.widget<PawButton>(button).ready, isTrue);
          expect(tester.widget<PawButton>(button).onPressed, isNotNull);
          expect(tester.getSize(button), const Size(48, 48));
          final ignore = tester.widget<IgnorePointer>(
            find.descendant(of: button, matching: find.byType(IgnorePointer)),
          );
          expect(ignore.ignoring, isFalse);
          final field = tester.getRect(
            find.byKey(const Key('battle-playing-viewport')),
          );
          final action = tester.getRect(button);
          expect(action.top, greaterThanOrEqualTo(field.top));
          expect(action.bottom, lessThanOrEqualTo(field.bottom));
          expect(action.right, lessThanOrEqualTo(360.0));
          if (height == 779)
            await tester.tap(button);
          else
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump(const Duration(milliseconds: 32));
          // no button while the pieces come together
          expect(button, findsNothing);
          for (var i = 0; i < 120 && g.titanScene != null; i++) {
            await tester.pump(const Duration(milliseconds: 32));
          }
          expect(g.ultimateRemaining, greaterThan(0));
          await tester.pump(const Duration(milliseconds: 32));
          expect(tester.widget<PawButton>(button).onPressed, isNull);
          expect(tester.widget<PawButton>(button).firing, isTrue);
          // while firing (not ready) it lets drags pass through to steering
          expect(
            tester
                .widget<IgnorePointer>(
                  find.descendant(
                    of: button,
                    matching: find.byType(IgnorePointer),
                  ),
                )
                .ignoring,
            isTrue,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
          await tester.pump();
          expect(button, findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          p.dispose();
        },
      );
    }
  }
  testWidgets(
    'existing active pilots retain their own control and no common ultimate',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final p = await Profile.load();
      p.soundEnabled = false;
      final g = GameEngine(
        stageIndex: 0,
        shipIndex: 0,
        attackLevel: 0,
        hullLevel: 0,
        magnetLevel: 0,
        equipmentIndex: 0,
        pilot: 'yang',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(profile: p, engineFactory: () => g),
        ),
      );
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.byKey(const Key('common-ultimate')), findsNothing);
      expect(find.text('보호 자세'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      p.dispose();
    },
  );
}
