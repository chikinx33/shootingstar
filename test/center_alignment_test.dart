import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/components.dart';
import 'package:shootingstar/ui/home.dart';

import 'ui_actions.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await (FontLoader(
      'Mulmaru',
    )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
  });
  for (final height in [639.0, 779.0, 800.0]) {
    for (final scale in [1.0]) {
      testWidgets(
        'shared centered guild, pages, painted decision and dialog $height/$scale',
        (tester) async {
          final size = Size(360, height);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          SharedPreferences.setMockInitialValues({});
          final p = await Profile.load();
          p.soundEnabled = false;
          final app = ShootingstarApp(
            profile: p,
          ).build(tester.element(find.byType(View))) as MaterialApp;
          Future<void> mount(Widget child) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: app.theme,
                builder: (c, w) => MediaQuery(
                  data: MediaQuery.of(c)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: w!,
                ),
                home: child,
              ),
            );
            await tester.pumpAndSettle();
          }

          await mount(
            Scaffold(
              body: Center(
                child: GameActionButton(
                  label: '상세 열기',
                  onPressed: () => showDialog<void>(
                    context: tester.element(find.byType(GameActionButton)),
                    builder: (_) => GameDialog(
                      title: '가운데 정렬 상세',
                      child: Column(
                        children: [
                          const GameSectionTitle('공통 제목'),
                          const Text(
                            '여러 줄의 설명도 콘텐츠 영역의 가운데에 맞춰서 표시합니다. 줄바꿈과 페이지 이동은 기존 방식으로 유지합니다.',
                            textAlign: TextAlign.center,
                          ),
                          GameActionButton(
                            label: '확인',
                            onPressed: () => Navigator.pop(
                              tester.element(find.byType(GameDialog)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('상세 열기'));
          await tester.pumpAndSettle();
          final panel = tester.getRect(
            find.byKey(const Key('game-dialog-panel')),
          );
          expect(
            tester.getCenter(find.text('가운데 정렬 상세')).dx,
            closeTo(panel.center.dx, .6),
          );
          final confirm = find.descendant(
            of: find.widgetWithText(GameActionButton, '확인'),
            matching: find.byType(FilledButton),
          );
          await revealUi(tester, confirm);
          expect(tester.getCenter(confirm).dx, closeTo(panel.center.dx, .6));
          expect(tester.takeException(), isNull);
          p.onboarded = true;
          p.reducedEffects = true;
          await mount(HomeScreen(profile: p));
          // the one big action stands in the middle
          expect(
            tester.getCenter(find.byKey(const Key('launch'))).dx,
            closeTo(360.0 / 2, .6),
          );
          expect(find.byTooltip('격납고'), findsNothing);
          expect(find.text('격납고'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          p.dispose();
        },
      );
    }
  }
}
