import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/ui/content_hub.dart';

/// The nest: a chick's details show below its slot, without a popup.
void main() {
  Future<Profile> load(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 779);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    return Profile.load();
  }

  testWidgets('a pet slot shows its details below without a popup', (
    tester,
  ) async {
    final p = await load(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(body: ContentHub(profile: p, initialPage: 2)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('pet-detail')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pet-slot-1')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Dialog), findsNothing);
    expect(find.byKey(const ValueKey('pet-detail-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
