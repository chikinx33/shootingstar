import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/town_art.dart';
import '../data/houses.dart';
import '../game/engine.dart' show Keep;
import 'cat_pictures.dart';
import 'game_theme.dart';

/// How a flight ends (docs/REBUILD_DESIGN.md 13.5 ⑤): not a table but the
/// yard. One by one the things come home, each lighting its star; the owner
/// comes out and notices nothing; the cat watches from the roof.
class ResultYard extends StatefulWidget {
  const ResultYard({
    super.key,
    required this.stage,
    required this.night,
    required this.hull,
    required this.win,
    required this.things,
    required this.kept,
    required this.foot,
    required this.live,
    this.stars = true,
    this.onStar,
    this.lives,
    this.onLife,
  });
  final int stage, hull;
  final bool night, win, stars;
  final List<Keep> things;

  /// Which of [things] stayed, one bit each.
  final int kept;

  /// Height of the board below the yard.
  final double foot;

  /// False: the end of the scene at once, without movement.
  final bool live;

  /// The cat's lives after a lost flight that took one (null: it took none).
  final int? lives;
  final VoidCallback? onLife;

  /// The nth star has lit up.
  final ValueChanged<int>? onStar;

  @override
  State<ResultYard> createState() => ResultYardState();
}

class ResultYardState extends State<ResultYard>
    with SingleTickerProviderStateMixin {
  static const _long = 600.0;
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 600),
  );
  int _lit = 0;

  @override
  void initState() {
    super.initState();
    TownArt.fetch(CatPictures.townName(widget.hull));
    TownArt.fetch(ResultScene.owner(widget.stage));
    if (!widget.live) {
      _clock.value = 30 / _long;
      return;
    }
    _clock
      ..addListener(_ring)
      ..forward();
  }

  bool _broke = false;
  void _ring() {
    if (!_broke &&
        widget.lives != null &&
        _clock.value * _long >= ResultScene.crack) {
      _broke = true;
      widget.onLife?.call();
    }
    if (!widget.win || !widget.stars) return;
    final n = ResultScene.landings(widget.kept)
        .where((at) => _clock.value * _long >= at + ResultScene.flight)
        .length;
    while (_lit < n) {
      widget.onStar?.call(_lit++);
    }
  }

  /// A tap anywhere: straight to the end of the scene.
  void skip() {
    final end = ResultScene.finish(widget.kept);
    if (_clock.isAnimating && _clock.value * _long < end) {
      _clock.forward(from: end / _long);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: skip,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: ResultScene(widget, _clock),
      ),
    ),
  );
}

class ResultScene extends CustomPainter {
  ResultScene(this.of, this.clock)
    : super(repaint: Listenable.merge([clock, TownArt.revision]));
  final ResultYard of;
  final Animation<double> clock;

  static String owner(int stage) => 'houses_v12/owner_${houseArt(stage)}';

  /// A thing falls for .45 s; its star needs [flight] to reach the sky.
  static const fall = .45, flight = .3;

  /// When each thing that stayed touches its mat.
  static List<double> landings(int kept) => [
    for (var i = 0, n = 0; i < 3; i++)
      if (kept >> i & 1 == 1) 1.1 + .55 * n++,
  ];

  /// When the lost life breaks.
  static const crack = 1.15;
  static double finish(int kept) => 1.9 + .55 * landings(kept).length;

