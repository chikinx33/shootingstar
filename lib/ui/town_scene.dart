import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/town_art.dart';
import '../data/houses.dart';
import '../game/engine.dart' show houseKeeps;
import 'cat_pictures.dart';
import 'game_theme.dart';
import 'result_yard.dart' show ResultScene;

/// Where the street's rows (tools/pixel_art/town.py, 0–319) land on a screen
/// of [size]: the pavement keeps its distance to the bottom; a longer screen
/// gets a deeper yard and more sky.
class TownLayout {
  TownLayout(this.size) {
    final rows = size.height / Dots.cell;
    gap = ((rows - 209) * .45).clamp(-9, 24).floorToDouble();
    final low = ((rows - 209) * .2).clamp(0, 16).floorToDouble();
    dy = rows - 300 - low;
  }
  final Size size;

  /// Rows between the house's yard and the fence, and the picture's shift.
  late final double gap, dy;

  /// Screen box of picture cells; the house and what stands on it is [far].
  Rect box(double x, double y, double w, double h, {bool far = false}) =>
      Rect.fromLTWH(
        x * Dots.cell,
        (y + dy - (far ? gap : 0)) * Dots.cell,
        w * Dots.cell,
        h * Dots.cell,
      );
}

/// What the street shows right now.
class TownState {
  TownState({
    required this.slide,
    required this.dusk,
    required this.beat,
    required this.landed,
  });

  /// The house in the middle (a fraction while the street slides), and how
  /// far the night has come down (0 day, 1 night).
  final Animation<double> slide, dusk;

  /// Six a second: breathing, sleeping, clouds; [landed]: the last landing.
  final ValueNotifier<int> beat, landed;
  Listenable get changes =>
      Listenable.merge([slide, dusk, beat, landed, TownArt.revision]);
}

/// The lobby: a street of houses with the guardian cat and its craft on the
/// roof. The street slides; the two hop from roof to roof.
class TownPainter extends CustomPainter {
  TownPainter({
    required this.state,
    required this.hull,
    required this.open,
    required this.quests,
    this.board = true,
    required this.mails,
    required this.kept,
    required this.income,
    this.print = false,
    this.clock = false,
    this.wanted = false,
  }) : super(repaint: state.changes);
  final TownState state;
  final int hull;
  final bool Function(int stage) open;

  /// Something to collect: the board or the mailbox shakes, the messenger
  /// chick hops.
  final bool quests, mails, income;

  /// The board of favours stands there.
  final bool board;

  /// The clock of 새벽 세 시 stands there.
  final bool clock;

  /// The giant's poster is up.
  final bool wanted;

  /// The cat has a paw print to press.
  final bool print;

  /// Which of a house's things were saved there, one bit each.
  final int Function(int stage, bool night) kept;

  static final _sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  static final _unlit = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false
    ..colorFilter = const ColorFilter.mode(GameTown.unlit, BlendMode.srcATop);

  @override
  void paint(Canvas canvas, Size size) {
    final rows = size.height / Dots.cell, fallen = state.dusk.value;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(Dots.cell);
    if (fallen < 1) _scene(canvas, rows, TownLayout(size), false);
    if (fallen > 0) {
      if (fallen < 1) {
        // the night comes down like a blind
        canvas.clipRect(
          Rect.fromLTWH(0, 0, 135, (rows * fallen).roundToDouble()),
        );
      }
      _scene(canvas, rows, TownLayout(size), true);
    }
    canvas.restore();
  }

  void _put(Canvas c, ui.Image? im, double x, double y, {Paint? paint}) {
    if (im == null) return;
    final size = Size(im.width.toDouble(), im.height.toDouble());
    c.drawImageRect(
      im,
      Offset.zero & size,
      Offset(x, y) & size,
      paint ?? _sharp,
    );
  }

  void _prop(Canvas c, String name, double x, double y) {
    final from = TownArt.prop(name), sheet = TownArt.picture('props');
    if (from == null || sheet == null) return;
    c.drawImageRect(sheet, from, Offset(x, y) & from.size, _sharp);
  }

  void _cell(Canvas c, double x, double y, double w, double h, Color color) =>
      c.drawRect(
        Rect.fromLTWH(x, y, w, h),
        Paint()
          ..isAntiAlias = false
          ..color = color,
      );

