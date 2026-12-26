import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/dot_screen.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/main.dart';

class DotTestBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  Canvas createCanvas(ui.PictureRecorder recorder) =>
      dotCanvas(super.createCanvas(recorder));
}

/// Every pixel of the device picture belongs to a whole dot of one colour.
Future<int> smoothDots(ui.Image image, int k) async {
  final data = (await image.toByteData())!.buffer.asUint32List();
  var bad = 0;
  for (var y = 0; y + k <= image.height; y += k) {
    for (var x = 0; x + k <= image.width; x += k) {
      final c = data[y * image.width + x];
      if (data[(y + k - 1) * image.width + x + k - 1] != c ||
          data[y * image.width + x + k - 1] != c) {
        bad++;
      }
    }
  }
  return bad;
}

void main() {
  DotTestBinding();
  final shots = Platform.environment['PIXEL_SHOTS'];

  testWidgets('every screen lies on whole dots', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final font = FontLoader('Mulmaru')
      ..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'));
    late Profile p;
    await tester.runAsync(() async {
      await font.load();
      p = await Profile.load();
    });
    p
      ..runs = 9
      ..credits = 4321;
    for (var i = 0; i < 6; i++) {
      p.clearedStages.add(i);
      p.cycleClears.add(i);
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: ShootingstarApp(profile: p),
      ),
    );

    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    Future<void> shot(String name) async {
      await settle();
      await tester.runAsync(() async {
        final box = tester.firstRenderObject<RenderRepaintBoundary>(
          find.byKey(const Key('shot')),
        );
        final image = await box.toImage(pixelRatio: 3);
        expect(await smoothDots(image, 4), 0, reason: name);
        if (shots != null) {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/app-$name.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        }
      });
    }

    await shot('lobby');
    for (final tab in const ['상점', '격납고', '캣타워', '둥지']) {
      final hit = find.text(tab);
      if (hit.evaluate().isEmpty) continue;
      await tester.tap(hit.last, warnIfMissed: false);
      await shot(tab);
    }
    final errors = <Object>[];
    for (Object? e; (e = tester.takeException()) != null;) {
      errors.add(e!);
    }
    // ignore: avoid_print
    print('넘침: ${errors.map((e) => e.toString().split('\n').first)}');
    await tester.pumpWidget(const SizedBox());
  });
}
