import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/cat_gear.dart';
import '../data/profile.dart';
import 'game_theme.dart';

/// Rows of the hangar on a screen of [size], in picture dots: a longer
/// screen gets bigger cells in the parts box and more sky.
class HangarLayout {
  HangarLayout(this.size, double top) {
    rows = (size.height / Dots.cell).floorToDouble();
    final long = ((rows - 209) / 53).clamp(0.0, 1.0);
    cell = 23 + (long * 5).floorToDouble();
    shelf = rows - 3 - button - 3 - (lid + cell * 2 + 5);
    ridge = shelf - 58 - (long * 6).floorToDouble();
    final first = (top / Dots.cell).ceilToDouble();
    // on a longer screen the cat and its tools fit below the places
    final foot = shelf - 2 - (long * 35).roundToDouble();
    slotGap = ((foot - first - slot * 4) / 3).floorToDouble().clamp(1, 5);
    slots = foot - slot * 4 - slotGap * 3;
    catX = 25 - (long * 22).roundToDouble();
    boxX = 95 + (long * 8).roundToDouble();
    powerX = 53 - (long * 6).roundToDouble();
    catY = shelf - 24 - (long * 14).roundToDouble();
    boxY = shelf - 15 - (long * 7).roundToDouble();
  }

  static const button = 24.0, lid = 19.0, slot = 20.0, slotWide = 21.0;
  final Size size;

  /// [shelf]: top of the parts box; [slots]: top of the first slot.
  late final double rows, cell, shelf, ridge, slots, slotGap;
  late final double catX, catY, boxX, boxY, powerX;

  /// Middle of the craft.
  Offset get craft => Offset(68, shelf - 45);

  Rect box(double x, double y, double w, double h) =>
      Rect.fromLTWH(x * Dots.cell, y * Dots.cell, w * Dots.cell, h * Dots.cell);
}

/// What a slot holds on the craft, and where a hit on it sparks.
const hangarLayers = <String, (List<String>, Offset)>{
  'nose': (['nose'], Offset(0, -28)),
  'armor': (['armor'], Offset(0, 13)),
  'wings': (['wing_l', 'wing_r'], Offset(24, 10)),
  'engines': (['engine_l', 'engine_r'], Offset(9, 24)),
  'W1': (['gun_l', 'gun_r'], Offset(29, 6)),
  'W2': (['missile_l', 'missile_r'], Offset(19, -4)),
  'W3': (['rear_gun'], Offset(0, 22)),
  'S1': (['shield'], Offset(0, 13)),
};

/// What the craft is doing at the moment.
enum CraftMove { none, attach, grow, look, land }

class HangarState {
  HangarState({required this.move, required this.beat, required this.push});
  final Animation<double> move;
  final ValueNotifier<int> beat;

  /// The finger's push on the craft, in picture dots.
  final ValueNotifier<Offset> push;
  CraftMove kind = CraftMove.none;
  String slot = '';
  Listenable get changes =>
      Listenable.merge([move, beat, push, TownArt.revision]);
}

/// The roof with the craft in its cardboard box, the cat with a spanner
/// beside it. Parts fly in and slam on when they are fitted.
class HangarPainter extends CustomPainter {
  HangarPainter({
    required this.state,
    required this.layout,
    required this.profile,
    required this.night,
  }) : hull = profile.selectedShip.clamp(0, 2),
       hidden = ShipSpriteArt.hiddenFor(profile.moduleLoadout),
       sets = setsOf(profile),
       super(repaint: state.changes);
  final HangarState state;
  final HangarLayout layout;
  final Profile profile;
  final bool night;
  final int hull;
  final Set<String> hidden;
  final Map<String, String> sets;

  /// Every layer of the craft, from the back to the front.
  static const order = [
    'missile_l', 'missile_r', 'wing_l', 'wing_r', 'flame_base', 'base', //
    'flame_l', 'flame_r', 'engine_l', 'engine_r', 'gun_l', 'gun_r', 'nose',
    'armor', 'canopy', 'shield', 'rear_gun',
  ];
  static const _gear = {
    'nose': 'nose',
    'armor': 'armor',
    'wing_l': 'wings',
    'wing_r': 'wings',
    'engine_l': 'engines',
    'engine_r': 'engines',
  };
  static const _stock = ['sunshine', 'night', 'bloom'];

  /// The picture of a layer; gear looks like the set it is from.
  static String layerName(
    int hull,
    String id,
    Map<String, String> sets,
    int beat,
  ) {
    if (_gear[id] case final slot?) {
      final set = sets[slot] ?? '';
      return '$hull-$id@${set.isEmpty ? _stock[hull] : set}';
    }
    return id.startsWith('flame') ? '$hull-$id#${beat % 4}' : '$hull-$id';
  }

