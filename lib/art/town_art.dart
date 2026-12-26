import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/houses.dart';

/// The pictures of the lobby's street (tools/pixel_art/town.py). Each one is
/// decoded the first time it is asked for; [revision] repaints the street.
abstract final class TownArt {
  static const root = 'assets/art/town_v16/';
  static final revision = ValueNotifier<int>(0);
  static final _pictures = <String, ui.Image>{};
  static final _asked = <String>{};
  static final _failed = <String, int>{};
  static Map<String, Rect> _props = const {};

  static String _tag(bool night) => night ? 'night' : 'day';
  static String back(int hood, bool night) => 'back_${hood}_${_tag(night)}';
  static String yard(int hood, bool night) => 'yard_${hood}_${_tag(night)}';
  static String front(int hood, bool night) => 'front_${hood}_${_tag(night)}';
  static String house(int stage, bool night) =>
      'house_${houseArt(stage)}_${_tag(night)}';

  /// The street round [stage], before the lobby is first shown.
  static Future<void> load(int stage, {bool night = false}) async {
    final hood = neighborhoodOf(stage);
    await Future.wait([
      _props.isEmpty ? _loadProps() : Future.value(),
      for (final name in [
        back(hood, night),
        yard(hood, night),
        front(hood, night),
        house(stage, night),
      ])
        _load(name),
    ]);
  }

  static Future<void> _loadProps() async {
    try {
      final book =
          jsonDecode(await rootBundle.loadString('${root}props.json')) as Map;
      _props = {
        for (final e in book.entries)
          e.key as String: Rect.fromLTWH(
            (e.value[0] as num).toDouble(),
            (e.value[1] as num).toDouble(),
            (e.value[2] as num).toDouble(),
            (e.value[3] as num).toDouble(),
          ),
      };
      await _load('props');
    } catch (_) {
      // the street stays without its small things
    }
  }

  static Future<void> _load(String name) async {
    if (!_asked.add(name)) return;
    try {
      final data = await rootBundle.load(
        name.contains('/') ? 'assets/art/$name.webp' : '$root$name.webp',
      );
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      _pictures[name] = (await codec.getNextFrame()).image;
      codec.dispose();
      revision.value++;
    } catch (_) {
      // asked for again with a later paint, but not for ever
      final times = _failed[name] = (_failed[name] ?? 0) + 1;
      if (times < 4) _asked.remove(name);
    }
  }

  /// [name], or null while it is still being decoded.
  static ui.Image? picture(String name) {
    final image = _pictures[name];
    if (image == null) _load(name);
    return image;
  }

  /// Decodes [name] ahead of its first paint.
  static Future<void> fetch(String name) => _load(name);

  static Rect? prop(String name) {
    if (_props.isEmpty) return null;
    return _props[name];
  }
}

/// One small picture of the street sheet at picture-dot size.
class TownPicture extends StatelessWidget {
  const TownPicture(this.name, {super.key, required this.cells});
  final String name;
  final Size cells;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: cells * (360 / 135),
    painter: _TownPicturePainter(name),
  );
}

class _TownPicturePainter extends CustomPainter {
  _TownPicturePainter(this.name) : super(repaint: TownArt.revision);
  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    final from = TownArt.prop(name), sheet = TownArt.picture('props');
    if (from == null || sheet == null) return;
    canvas.drawImageRect(
      sheet,
      from,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_TownPicturePainter old) => old.name != name;
}
