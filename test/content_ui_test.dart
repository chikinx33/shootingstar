import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/ui/content_hub.dart';

import 'ui_actions.dart';

void main() {
  testWidgets('pet feeding works inline at 360px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final p = await Profile.load();
    p.petFood = 100;
    // the chicks have a nest of their own
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: ContentHub(
            key: const Key('nest'),
            profile: p,
            initialPage: 2,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pet-detail')), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    final level = p.petLevels[0];
    await tapUi(tester, find.byKey(const Key('pet-feed')));
    await tester.pumpAndSettle();
    expect(p.petLevels[0], level + 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    p.dispose();
  });
}