  void _scene(Canvas c, double rows, TownLayout at, bool night) {
    final beat = state.beat.value, pos = state.slide.value;
    final near = pos.round(), dy = at.dy, up = at.dy - at.gap;
    final tag = night ? 'night' : 'day';
    // ------------------------------------------------ sky and hill: still
    _cell(c, 0, 0, 135, rows, night ? GameTown.nightSky : GameTown.daySky);
    final hood = neighborhoodOf(math.max(0, near));
    _put(c, TownArt.picture(TownArt.back(hood, night)), 0, up);
    for (final (k, x, y, w, pace) in const [
      (0, 40, 95, 44, 5),
      (1, 100, 80, 30, 8),
    ]) {
      final drift = (x + w + beat ~/ pace) % (135 + w) - w;
      _prop(c, 'cloud-$k-$tag', drift * 1.0, y + up);
    }
    _prop(c, 'far-${open(near + 1) ? 1 : 0}-$tag', 106, 106 + up);
    // -------------------------------------------------- the sliding street
    final tiles = [
      for (var i = pos.floor(); i <= pos.ceil(); i++)
        (i, ((i - pos) * 270).round() / 2),
    ];
    for (final (i, x) in tiles) {
      final hood = neighborhoodOf(math.max(0, i));
      _put(c, TownArt.picture(TownArt.yard(hood, night)), x, 134 + up);
    }
    for (final (i, x) in tiles) {
      if (i < 0 || i >= 100) continue;
      _put(
        c,
        TownArt.picture(TownArt.house(i, night)),
        x,
        124 + up,
        paint: open(i) ? null : _unlit,
      );
      // what was saved stands in the yard again
      final mask = kept(i, night), things = houseKeeps[i % houseKeeps.length];
      for (var n = 0; n < things.length && n < 3; n++) {
        if (mask >> n & 1 == 0) continue;
        final name = ResultScene.picture(things[n], beat);
        final from = TownArt.prop(name);
        if (from == null) continue;
        final at = const [26.0, 47.0, 113.0][n];
        _prop(
          c,
          name,
          x + (at - from.width / 2).roundToDouble(),
          216 + up - from.height,
        );
      }
    }
    _riders(c, up, pos, beat);
    for (final (i, x) in tiles) {
      final hood = neighborhoodOf(math.max(0, i));
      _put(c, TownArt.picture(TownArt.front(hood, night)), x, 214 + dy);
      _things(c, x, dy, beat, night);
    }
  }

  /// The cat and the craft in its box, hopping while the street moves.
  void _riders(Canvas c, double up, double pos, int beat) {
    final part = pos - pos.floor();
    double hop(double t) =>
        (math.sin(math.pi * t.clamp(0.0, 1.0)) * 16).roundToDouble();
    final cat = TownArt.picture(CatPictures.townName(hull));
    if (cat != null) {
      final y = 113 + up - hop(part);
      final breath = part == 0 && beat % 10 < 4 ? 1.0 : 0.0;
      const cut = 30.0;
      final w = cat.width.toDouble(), h = cat.height.toDouble();
      c.drawImageRect(
        cat,
        Rect.fromLTWH(0, cut, w, h - cut),
        Rect.fromLTWH(15, y + cut, w, h - cut),
        _sharp,
      );
      c.drawImageRect(
        cat,
        Rect.fromLTWH(0, 0, w, cut),
        Rect.fromLTWH(15, y + breath, w, cut),
        _sharp,
      );
    }
    if (print) _call(c, 51, 104 + up);
    _prop(c, 'perch-$hull', 58, 106 + up - hop((part - .1) / .9));
    // a puff at the feet just after landing
    final since = beat - state.landed.value;
    if (part == 0 && since >= 0 && since < 3) {
      final d = since * 2.0, s = 3.0 - since;
      for (final x in [14 - d, 56 + d, 104 + d]) {
        _cell(c, x, 151 + up - since, s + 1, s, GameTown.puff);
      }
    }
  }

  /// Everything by the fence that can be tapped.
  void _things(Canvas c, double x, double dy, int beat, bool night) {
    if (clock) _prop(c, 'clock-${beat ~/ 5 % 2}', x + 1, 170 + dy);
    if (wanted) _prop(c, 'wanted-${beat ~/ 4 % 2}', x + 113, 173 + dy);
    _prop(c, 'cheep-${beat ~/ 6 % 2}', x + 1, 211 + dy);
    // z z z
    final t = beat % 24;
    for (final start in const [0, 8]) {
      final age = t - start;
      if (age < 0 || age > 14) continue;
      final zx = x + 13 + age ~/ 4, zy = 207 + dy - age ~/ 2;
      final color = night ? Kraft.tape : Kraft.ink;
      _cell(c, zx, zy, 4, 1, color);
      _cell(c, zx + 2, zy + 1, 1, 1, color);
      _cell(c, zx + 1, zy + 2, 1, 1, color);
      _cell(c, zx, zy + 3, 4, 1, color);
    }
    // two quick shakes now and then while something waits inside
    double shake(bool waiting, int shift) =>
        waiting && const {0, 2}.contains((beat + shift) % 14) ? -2 : 0;
    final mail = shake(mails, 5), sway = shake(quests, 0);
    _prop(c, 'mailbox-${mails ? 1 : 0}', x + 80, 219 + dy + mail);
    if (board) _prop(c, 'board-${quests ? 1 : 0}', x + 101, 215 + dy + sway);
    if (mails) _call(c, x + 88, 210 + dy + mail);
    if (quests) _call(c, x + 115, 206 + dy + sway);
    final hop = income && beat % 12 < 2 ? 2.0 : 0.0;
    _prop(c, 'courier-${beat ~/ 3 % 2}', x + 15, 229 + dy - hop);
    if (income) _call(c, x + 24, 218 + dy - hop);
  }

  /// "!" over something to collect.
  void _call(Canvas c, double x, double y) {
    _cell(c, x, y + 1, 7, 9, Kraft.dark);
    _cell(c, x + 1, y, 5, 11, Kraft.dark);
    _cell(c, x + 1, y + 1, 5, 9, Kraft.tomato);
    _cell(c, x + 3, y + 2, 1, 4, Kraft.white);
    _cell(c, x + 3, y + 7, 1, 1, Kraft.white);
  }

  @override
  bool shouldRepaint(TownPainter old) =>
      old.hull != hull ||
      old.print != print ||
      old.clock != clock ||
      old.wanted != wanted ||
      old.quests != quests ||
      old.board != board ||
      old.mails != mails ||
      old.income != income ||
      old.state != state;
}
