import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';


import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/house_tree.dart';
import 'package:shootingstar/ui/components.dart';
import 'package:shootingstar/ui/campaign_selector.dart';

import 'ui_actions.dart';


void main() {
  for (final size in [
    const Size(360, 639),
    const Size(360, 640),
    const Size(360, 779),
    const Size(360, 800),
  ]) {
    for (final scale in [1.0]) {
      testWidgets(
        'command screens preserve actions and fixed pages $size / $scale',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          SharedPreferences.setMockInitialValues({});
          final p = await Profile.load();
          p.onboarded = true;
          p.soundEnabled = false;
          p.credits = 10000;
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

          Finder action(String name) => find.byWidgetPredicate(
            (w) => w is GameActionButton && w.label == name,
          );
          final inventory = jsonEncode(
            p.inventory.map((g) => g.toJson()).toList(),
          );
          // v12.4.3: the research tab (TalentScreen) is the module workshop;
          // the old per-branch research slot purchases no longer exist.
          p.clearedStages.add(0);
          await mount(Scaffold(body: CampaignSelector(profile: p)));
          await tapUi(tester, find.byKey(const ValueKey('house-node-1')));
          expect(find.byType(GameDialog), findsOneWidget);
          expect(find.byType(GamePages), findsWidgets);
          expect(
            find.descendant(
              of: find.byType(GameDialog).evaluate().isNotEmpty
                  ? find.byType(GameDialog)
                  : find.byType(Scaffold).last,
              matching: find.byType(ListView),
            ),
            findsNothing,
          );
          await tapUi(tester, action('수호묘 출동!'));
          expect(p.selectedStage, 1);
          final locked = tester.widget<HouseNode>(
            find.byKey(const ValueKey('house-node-2')),
          );
          expect(locked.available, isFalse);
          expect(tester.takeException(), isNull);
          expect(
            jsonEncode(p.inventory.map((g) => g.toJson()).toList()),
            inventory,
          );
          await p.save();
          final q = await Profile.load();
          expect(q.selectedStage, 1);
          expect(
            jsonEncode(q.inventory.map((g) => g.toJson()).toList()),
            inventory,
          );
          await tester.pumpWidget(const SizedBox());
          p.dispose();
          q.dispose();
        },
      );
    }
  }
}
