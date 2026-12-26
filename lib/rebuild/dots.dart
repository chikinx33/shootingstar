import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Colours of the rebuild: cardboard, not navy boxes.
abstract final class Kraft {
  static const face = Color(0xFFE8BC80), shade = Color(0xFFD09A5C);
  static const lip = Color(0xFF9A6238), rib = Color(0xFFB87C48);
  static const tape = Color(0xFFFFF1D8), ink = Color(0xFF3A2028);
  static const soft = Color(0xFF7A4C38);
  static const cheese = Color(0xFFFF9F2A), cheeseLit = Color(0xFFFFC45A);
  static const cheeseLip = Color(0xFFB8502C);
  static const tomato = Color(0xFFE83A48), leaf = Color(0xFF3F8F58);
  static const white = Color(0xFFFFFFFF), dark = Color(0xFF1A1236);
}

class _Art {
  _Art(this.sheet, this.cells);
  final ui.Image sheet;

  /// Frames as [x, y, w, h, pivot x, pivot y]; the first entry is the rate.
  final List cells;
}

/// Sprites and letters on a 135-dot-wide field (letters on half dots).
class DotArt {
  final _book = <String, _Art>{};
  late final ui.Image yard, road;
  final _words = <(String, double, int), TextPainter>{};

  static Future<DotArt> load() async {
    final a = DotArt();
    Future<ui.Image> image(String path) async {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    }

    for (final base in const [
      'assets/art/pixel_v1/sprites',
      'assets/art/rebuild/proto',
    ]) {
      final sheet = await image('$base.webp');
      final book = jsonDecode(await rootBundle.loadString('$base.json')) as Map;
      book.forEach((k, v) => a._book[k as String] = _Art(sheet, v as List));
    }
    a.yard = await image('assets/art/pixel_v1/house_0_day.webp');
    a.road = await image('assets/art/pixel_v1/house_1_day.webp');
    return a;
  }

