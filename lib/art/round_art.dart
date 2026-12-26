import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'town_art.dart';

/// The pictures of the places where everybody flies the same round
/// (tools/pixel_art/rounds.py), in picture dots.
abstract final class RoundArt {
  static const root = 'round_v16/', room = '${root}room';
  static const laundromat = '${root}laundromat';
  static Map<String, ui.Rect> _props = const {};
  static Future<void>? _loading;

  static final sharp = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final book = jsonDecode(
        await rootBundle.loadString('assets/art/${root}props.json'),
      ) as Map;
      _props = {
        for (final e in book.entries)
          e.key as String: ui.Rect.fromLTWH(
            (e.value[0] as num).toDouble(),
            (e.value[1] as num).toDouble(),
            (e.value[2] as num).toDouble(),
            (e.value[3] as num).toDouble(),
          ),
      };
      TownArt.revision.value++;
    } catch (_) {
      _loading = null;
    }
  }

  /// [name] with its top left corner at ([x], [y]).
  static void prop(ui.Canvas c, String name, double x, double y) {
    final at = _props[name], sheet = TownArt.picture('${root}props');
    if (at == null || sheet == null) return;
    c.drawImageRect(sheet, at, ui.Offset(x, y) & at.size, sharp);
  }
}
