import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dot_screen.dart';
import 'town_art.dart';

/// The pictures of the snack truck's alley and of the chicks' attic
/// (tools/pixel_art/alley.py), in picture dots.
abstract final class AlleyArt {
  static const root = 'alley_v16/';
  static Map<String, List<double>> _props = const {};
  static Future<void>? _loading;

  static String alley(bool night) => '${root}alley_${night ? 'night' : 'day'}';
  static String truck(bool night) => '${root}truck_${night ? 'night' : 'day'}';
  static String attic(bool night) => '${root}attic_${night ? 'night' : 'day'}';

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final book = jsonDecode(
        await rootBundle.loadString('assets/art/${root}props.json'),
      ) as Map;
      _props = {
        for (final e in book.entries)
          e.key as String: [
            for (final v in e.value as List) (v as num).toDouble(),
          ],
      };
      TownArt.revision.value++;
    } catch (_) {
      _loading = null; // the scene stays empty until it is asked for again
    }
  }

  static final sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  /// [name] with its left edge at [x] and its feet at [foot].
  static void stand(Canvas c, String name, double x, double foot) {
    final at = _props[name];
    if (at != null) prop(c, name, x, foot - at[3]);
  }

  static void prop(Canvas c, String name, double x, double y) {
    final at = _props[name], sheet = TownArt.picture('${root}props');
    if (at == null || sheet == null) return;
    c.drawImageRect(
      sheet,
      Rect.fromLTWH(at[0], at[1], at[2], at[3]),
      Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), at[2], at[3]),
      sharp,
    );
  }

  /// A whole picture file with its top left corner at ([x], [y]).
  static void picture(Canvas c, String file, double x, double y) {
    final image = TownArt.picture(file);
    if (image != null) c.drawImage(image, Offset(x, y), sharp);
  }

  /// The wall or sky of a scene [h] dots high: its foot is at the bottom,
  /// and wide screens see a little more of it on both sides.
  static void back(Canvas c, String file, double w, double h) {
    final image = TownArt.picture(file);
    if (image == null) return;
    final x = ((w - image.width) / 2).roundToDouble(), y = h - image.height;
    if (x > 0) {
      for (final (from, at) in [
        (0.0, 0.0),
        (image.width - 1.0, x + image.width),
      ]) {
        c.drawImageRect(
          image,
          Rect.fromLTWH(from, 0, 1, image.height.toDouble()),
          Rect.fromLTWH(at, y, x + 1, image.height.toDouble()),
          sharp,
        );
      }
    }
    c.drawImage(image, Offset(x, y), sharp);
  }
}

/// One picture of the sheet in the middle of its box.
class AlleyPicture extends StatelessWidget {
  const AlleyPicture(this.name, {super.key, required this.cells});
  final String name;
  final Size cells;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: cells * Dots.cell, painter: _AlleyPicturePainter(name));
}

class _AlleyPicturePainter extends CustomPainter {
  _AlleyPicturePainter(this.name) : super(repaint: TownArt.revision);
  final String name;

  @override
  void paint(Canvas c, Size size) {
    final at = AlleyArt._props[name];
    if (at == null) return;
    c.save();
    c.scale(Dots.cell);
    AlleyArt.prop(
      c,
      name,
      (size.width / Dots.cell - at[2]) / 2,
      (size.height / Dots.cell - at[3]) / 2,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_AlleyPicturePainter old) => old.name != name;
}