  static final _plain = Paint()..filterQuality = FilterQuality.none;
  static final _white = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Kraft.white, BlendMode.srcATop);
  static final _shadow = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0x55201840), BlendMode.srcIn);

  int frames(String name) => (_book[name]?.cells.length ?? 2) - 1;

  /// Draws [name] with its pivot on the whole dot nearest ([x], [y]).
  void put(
    Canvas c,
    String name,
    double x,
    double y, {
    int frame = 0,
    int zoom = 1,
    int turn = 0,
    bool flip = false,
    bool white = false,
    bool shadow = false,
  }) {
    final art = _book[name];
    if (art == null) return;
    final f = art.cells[1 + frame % (art.cells.length - 1)] as List;
    double n(int i) => (f[i] as num).toDouble();
    c.save();
    c.translate(x.roundToDouble(), y.roundToDouble());
    if (turn != 0) c.rotate(turn * math.pi / 2);
    if (flip) c.scale(-1, 1);
    if (zoom != 1) c.scale(zoom.toDouble());
    c.drawImageRect(
      art.sheet,
      Rect.fromLTWH(n(0), n(1), n(2), n(3)),
      Rect.fromLTWH(-n(4), -n(5), n(2), n(3)),
      white ? _white : (shadow ? _shadow : _plain),
    );
    c.restore();
  }

  Size size(String name) {
    final f = _book[name]!.cells[1] as List;
    return Size((f[2] as num).toDouble(), (f[3] as num).toDouble());
  }

  /// [name] by the middle of its picture instead of its pivot.
  void centre(Canvas c, String name, double x, double y, {int zoom = 1, int frame = 0, bool white = false}) {
    final f = _book[name]!.cells[1 + frame % frames(name)] as List;
    double n(int i) => (f[i] as num).toDouble();
    put(
      c,
      name,
      x + (n(4) - n(2) / 2).roundToDouble() * zoom,
      y + (n(5) - n(3) / 2).roundToDouble() * zoom,
      zoom: zoom,
      frame: frame,
      white: white,
    );
  }

  /// [name] turned by quarter turns about the middle of its picture.
  void centre2(Canvas c, String name, double x, double y, int turn, int zoom) {
    final s = size(name);
    c.save();
    c.translate(x.roundToDouble(), y.roundToDouble());
    if (turn != 0) c.rotate(turn * math.pi / 2);
    corner(c, name, -(s.width * zoom / 2).floorToDouble(), -(s.height * zoom / 2).floorToDouble(), zoom: zoom);
    c.restore();
  }

  /// [name] with its top left corner at ([x], [y]).
  void corner(Canvas c, String name, double x, double y, {int zoom = 1, bool shadow = false}) {
    final f = _book[name]!.cells[1] as List;
    put(c, name, x + (f[4] as num) * zoom, y + (f[5] as num) * zoom, zoom: zoom, shadow: shadow);
  }

  TextPainter _word(String s, double size, Color color) =>
      _words.putIfAbsent((s, size, color.toARGB32()), () {
        if (_words.length > 300) _words.clear();
        return TextPainter(
          text: TextSpan(
            text: s,
            style: TextStyle(
              fontFamily: 'Mulmaru',
              fontSize: size,
              height: 1.25,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      });

  double wide(String s, {bool big = false}) =>
      _word(s, big ? 24 : 12, Kraft.ink).width / 2;

  /// Letters: 12 or 24 half dots tall. [x], [y] are field dots; [align] is
  /// 0 left, .5 middle, 1 right.
  void say(
    Canvas c,
    String s,
    double x,
    double y, {
    bool big = false,
    Color color = Kraft.ink,
    double align = 0,
    Color? rim,
  }) {
    final size = big ? 24.0 : 12.0;
    c.save();
    c.scale(.5);
    final w = _word(s, size, color);
    final at = Offset(
      (x * 2 - w.width * align).roundToDouble(),
      (y * 2).roundToDouble(),
    );
    if (rim != null) {
      final r = _word(s, size, rim), k = big ? 2.0 : 1.0;
      for (final o in [
        Offset(-k, 0), Offset(k, 0), Offset(0, -k), Offset(0, k),
        Offset(-k, -k), Offset(k, -k), Offset(-k, k), Offset(k, k),
      ]) {
        r.paint(c, at + o);
      }
    }
    w.paint(c, at);
    c.restore();
  }

  // ------------------------------------------------- shapes in whole dots

  static final _fill = Paint()..isAntiAlias = false;
  static void box(Canvas c, double x, double y, double w, double h, Color col) =>
      c.drawRect(
        Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), w.roundToDouble(), h.roundToDouble()),
        _fill..color = col,
      );

  static final _discs = <int, Path>{}, _rings = <(int, int), Path>{};
  static void disc(Canvas c, double x, double y, double r, Color col) {
    final n = r.round();
    if (n <= 0) return;
    final p = _discs.putIfAbsent(n, () {
      final p = Path();
      for (var j = -n; j <= n; j++) {
        final w = math.sqrt(math.max(0, (n + .3) * (n + .3) - j * j)).floorToDouble();
        p.addRect(Rect.fromLTWH(-w, j.toDouble(), w * 2 + 1, 1));
      }
      return p;
    });
    _place(c, p, x, y, col);
  }

  static void ring(Canvas c, double x, double y, double r, Color col, {int thick = 1}) {
    final n = r.round();
    if (n <= 1) return;
    final p = _rings.putIfAbsent((n, thick), () {
      final p = Path();
      final lo = (n - thick + .3) * (n - thick + .3), hi = (n + .3) * (n + .3);
      for (var j = -n; j <= n; j++) {
        for (var i = -n; i <= n; i++) {
          final d = i * i + j * j;
          if (d > lo && d <= hi) p.addRect(Rect.fromLTWH(i.toDouble(), j.toDouble(), 1, 1));
        }
      }
      return p;
    });
    _place(c, p, x, y, col);
  }

  static void _place(Canvas c, Path p, double x, double y, Color col) {
    c.save();
    c.translate(x.roundToDouble(), y.roundToDouble());
    c.drawPath(p, _fill..color = col);
    c.restore();
  }

  /// A dotted line of whole dots.
  static void line(Canvas c, double x0, double y0, double x1, double y1, Color col, {int gap = 1, double size = 1}) {
    final n = math.max((x1 - x0).abs(), (y1 - y0).abs()).ceil();
    for (var i = 0; i <= n; i += gap) {
      final t = n == 0 ? 0.0 : i / n;
      box(c, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, size, size, col);
    }
  }

  /// A cardboard sheet. Only what can be pressed gets the thick [lip].
  static void board(
    Canvas c,
    Rect r, {
    double lip = 0,
    Color face = Kraft.face,
    Color shade = Kraft.shade,
    Color edge = Kraft.lip,
    bool ribs = true,
  }) {
    final x = r.left, y = r.top, w = r.width, h = r.height;
    // Notched corners, a dark foot, and the corrugated cut along the top.
    box(c, x + 1, y, w - 2, h + lip, Kraft.dark);
    box(c, x, y + 1, w, h + lip - 2, Kraft.dark);
    box(c, x + 1, y + 1, w - 2, h - 2 + lip, edge);
    box(c, x + 1, y + 1, w - 2, h - 2, face);
    box(c, x + 1, y + h - 3, w - 2, 2, shade);
    if (ribs) {
      box(c, x + 1, y + 1, w - 2, 3, Kraft.rib);
      for (var i = x + 2; i < x + w - 3; i += 4) {
        box(c, i, y + 2, 2, 1, Kraft.tape);
      }
    }
  }

  /// A strip of packing tape with torn ends.
  static void tape(Canvas c, double x, double y, double w, double h, {Color color = Kraft.tape}) {
    box(c, x, y, w, h, color);
    for (var j = 0.0; j < h; j += 2) {
      box(c, x - 1, y + j, 1, 1, color);
      box(c, x + w, y + j, 1, 1, color);
    }
  }
}
