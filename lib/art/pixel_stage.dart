import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/houses.dart';
import 'dot_screen.dart';

/// v14 (user 2026-12-26: the whole game becomes pixel art): a battle drawn on
/// a real [columns]-dot-wide screen and then enlarged with hard square dots.
///
/// [render] paints the field into that small picture. While it runs,
/// [active] is true and the shared drawing helpers (MenuArt, ShipSpriteArt,
/// PixelFx, PixelInk, FlightSceneArt) use the dot sprites of
/// `assets/art/pixel_v1` (drawn by `tools/pixel_art`), each placed on whole
/// dots and never turned or stretched. Text waits until the enlarged picture
/// is down and is set on half dots, so it stays readable.
///
/// Outside a battle (hangar, cards) the same craft are drawn straight onto
/// the dot screen, one sprite dot being [Dots.cell] wide.
abstract final class PixelStage {
  static const columns = 135;

  /// World units one dot covers (the field is 420 units wide).
  static const double cell = 420 / columns;
  static const font = 'Mulmaru';
  static const ink = Color(0xFF1A1236);

  /// Interface colours of the dot palette (tools/pixel_art/palette.py).
  static const bandEdge = Color(0xFF343A70), gold = Color(0xFFF4D048);
  static const life = Color(0xFF7FD46A), low = Color(0xFFE83A48);
  static const growth = Color(0xFF38C8F4);

  /// 구름's coat, on the arm of its long paw.
  static const catGrey = Color(0xFF7D86A8);
  static const _root = 'assets/art/pixel_v1/';

  /// How many dots one street picture is tall.
  static const streetRows = 360;

  static bool _active = false, _night = false;

  /// Seconds that drive the two-frame sprites of the picture being drawn.
  static double clock = 0;
  static bool get active => _active;
  static bool get night => _night;

  static ui.Image? _sheet, _bigSheet;
  static final _book = <String, _Sprite>{}, _bigBook = <String, _Sprite>{};
  static final _ground = <String, ui.Image>{};
  static Future<void>? _loading;
  static int _house = 0, _street = 0;

  /// The sprites are in.
  static bool get drawable => _sheet != null;

  /// The sprites and the ground last asked for are in.
  static bool get ready => _sheet != null && _ground.isNotEmpty;

