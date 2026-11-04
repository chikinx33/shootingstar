import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/art/pixel_fx.dart';
import 'package:shootingstar/art/raster_assets.dart';
import 'package:shootingstar/game/battle_painter.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/game/pixel_shots.dart';

Future<Uint8List> pixels(GameEngine game, bool reduced) async {
  final recorder = ui.PictureRecorder(), canvas = ui.Canvas(recorder);
  BattlePainter(
    game,
    reducedEffects: reduced,
  ).paint(canvas, const ui.Size(420, 720));
  final picture = recorder.endRecording(),
      image = await picture.toImage(420, 720);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (Platform.environment['CACHE_CAPTURE'] == '1') {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('.local/pixel-fx/render-$reduced.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  }
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

GameEngine field() => GameEngine(
  stageIndex: 0,
  shipIndex: 0,
  attackLevel: 0,
  hullLevel: 0,
  magnetLevel: 0,
  equipmentIndex: 0,
);

int changed(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < a.length; i += 4) {
    if ((a[i] - b[i]).abs() + (a[i + 1] - b[i + 1]).abs() > 24) n++;
  }
  return n;
}

void main() {
  test('every bullet shape, colour and size the game asks for is baked', () {
    final atlas =
        jsonDecode(File('assets/art/fx_v15/fx_atlas.json').readAsStringSync())
            as Map<String, dynamic>;
    final effects = (atlas['effects'] as Map<String, dynamic>).keys.toSet();
    for (final shape in PixelShape.values) {
      for (final color in [
        PixelShots.gold,
        PixelShots.cyan,
        PixelShots.pink,
        PixelShots.violet,
        PixelShots.orange,
        PixelShots.green,
        PixelShots.red,
      ]) {
        for (final size in [6.0, 15.0, 24.0, 40.0, 90.0]) {
          expect(effects, contains(PixelShots.sprite(shape, size, color).$1));
        }
      }
    }
    expect(PixelFx.tone(const ui.Color(0xFFFF9855)), 'orange');
    expect(PixelFx.tone(const ui.Color(0xFF65E7FF)), 'cyan');
    expect(PixelFx.tone(const ui.Color(0xFF95F7AB)), 'green');
  });

  testWidgets(
    'pixel bullets and gems draw on the field without touching game state',
    (tester) async {
      await tester.runAsync(() async {
        await RasterAssets.load();
        expect(PixelFx.ready, isTrue);
        for (final reduced in [false, true]) {
          final empty = field();
          final base = await pixels(empty, reduced);
          final game = field();
          for (var i = 0; i < 26; i++) {
            game.crystals.add(
              game.position +
                  ui.Offset((i % 6 - 3) * 61.0, (i ~/ 6 - 2) * 73.0),
            );
          }
          for (var i = 0; i < 42; i++) {
            final kind = [0, 4, 1, 19, 18, 23][i % 6];
            final angle = i * .47;
            game.shots.add(
              Shot(
                game.position +
                    ui.Offset((i % 6 - 3) * 52.0, (i ~/ 6 - 3) * 64.0),
                ui.Offset(math.cos(angle), math.sin(angle)) *
                    (i == 0 ? 0 : 85),
                1,
                kind,
                radius: i % 3 + 3.0,
                weapon: ['gun', 'soul', 'fire'][(i ~/ 6) % 3],
              )..age = .35,
            );
          }
          final before = jsonEncode(game.checkpoint());
          final drawn = await pixels(game, reduced);
          expect(changed(base, drawn), greaterThan(4000));
          expect(jsonEncode(game.checkpoint()), before);
        }
        // a crowded screen still draws in batches
        final crowded = field();
        for (var i = 0; i < 700; i++) {
          crowded.shots.add(
            Shot(
              crowded.position + ui.Offset((i % 35 - 17) * 11.0, -300 + i / 3),
              const ui.Offset(0, -100),
              1,
              4,
              radius: 2 + i / 300,
            ),
          );
        }
        await pixels(crowded, false);
      });
    },
  );
}