  /// The set each fitted piece of gear belongs to.
  static Map<String, String> setsOf(Profile p) => {
    for (final s in CatGearSlot.values)
      s.name: p.catGear.equippedIn(s)?.set ?? '',
  };

  static final _sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  static final _white = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false
    ..colorFilter = const ColorFilter.mode(Kraft.white, BlendMode.srcATop);

  void _cell(Canvas c, double x, double y, double w, double h, Color color) =>
      c.drawRect(
        Rect.fromLTWH(x, y, w, h),
        Paint()
          ..isAntiAlias = false
          ..color = color,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final at = layout, wide = size.width / Dots.cell;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(Dots.cell);
    _cell(
      canvas,
      0,
      0,
      wide,
      at.rows + 1,
      night ? GameTown.nightRoof : GameTown.dayRoof,
    );
    final roof = TownArt.picture(HangarArt.roof(night));
    if (roof != null) {
      canvas.drawImage(roof, Offset(0, at.ridge - 150), _sharp);
    }
    HangarArt.prop(canvas, 'box-back', 16, at.shelf - 42);
    _craft(canvas);
    HangarArt.prop(canvas, 'box-front', 24, at.shelf - 17);
    HangarArt.prop(canvas, 'toolbox', at.boxX, at.boxY);
    final cheer = state.kind == CraftMove.attach || state.kind == CraftMove.grow
        ? math.sin(math.pi * ((state.move.value - .55) / .45).clamp(0, 1)) * 5
        : 0.0;
    HangarArt.prop(
      canvas,
      'cat-$hull',
      at.catX,
      at.catY - cheer.roundToDouble(),
    );
    canvas.restore();
  }

  void _craft(Canvas c) {
    final t = state.move.isAnimating ? state.move.value : 1.0;
    final kind = t >= 1 ? CraftMove.none : state.kind;
    final beat = state.beat.value;
    final (own, spark) =
        hangarLayers[state.slot] ?? (const <String>[], Offset.zero);
    // breathing: one dot down for a while
    var dy = beat % 14 < 6 ? 1.0 : 0.0;
    const hit = .55;
    if (kind == CraftMove.attach && t > hit) {
      dy += t < .7 ? 3 : (t < .85 ? -1 : 0);
    } else if (kind == CraftMove.grow) {
      dy -= (math.sin(math.pi * (t / hit).clamp(0.0, 1.0)) * 7).roundToDouble();
      if (t > hit && t < .7) dy += 2;
    } else if (kind == CraftMove.land) {
      final f = (t / hit).clamp(0.0, 1.0);
      dy -= ((1 - f * f) * 110).roundToDouble();
      if (t > hit && t < .7) dy += 3;
    }
    final push = state.push.value;
    final x = layout.craft.dx + push.dx.roundToDouble();
    final y = layout.craft.dy + dy + push.dy.roundToDouble();
    for (final id in order) {
      if (hidden.contains(id)) continue;
      final name = layerName(hull, id, sets, beat);
      var lx = x, ly = y;
      Paint? paint;
      final side = id.endsWith('_l') ? -1.0 : (id.endsWith('_r') ? 1.0 : 0.0);
      final mine = own.contains(id);
      if (mine && kind == CraftMove.attach) {
        if (t < hit) {
          // pairs swing in from both sides, the rest drops from above
          final away = 1 - math.pow(t / hit, 1.7).toDouble();
          lx += (side * 40 * away).roundToDouble();
          ly += ((side == 0 ? -62 : -18) * away).roundToDouble();
        } else if (t < .68) {
          paint = _white;
        }
      } else if (mine && kind == CraftMove.look) {
        final out = (math.sin(math.pi * t) * 4).roundToDouble();
        lx += side * out;
        ly += side != 0 ? 0 : (spark.dy < 0 ? -out : out);
      }
      HangarArt.layer(c, name, lx, ly, paint: paint);
    }
    // three strokes on both sides of the hit
    if ((kind == CraftMove.attach || kind == CraftMove.grow) &&
        t > hit &&
        t < .92) {
      final far = ((t - hit) * 26).floorToDouble();
      for (final side in const [-1.0, 1.0]) {
        final sx = x + side * (spark.dx + 8 + far), sy = y + spark.dy;
        for (final (ox, oy) in const [(0.0, -7.0), (3.0, 0.0), (0.0, 7.0)]) {
          for (var i = 0; i < 4; i++) {
            _cell(
              c,
              sx + side * (ox + i),
              sy + oy + (oy.sign * i),
              2,
              2,
              i < 3 ? GameColors.goldSoft : Kraft.white,
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(HangarPainter old) => true;
}
