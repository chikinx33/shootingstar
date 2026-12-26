import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cat_gear.dart';
import '../data/ship_modules.dart';
import 'dot_screen.dart';
import 'town_art.dart';

/// The pictures of the rooftop hangar (tools/pixel_art/hangar.py): the roof,
/// the box and the cat, and the craft drawn twice as fine as in battle, one
/// picture for every part.
abstract final class HangarArt {
  static const root = 'hangar_v16/';
  static Map<String, List<double>> _craft = const {}, _props = const {};
  static Future<void>? _loading;

  static String roof(bool night) => '${root}roof_${night ? 'night' : 'day'}';

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      Future<Map<String, List<double>>> book(String name) async => {
        for (final e in (jsonDecode(
          await rootBundle.loadString('assets/art/$root$name.json'),
        ) as Map).entries)
          e.key as String: [
            for (final v in e.value as List) (v as num).toDouble(),
          ],
      };
      final books = await Future.wait([book('craft'), book('props')]);
      _craft = books[0];
      _props = books[1];
      TownArt.revision.value++;
    } catch (_) {
      _loading = null; // the roof stays empty until it is asked for again
    }
  }

  static final _sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  static void _draw(
    Canvas c,
    ui.Image? sheet,
    List<double>? at,
    double x,
    double y,
    Paint? paint,
  ) {
    if (sheet == null || at == null) return;
    c.drawImageRect(
      sheet,
      Rect.fromLTWH(at[0], at[1], at[2], at[3]),
      Rect.fromLTWH(x, y, at[2], at[3]),
      paint ?? _sharp,
    );
  }

  /// A part of the craft whose centre is at ([x], [y]), in picture dots.
  static void layer(Canvas c, String name, double x, double y, {Paint? paint}) {
    final at = _craft[name];
    if (at == null) return;
    _draw(c, TownArt.picture('${root}craft'), at, x - at[4], y - at[5], paint);
  }

  static void prop(Canvas c, String name, double x, double y, {Paint? paint}) =>
      _draw(c, TownArt.picture('${root}props'), _props[name], x, y, paint);

  static Size? size(String name) {
    final at = _props[name];
    return at == null ? null : Size(at[2], at[3]);
  }

  /// The picture of a piece, 27 by 20 dots at most (small: 18 by 13).
  static String gear(CatGearItem item, {bool small = false}) =>
      '${small ? 'small' : 'big'}-${item.slot.name}-${item.set}';
  static String part(ModulePart part, {bool small = false}) {
    final kind = switch (part.category) {
      PartCategory.missile => 'missile',
      PartCategory.support => part.id,
      _ when part.id == 'mortar_cat' => 'mortar',
      _ => 'gun',
    };
    return '${small ? 'small' : 'big'}-$kind';
  }
}

/// One picture of the hangar's sheet in the middle of its box.
class HangarPicture extends StatelessWidget {
  const HangarPicture(this.name, {super.key, this.cells});
  final String name;

  /// Box in picture dots; fills the parent without it.
  final Size? cells;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: cells == null ? Size.infinite : cells! * Dots.cell,
    painter: _HangarPicturePainter(name),
  );
}

class _HangarPicturePainter extends CustomPainter {
  _HangarPicturePainter(this.name) : super(repaint: TownArt.revision);
  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    final of = HangarArt.size(name);
    if (of == null) return;
    canvas.save();
    canvas.scale(Dots.cell);
    HangarArt.prop(
      canvas,
      name,
      ((size.width / Dots.cell - of.width) / 2).roundToDouble(),
      ((size.height / Dots.cell - of.height) / 2).roundToDouble(),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HangarPicturePainter old) => old.name != name;
}