  static Future<void> load() => _loading ??= _load();
  static Future<void> _load() async {
    try {
      final book = jsonDecode(
        await rootBundle.loadString('${_root}sprites.json'),
      ) as Map<String, dynamic>;
      for (final MapEntry(:key, :value) in book.entries) {
        _book[key] = _Sprite(value as List);
      }
      final big = jsonDecode(
        await rootBundle.loadString('${_root}titan.json'),
      ) as Map<String, dynamic>;
      for (final MapEntry(:key, :value) in big.entries) {
        _bigBook[key] = _Sprite(value as List);
      }
      await Future.wait([
        () async {
          _sheet = await _image('sprites');
        }(),
        () async {
          _bigSheet = await _image('titan');
        }(),
        loadHouse(0),
      ]);
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  static final _houseLoads = <String, Future<void>>{};

  /// Fetches the street and the house of [stageIndex], by day and by night.
  static Future<void> loadHouse(int stageIndex) {
    final names = [
      for (final time in const ['day', 'night']) ...[
        'street_${neighborhoodOf(stageIndex)}_$time',
        'house_${houseArt(stageIndex)}_$time',
        'fork_${neighborhoodOf(stageIndex)}_$time',
      ],
    ];
    return Future.wait([
      for (final name in names)
        _houseLoads[name] ??= () async {
          try {
            _ground[name] = await _image(name);
          } catch (_) {
            _houseLoads.remove(name);
          }
        }(),
    ]);
  }

  static Future<ui.Image> _image(String name) async {
    final data = await rootBundle.load('$_root$name.webp');
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  }

  // -------------------------------------------------------------- the screen

  static final _texts = <_StageText>[];

  /// Runs [body] on the small screen and lays it over [size] on [canvas].
  /// [body] draws in the same logical pixels it would without this wrapper.
  static void render(
    Canvas canvas,
    Size size, {
    bool night = false,
    int stage = 0,
    required void Function(Canvas) body,
  }) {
    if (size.isEmpty) return;
    final dot = size.width / columns, rows = (size.height / dot).ceil();
    final recorder = ui.PictureRecorder();
    final small = Canvas(recorder)..scale(1 / dot);
    _active = true;
    _night = night;
    _house = houseArt(stage);
    _street = neighborhoodOf(stage);
    _texts.clear();
    try {
      body(small);
    } finally {
      _active = false;
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(columns, rows);
    picture.dispose();
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, columns * 1.0, rows * 1.0),
      Rect.fromLTWH(0, 0, size.width, rows * dot),
      _dots,
    );
    image.dispose();
    for (final t in _texts) {
      t.paint(canvas, dot);
    }
    _texts.clear();
  }

  static final _dots = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  /// Runs [draw] in whole-dot coordinates, whatever [c]'s transform is;
  /// [draw] gets the dot nearest to the local point [at].
  static void _onDots(
    Canvas c,
    Offset at,
    void Function(double x, double y) draw,
  ) {
    final m = c.getTransform();
    final a = m[0], b = m[1], d = m[4], e = m[5], x = m[12], y = m[13];
    final det = (a * e - b * d) / unit;
    if (det.abs() < 1e-9) return;
    c.save();
    c.transform(
      Float64List(16)
        ..[0] = e / det
        ..[1] = -b / det
        ..[4] = -d / det
        ..[5] = a / det
        ..[10] = 1
        ..[12] = (d * y - e * x) / det / unit
        ..[13] = (b * x - a * y) / det / unit
        ..[15] = 1,
    );
    draw(
      ((a * at.dx + d * at.dy + x) / unit).roundToDouble(),
      ((b * at.dx + e * at.dy + y) / unit).roundToDouble(),
    );
    c.restore();
  }

  /// Canvas units one sprite dot covers: 1 on the stage's own small screen,
  /// a single dot of the app's screen elsewhere.
  static double get unit => _active ? 1 : Dots.dot;

  static bool has(String name) => _book.containsKey(name);

  /// Draws sprite [name] with its centre on the dot nearest [at]. [scale] is
  /// rounded to whole steps so every dot stays one size. [turn] is only for
  /// small things that fly any way they like (missiles).
  static bool sprite(
    Canvas c,
    String name,
    Offset at, {
    double time = 0,
    double scale = 1,
    double opacity = 1,

    /// 0..1 white-out (hit flash).
    double white = 0,
    Color? silhouette,
    double turn = 0,

    /// From the sheet of the grand merge, drawn twice as fine.
    bool big = false,
  }) {
    final s = (big ? _bigBook : _book)[name], sheet = big ? _bigSheet : _sheet;
    if (s == null || sheet == null) return false;
    if (opacity <= 0) return true;
    final f = s.at(time), k = math.max(1, scale.round()).toDouble();
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false
      ..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0));
    if (silhouette != null) {
      paint.colorFilter = ColorFilter.mode(silhouette, BlendMode.srcIn);
    } else if (white > 0) {
      paint.colorFilter = ColorFilter.mode(
        Colors.white.withValues(alpha: white.clamp(0.0, 1.0)),
        BlendMode.srcATop,
      );
    }
    _onDots(c, at, (x, y) {
      if (turn != 0) {
        c.translate(x, y);
        c.rotate(turn);
        x = y = 0;
      }
      c.drawImageRect(
        sheet,
        f.source,
        Rect.fromLTWH(
          x - f.cx * k,
          y - f.cy * k,
          f.source.width * k,
          f.source.height * k,
        ),
        paint,
      );
    });
    return true;
  }

  /// Draws a small dot picture into [box] at the largest whole number of
  /// dots per dot that fits.
  static void image(
    Canvas c,
    ui.Image im,
    Rect box, {
    double opacity = 1,
    Color? tint,
  }) {
    if (opacity <= 0) return;
    final m = c.getTransform();
    final zoom = math.sqrt(m[0] * m[0] + m[1] * m[1]) / unit;
    final w = im.width.toDouble(), h = im.height.toDouble();
    final fit = math.min(box.width * zoom / w, box.height * zoom / h);
    final k = math.max(1, (fit * 1.15).floor()).toDouble();
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false
      ..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0));
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(tint, BlendMode.srcIn);
    }
    _onDots(
      c,
      box.center,
      (x, y) => c.drawImageRect(
        im,
        Rect.fromLTWH(0, 0, w, h),
        Rect.fromLTWH(
          x - (w * k / 2).round(),
          y - (h * k / 2).round(),
          w * k,
          h * k,
        ),
        paint,
      ),
    );
  }

  /// Draws [name] outside the stage, every dot [dot] logical pixels wide.
  static void picture(Canvas c, String name, Offset centre, double dot) {
    final s = _book[name], sheet = _sheet;
    if (s == null || sheet == null) return;
    final f = s.frames.first.source;
    c.drawImageRect(
      sheet,
      f,
      Rect.fromCenter(
        center: centre,
        width: f.width * dot,
        height: f.height * dot,
      ),
      _dots,
    );
  }

  static const shadowInk = Color(0x4D0B0A2A);

  /// A plain bar: dark frame, coloured fill. [width] is in world units.
  static void bar(
    Canvas c,
    Offset top,
    double width,
    double value,
    Color color, {
    int thick = 1,
  }) => _onDots(c, top, (x, y) {
    final w = math.max(4, (width / cell).round()), left = x - w ~/ 2;
    void box(double l, double t, double bw, double h, Color ink) => c.drawRect(
      Rect.fromLTWH(l, t, bw, h),
      Paint()
        ..isAntiAlias = false
        ..color = ink,
    );
    box(left - 1, y - 1, w + 2, thick + 2, ink);
    final v = value.clamp(0.0, 1.0);
    if (v <= 0) return;
    final fill = math.max(1, (w * v).round()).toDouble();
    box(left, y, fill, thick * 1.0, color);
    if (thick > 1) {
      box(left, y, fill, 1, Color.lerp(color, Colors.white, .45)!);
    }
  });

  /// Queues [text], centred at [at], to be set over the finished picture.
  /// One step of [size] is the font's own 12 half dots.
  static void text(
    Canvas c,
    String text,
    Offset at,
    Color color, {
    double opacity = 1,
    int size = 1,
  }) {
    if (opacity <= 0 || text.isEmpty) return;
    final m = c.getTransform();
    _texts.add(
      _StageText(
        text,
        m[0] * at.dx + m[4] * at.dy + m[12],
        m[1] * at.dx + m[5] * at.dy + m[13],
        color.withValues(alpha: color.a * opacity.clamp(0.0, 1.0)),
        size,
      ),
    );
  }

  /// The pixel typeface at a whole number of half dots on a [width]-wide
  /// field (widgets laid over the battle use it too).
  static TextStyle type(double width, Color color, {int size = 1}) {
    final half = width / columns / 2;
    return TextStyle(
      fontFamily: font,
      fontFamilyFallback: const ['Mulmaru'],
      fontSize: 12 * half * size,
      height: 1,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
      color: color,
      shadows: [
        for (final (x, y) in const [
          (-1.0, 0.0),
          (1.0, 0.0),
          (0.0, -1.0),
          (0.0, 1.0),
          (1.0, 1.0),
          (-1.0, 1.0),
        ])
          Shadow(
            color: ink.withValues(alpha: color.a),
            offset: Offset(x, y) * half * size.toDouble(),
          ),
      ],
    );
  }

  // -------------------------------------------------------------- the ground

  /// The street (or, for the boss, the house) across the whole flyable field;
  /// [left] is the field's left edge on [c] in world units.
  static bool ground(
    Canvas c,
    double left,
    double height, {
    required double scroll,
    required bool houseMap,
    double time = 0,
    int forkTile = -1,
  }) {
    final image =
        _ground['${houseMap ? 'house_$_house' : 'street_$_street'}_${_night ? 'night' : 'day'}'];
    if (image == null) return false;
    final w = image.width.toDouble(), h = image.height.toDouble();
    final source = Rect.fromLTWH(0, 0, w, h);
    final rows = (height / cell).ceil();
    _onDots(c, Offset(left, 0), (x, _) {
      if (houseMap) {
        // the lawn above the house shows only on tall phones
        final y = rows >= h ? 0.0 : -((h - rows) * .4).roundToDouble();
        c.drawImageRect(image, source, Rect.fromLTWH(x, y, w, h), _dots);
        if (rows > h) {
          // taller than the picture: its last rows are plain road
          c.drawImageRect(
            image,
            Rect.fromLTWH(0, h - 40, w, 40),
            Rect.fromLTWH(x, h, w, rows - h),
            _dots,
          );
        }
      } else {
        final gone = (scroll / cell).roundToDouble();
        final fork = _ground['fork_${_street}_${_night ? 'night' : 'day'}'];
        for (var i = (gone / h).ceil(); gone - h * i < rows; i--) {
          c.drawImageRect(
            i == forkTile ? fork ?? image : image,
            source,
            Rect.fromLTWH(x, gone - h * i, w, h),
            _dots,
          );
        }
      }
      // two cloud shadows drift over the roofs
      for (var i = 0; i < 2; i++) {
        final f = _book['cloud']!.frames[i * 2];
        final travel = rows + 260.0;
        final y = ((time * 9 + i * 190) % travel - 80).roundToDouble();
        c.drawImageRect(
          _sheet!,
          f.source,
          Rect.fromLTWH(
            x + 14 + i * 70,
            y,
            f.source.width * 2,
            f.source.height * 2,
          ),
          Paint()
            ..filterQuality = FilterQuality.none
            ..isAntiAlias = false
            ..colorFilter = ColorFilter.mode(
              Color(_night ? 0x26060A24 : 0x1C2A2850),
              BlendMode.srcIn,
            ),
        );
      }
    });
    return true;
  }

  /// The bank of clouds that hides the street/house swap ([cover] 1 = full).
  static void cloudVeil(Canvas c, Size size, double cover, double time) {
    if (cover <= 0) return;
    final m = c.getTransform();
    final rows = (size.height * m[5]).ceil();
    final tint = _night
        ? const ColorFilter.mode(Color(0xFF8C94D8), BlendMode.modulate)
        : null;
    final base = _night ? const Color(0xFF8A90C8) : const Color(0xFFE6F4F6);
    _onDots(c, Offset.zero, (x, y) {
      c.drawRect(
        Rect.fromLTWH(x, y, columns * 1.0, rows * 1.0),
        Paint()
          ..color = base.withValues(alpha: (cover * 1.6 - .6).clamp(0.0, 1.0)),
      );
      final paint = Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false;
      if (tint != null) paint.colorFilter = tint;
      const puffs = 26;
      final travel = rows + 60.0;
      for (var i = 0; i < puffs; i++) {
        // puffs join one by one as the veil closes
        if (cover * puffs * 1.15 < i) break;
        final f = _book['cloud']!.frames[i % 3];
        final px = (i * 53 % (columns + 40)) - 40.0;
        final speed = 70 + i % 4 * 22;
        final py = ((i * 97 + time * speed) % travel - 50).roundToDouble();
        c.drawImageRect(
          _sheet!,
          f.source,
          Rect.fromLTWH(x + px, y + py, f.source.width, f.source.height),
          paint,
        );
      }
    });
  }

  // --------------------------------------------------------------- the craft

  static const _shipOrder = [
    'missile_l',
    'missile_r',
    'wing_l',
    'wing_r',
    'flame_base',
    'base',
    'flame_l',
    'flame_r',
    'engine_l',
    'engine_r',
    'gun_l',
    'gun_r',
    'nose',
    'armor',
    'canopy',
    'shield',
    'rear_gun',
  ];
  /// The place on the craft (KitPlace.id) that decides how a layer looks.
  static const placeOf = {
    'nose': 'nose',
    'armor': 'armor',
    'wing_l': 'wings',
    'wing_r': 'wings',
    'engine_l': 'engines',
    'engine_r': 'engines',
    'gun_l': 'W1',
    'gun_r': 'W1',
    'missile_l': 'W2',
    'missile_r': 'W2',
    'rear_gun': 'W3',
    'shield': 'S1',
  };

  /// What a craft wears when nobody says otherwise.
  static String stock(int hull, String place) => switch (place) {
    'W1' => 'vulcan',
    'W2' => 'fish',
    'W3' => 'mortar',
    'S1' => 'shield',
    _ => const ['sunshine', 'night', 'bloom'][hull.clamp(0, 2)],
  };

  /// What the robot of the grand merge is made of, back to front
  /// (tools/pixel_art/titan.py).
  static const titanOrder = [
    'wings',
    'missile_l',
    'missile_r',
    'tail',
    'rear_gun',
    'legs',
    'body',
    'shield',
    'gun_l',
    'gun_r',
    'arm_l',
    'arm_r',
    'head',
  ];

  /// The place on the craft whose piece a part of the robot is made from.
  static const _titanPlace = {
    'wings': 'wings',
    'tail': 'engines',
    'legs': 'engines',
    'body': 'armor',
    'arm_l': 'armor',
    'arm_r': 'armor',
    'head': 'nose',
  };

  /// Draws the robot with its cockpit at [at]. [shift] moves one piece by
  /// local units, or leaves it out with null; [flash] whitens one. Arms in
  /// [bare] have sent their paw off.
  static void titan(
    Canvas c,
    int hull,
    Offset at, {
    double time = 0,
    bool big = false,
    Map<String, String> look = const {},
    Set<String> hidden = const {},
    Set<String> bare = const {},
    Offset? Function(String id)? shift,
    double Function(String id)? flash,
    double opacity = 1,
    Color? silhouette,
  }) {
    for (final id in titanOrder) {
      if (hidden.contains(id)) continue;
      final by = shift == null ? Offset.zero : shift(id);
      if (by == null) continue;
      final place = _titanPlace[id] ?? placeOf[id]!;
      final piece = bare.contains(id) ? id.replaceFirst('arm', 'stub') : id;
      final name = 'titan$hull-$piece@';
      final book = big ? _bigBook : _book;
      final was = '$name${look[place]}';
      sprite(
        c,
        book.containsKey(was) ? was : '$name${stock(hull, place)}',
        at + by,
        time: time,
        opacity: opacity,
        white: flash?.call(id) ?? 0,
        silhouette: silhouette,
        big: big,
      );
    }
  }

  /// Draws the cat's craft from [layers] (part id → where its ship centre is
  /// and how solid it is) at [side] local units per ship canvas.
  static void craft(
    Canvas c,
    int hull,
    Map<String, (Offset, double)> layers,
    double side, {
    double time = 0,
    double flash = 0,
    Map<String, String> look = const {},
  }) {
    final m = c.getTransform();
    final wide = side * math.sqrt(m[0] * m[0] + m[1] * m[1]) / unit;
    var scale = wide / (78 / cell);
    if (!_active) {
      // in menus the whole craft (34 by 40 dots) leaves room round itself
      scale = math.max(1, (wide / 38).round()).toDouble();
      if (scale >= 4) scale -= scale % 2;
    }
    for (final id in _shipOrder) {
      final layer = layers[id];
      if (layer == null) continue;
      var name = 'ship$hull-$id';
      final place = placeOf[id];
      if (place != null) {
        final was = '$name@${look[place]}';
        name = _book.containsKey(was) ? was : '$name@${stock(hull, place)}';
      }
      sprite(
        c,
        name,
        layer.$1,
        time: time,
        scale: scale,
        opacity: layer.$2,
        white: flash,
      );
    }
  }
}

class _Sprite {
  _Sprite(List data)
    : fps = (data.first as num).toDouble(),
      frames = [
        for (final f in data.skip(1).cast<List>()) _Frame(f.cast<num>()),
      ];
  final double fps;
  final List<_Frame> frames;
  _Frame at(double time) =>
      frames[((time * fps).floor() % frames.length + frames.length) %
          frames.length];
}

class _Frame {
  _Frame(List<num> f)
    : source = Rect.fromLTWH(
        f[0].toDouble(),
        f[1].toDouble(),
        f[2].toDouble(),
        f[3].toDouble(),
      ),
      cx = f[4].toDouble(),
      cy = f[5].toDouble();
  final Rect source;
  final double cx, cy;
}

class _StageText {
  _StageText(this.text, this.x, this.y, this.color, this.size);
  final String text;
  final double x, y;
  final Color color;
  final int size;

  void paint(Canvas canvas, double dot) {
    final half = dot / 2;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: PixelStage.type(dot * PixelStage.columns, color, size: size),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    double snap(double v) => (v / half).roundToDouble() * half;
    painter.paint(
      canvas,
      Offset(
        snap(x * dot - painter.width / 2),
        snap(y * dot - painter.height / 2),
      ),
    );
    painter.dispose();
  }
}