  static final _sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  void _put(Canvas c, ui.Image? im, double x, double y, {double? cut}) {
    if (im == null) return;
    final w = im.width.toDouble(), h = math.min(cut ?? 999, im.height * 1.0);
    c.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, w, h),
      Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), w, h),
      _sharp,
    );
  }

  /// A small picture with its centre at ([x], [y]).
  void _prop(Canvas c, String name, double x, double y, {Paint? paint}) {
    final from = TownArt.prop(name), sheet = TownArt.picture('props');
    if (from == null || sheet == null) return;
    c.drawImageRect(
      sheet,
      from,
      Offset(
            (x - from.width / 2).roundToDouble(),
            (y - from.height / 2).roundToDouble(),
          ) &
          from.size,
      paint ?? _sharp,
    );
  }

  static void _cell(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    Color color,
  ) => c.drawRect(
    Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), w, h),
    Paint()
      ..isAntiAlias = false
      ..color = color,
  );

  static String picture(Keep keep, int beat) =>
      keep == Keep.fan ? 'fan-${beat % 2}' : keep.name;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * ResultYardState._long, beat = (t * 6).floor();
    final rows = size.height / Dots.cell;
    // the mats lie just above the board
    final mats = (rows - of.foot / Dots.cell - 11).floorToDouble();
    final up = mats - 235, night = of.night;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(Dots.cell);
    _cell(canvas, 0, 0, 135, rows, night ? GameTown.nightSky : GameTown.daySky);
    final hood = neighborhoodOf(of.stage), tag = night ? 'night' : 'day';
    _put(canvas, TownArt.picture(TownArt.back(hood, night)), 0, up);
    for (final (k, x, y, w, pace) in const [
      (0, 40, 95, 44, 5),
      (1, 100, 80, 30, 8),
    ]) {
      final drift = (x + w + beat ~/ pace) % (135 + w) - w;
      _prop(canvas, 'cloud-$k-$tag', drift + w / 2, y + up + 7);
    }
    _put(canvas, TownArt.picture(TownArt.yard(hood, night)), 0, 134 + up);
    _put(canvas, TownArt.picture(TownArt.house(of.stage, night)), 0, 124 + up);
    if (!of.win) {
      _cell(canvas, 0, 0, 135, rows, GameTown.unlit);
    }
    _roof(canvas, up, t, beat);
    _yard(canvas, mats, t, beat);
    if (of.win && of.stars) _stars(canvas, up, mats, t);
    if (of.lives case final left?) _hearts(canvas, mats, t, left);
    canvas.restore();
  }

  void _roof(Canvas c, double up, double t, int beat) {
    final hull = of.hull;
    if (!of.win) {
      // hurt cats hide: only ears and eyes
      _prop(c, 'hide-$hull', 68, 129 + up + (beat % 18 < 2 ? 1 : 0));
      return;
    }
    // a hop for every thing that comes home
    var hop = 0.0;
    for (final at in landings(of.kept)) {
      final p = (t - at) / .34;
      if (p > 0 && p < 1) hop = (math.sin(p * math.pi) * 9).roundToDouble();
    }
    final cat = TownArt.picture(CatPictures.townName(hull));
    if (cat != null) {
      final breath = hop == 0 && beat % 10 < 4 ? 1.0 : 0.0, y = 113 + up - hop;
      const cut = 30.0;
      final w = cat.width.toDouble(), h = cat.height.toDouble();
      for (final (from, high, dy) in [
        (cut, h - cut, 0.0),
        (0.0, cut, breath),
      ]) {
        c.drawImageRect(
          cat,
          Rect.fromLTWH(0, from, w, high),
          Rect.fromLTWH(15, y + from + dy, w, high),
          _sharp,
        );
      }
    }
    _prop(c, 'perch-$hull', 82, 129 + up);
  }

  void _yard(Canvas c, double mats, double t, int beat) {
    final kept = of.kept, land = landings(kept);
    double lane(int i) => 24.5 + i * 43;
    // a round nobody's things were at stake in has no mats either
    for (var i = 0; i < 3 && of.things.isNotEmpty; i++) {
      _prop(c, 'mat-$i', lane(i), mats);
    }
    final empty = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false
      ..colorFilter = const ColorFilter.mode(Kraft.hole, BlendMode.srcIn);
    // the owner first: they sit behind the things
    final out = finish(kept) - .35;
    if (of.win && !of.night && land.isNotEmpty && t > out) {
      final first = [0, 1, 2].firstWhere((i) => kept >> i & 1 == 1);
      final p = Curves.easeOutBack.transform(((t - out) / .4).clamp(0.0, 1.0));
      // the thing hides where the picture ends
      final high = 36 * p, x = lane(first) - 13;
      final nod = t > out + .4 && beat % 12 < 6 ? 1.0 : 0.0;
      c.save();
      c.clipRect(Rect.fromLTRB(0, 0, 135, mats - 10));
      _put(c, TownArt.picture(owner(of.stage)), x, mats - 1 - high + nod);
      c.restore();
      // a tune, not a word: they know nothing of the night's work
      final age = (t - out - .6) % 1.6;
      if (t > out + .6 && age < 1.1) {
        final nx = lane(first) + 15 + (age * 5).floor() % 2;
        final ny = mats - 36 - (age * 8).floorToDouble();
        for (final (dx, dy, w, h) in const [
          (0.0, 5.0, 3.0, 2.0),
          (2.0, 0.0, 1.0, 6.0),
          (2.0, 0.0, 4.0, 2.0),
        ]) {
          _cell(c, nx + dx - 1, ny + dy - 1, w + 2, h + 2, Kraft.dark);
        }
        for (final (dx, dy, w, h) in const [
          (0.0, 5.0, 3.0, 2.0),
          (2.0, 0.0, 1.0, 6.0),
          (2.0, 0.0, 4.0, 2.0),
        ]) {
          _cell(c, nx + dx, ny + dy, w, h, Kraft.tape);
        }
      }
    }
    if (of.win && of.night) _sleep(c, mats, beat);
    var n = 0;
    for (var i = 0; i < of.things.length && i < 3; i++) {
      final name = picture(of.things[i], beat), x = lane(i), y = mats - 9;
      if (kept >> i & 1 == 0) {
        _prop(c, name, x, y, paint: empty);
        continue;
      }
      final at = of.win ? land[n] : 0.0;
      n++;
      if (t < at - fall) continue;
      if (t < at) {
        final p = 1 - (at - t) / fall;
        final sway = math.sin(p * 9) * 4 * (1 - p);
        _prop(c, name, x + sway, y - (1 - p * p) * (mats * .8));
        continue;
      }
      final since = of.win ? t - at : 9.0;
      final hop = since < .3 ? math.sin(since / .3 * math.pi) * 5 : 0.0;
      _prop(c, name, x, y - hop.roundToDouble());
      if (since < .4) {
        final d = (since * 26).floorToDouble(), s = 3.0 - (since * 7).floor();
        for (final side in const [-1, 1]) {
          _cell(
            c,
            x + side * (9 + d) - s / 2,
            mats - 1 - d / 3,
            s + 1,
            s,
            GameTown.puff,
          );
        }
      }
    }
  }

  /// At night everybody sleeps through it.
  void _sleep(Canvas c, double mats, int beat) {
    final t = beat % 24;
    for (final start in const [0, 8]) {
      final age = t - start;
      if (age < 0 || age > 14) continue;
      final zx = 88.0 + age ~/ 3, zy = mats - 48 - age;
      for (final (dx, dy, w) in const [
        (0.0, 0.0, 5.0),
        (3.0, 1.0, 1.0),
        (2.0, 2.0, 1.0),
        (1.0, 3.0, 1.0),
        (0.0, 4.0, 5.0),
      ]) {
        _cell(c, zx + dx, zy + dy, w, 1, Kraft.tape);
      }
    }
  }

  /// Nine hearts over the yard; the last one shakes, splits and is gone.
  void _hearts(Canvas c, double mats, double t, int left) {
    final y = mats - 36, show = ((t - .35) / .3).clamp(0.0, 1.0);
    if (show <= 0) return;
    final rise = ((1 - show) * (1 - show) * 8).roundToDouble();
    for (var i = 0; i < 9; i++) {
      final x = 67.5 + (i - 4) * 13;
      if (i != left) {
        _prop(c, i < left ? 'life-1' : 'life-0', x, y + rise);
        continue;
      }
      final since = t - crack;
      if (since < 0) {
        // it trembles before it goes
        final shiver = since > -.4 ? ((since * 30).floor().isEven ? 1 : -1) : 0;
        _prop(c, 'life-1', x + shiver, y + rise);
        continue;
      }
      _prop(c, 'life-0', x, y);
      final from = TownArt.prop('life-1'), sheet = TownArt.picture('props');
      if (since > .8 || from == null || sheet == null) continue;
      if (since < .08) {
        _prop(
          c,
          'life-1',
          x,
          y,
          paint: Paint()
            ..filterQuality = FilterQuality.none
            ..isAntiAlias = false
            ..colorFilter = const ColorFilter.mode(
              Kraft.white,
              BlendMode.srcIn,
            ),
        );
        continue;
      }
      // two halves apart and down
      for (final side in const [-1, 1]) {
        final half = side < 0
            ? Rect.fromLTWH(from.left, from.top, 6, from.height)
            : Rect.fromLTWH(from.left + 6, from.top, 5, from.height);
        c.drawImageRect(
          sheet,
          half,
          Offset(
                (x + (side < 0 ? -5.5 : .5) + side * (1 + since * 14))
                    .roundToDouble(),
                (y - 5 - since * 26 + since * since * 90).roundToDouble(),
              ) &
              half.size,
          _sharp,
        );
      }
    }
  }

  void _stars(Canvas c, double up, double mats, double t) {
    final land = landings(of.kept);
    // midway between the words and the cat's ears
    final sky = math.max(33.0, 113 + up - 28);
    double sx(int i) => 67.5 + (i - 1) * 31;
    double sy(int i) => sky - (i == 1 ? 3 : 0);
    for (var i = 0; i < 3; i++) {
      _prop(c, 'bigstar-0', sx(i), sy(i));
    }
    var n = 0;
    for (var i = 0; i < 3; i++) {
      if (of.kept >> i & 1 == 0) continue;
      final since = t - land[n++];
      if (since < 0) continue;
      final goal = Offset(sx(i), sy(i));
      if (since < flight) {
        // out of the thing and up
        final p = since / flight;
        final from = Offset(24.5 + i * 43, mats - 16);
        for (var k = 2; k >= 0; k--) {
          final q = (p - k * .12).clamp(0.0, 1.0);
          final at = Offset.lerp(from, goal, q * q)!;
          if (k == 0) {
            _prop(c, 'star-1', at.dx, at.dy);
          } else {
            _cell(c, at.dx - 1, at.dy - 1, 3, 3, Kraft.cheeseLit);
          }
        }
        continue;
      }
      final age = since - flight;
      final lift = age < .24 ? math.sin(age / .24 * math.pi) * 4 : 0.0;
      if (age < .45) {
        final d = 10 + age * 34, s = age < .25 ? 3.0 : 2.0;
        for (var k = 0; k < 8; k++) {
          final a = k * math.pi / 4 + .2;
          _cell(
            c,
            goal.dx + math.cos(a) * d - 1,
            goal.dy + math.sin(a) * d - 1,
            s,
            s,
            k.isEven ? Kraft.white : Kraft.cheeseLit,
          );
        }
      }
      _prop(c, 'bigstar-1', goal.dx, goal.dy - lift.roundToDouble());
    }
  }

  @override
  bool shouldRepaint(ResultScene old) =>
      old.of.kept != of.kept ||
      old.of.foot != of.foot ||
      old.of.stage != of.stage ||
      old.of.night != of.night ||
      old.of.win != of.win ||
      old.of.lives != of.lives;
}
