import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/ui/components.dart';


void main() {
  testWidgets('last fixed page shrinks to visible content', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => GameDialog(
                  title: '높이 검사',
                  child: Column(
                    children: [
                      for (var i = 0; i < 9; i++)
                        SizedBox(height: 100, child: Text('항목 $i')),
                    ],
                  ),
                ),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    final panel = find.byKey(const Key('game-dialog-panel'));
    final first = tester.getSize(panel).height;
    for (var i = 0; i < 5; i++) {
      final next = find.byKey(const Key('game-page-next'));
      if (tester.widget<IconButton>(next).onPressed == null) break;
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    expect(tester.getSize(panel).height, lessThan(first - 100));
    expect(find.text('항목 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
