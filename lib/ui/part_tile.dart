import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/hangar_art.dart';
import '../data/part_kit.dart';
import '../game/engine.dart' show RunMod;
import '../l10n/app_language.dart';
import 'game_theme.dart';

/// What a grade gives a part beyond its number, or null: the sheet, the
/// merge and the box all say it with these words.
String? partGift(KitKind kind, int grade) {
  if (kind.perk case final perk?) {
    return switch (grade) {
      2 => tr(perk.line),
      4 => message('{0} 두 배', [tr(perk.title)]),
      _ => null,
    };
  }
  if (!kind.place.weapon) return null;
  String own(int i) => tr(RunMod.values.byName(kind.gifts[i]).line);
  return switch (grade) {
    2 => own(0),
    3 => tr('개조 하나 달고 온다'),
    4 => own(1),
    5 => tr('융합해도 둘 다 쏜다'),
    _ => null,
  };
}

/// How the number of a part is written.
String partValue(KitPlace place, double value) {
  String short(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
  final pct = double.parse((value * 100).toStringAsFixed(1));
  return place.gear ? '+${short(pct)}%' : '${short(pct)}%';
}

/// A compartment of the box or a place beside the craft. The face tells the
/// grade; an empty place is a dashed outline, an empty compartment is bare
/// cardboard.
class PartTilePainter extends CustomPainter {
  const PartTilePainter({
    this.face,
    this.picked = false,
    this.lit = false,
    this.strip = false,
    this.hollow = false,
  });
  final Color? face;
  final bool picked, lit, strip, hollow;

  /// The same tile in the middle of another picture, in picture dots.
  static void draw(Canvas c, Rect at, Color face, {Color frame = Kraft.dark}) {
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    final x = at.left.roundToDouble(), y = at.top.roundToDouble();
    final w = at.width, h = at.height;
    cell(x + 1, y, w - 2, h, frame);
    cell(x, y + 1, w, h - 2, frame);
    cell(x + 1, y + 1, w - 2, h - 2, face);
    cell(x + 1, y + 1, w - 2, 1, Color.lerp(face, Kraft.white, .45)!);
    cell(x + 1, y + h - 3, w - 2, 2, Color.lerp(face, Kraft.dark, .25)!);
  }

  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final h = (size.height / Dots.cell).roundToDouble();
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
    if (hollow) {
      cell(0, 0, w, h, Kraft.rib);
      cell(1, 1, w - 2, h - 2, Kraft.lip);
      cell(1, 1, w - 2, 2, Kraft.soft);
      cell(1, h - 2, w - 2, 1, Kraft.rib);
      c.restore();
      return;
    }
    final frame = picked || lit ? Kraft.tape : Kraft.dark;
    final body = face ?? Kraft.plain;
    cell(1, 0, w - 2, h, frame);
    cell(0, 1, w, h - 2, frame);
    if (!picked) cell(1, 1, w - 2, h - 2, Kraft.dark);
    final low = strip ? 7.0 : 0.0;
    final inset = picked ? 2.0 : 1.0;
    cell(inset, inset, w - inset * 2, h - inset * 2, body);
    cell(inset, inset, w - inset * 2, 1, Color.lerp(body, Kraft.white, .45)!);
    cell(
      inset,
      h - low - inset - 1,
      w - inset * 2,
      1,
      Color.lerp(body, Kraft.dark, .25)!,
    );
    if (picked) {
      // a thick white frame with a dark line inside
      cell(2, 2, w - 4, 1, Kraft.dark);
      cell(2, h - 3, w - 4, 1, Kraft.dark);
      cell(2, 2, 1, h - 4, Kraft.dark);
      cell(w - 3, 2, 1, h - 4, Kraft.dark);
    }
    if (strip) cell(inset, h - low, w - inset * 2, low - inset, Kraft.tape);
    c.restore();
  }

  @override
  bool shouldRepaint(PartTilePainter old) =>
      old.face != face ||
      old.picked != picked ||
      old.lit != lit ||
      old.hollow != hollow;
}

/// A part as the shop and the notes show it: on the tile of its grade, with
/// how many of it. A [taken] one has left its compartment.
class PartChip extends StatelessWidget {
  const PartChip(
    this.piece,
    this.n, {
    super.key,
    this.picked = false,
    this.taken = false,
  });
  final KitPiece piece;
  final int n;
  final bool picked, taken;

  static const cells = Size(22, 15);
  static String nameOf(KitPiece piece) =>
      '${tr(piece.gradeName)} ${tr(piece.kind.name)}';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: cells.width * Dots.cell,
    height: cells.height * Dots.cell,
    child: CustomPaint(
      painter: PartTilePainter(
        face: Kraft.rarity[piece.grade],
        picked: picked,
        hollow: taken,
      ),
      child: taken
          ? null
          : Stack(
              children: [
                Positioned.fill(
                  child: HangarPicture(piece.kind.picture(small: true)),
                ),
                if (n > 1)
                  Positioned(
                    right: 3,
                    bottom: 0,
                    child: Text(
                      '×$n',
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: GameType.style(GameType.body, color: Kraft.white)
                          .copyWith(
                            shadows: GameType.rim(GameType.body, Kraft.dark),
                          ),
                    ),
                  ),
              ],
            ),
    ),
  );
}

/// Pieces on their tiles, drawn in picture dots by the merge and the box.
abstract final class PartPictures {
  static final _white = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false
    ..colorFilter = const ColorFilter.mode(Kraft.white, BlendMode.srcATop);

  /// [piece] with its middle at [at], [times] as big as in the box.
  static void piece(
    Canvas c,
    KitPiece piece,
    Offset at, {
    int times = 1,
    bool white = false,
    bool small = false,
    double shake = 0,
  }) {
    final w = small ? 20.0 : 29.0, h = small ? 17.0 : 23.0;
    c.save();
    c.translate((at.dx + shake).roundToDouble(), at.dy.roundToDouble());
    c.scale(times.toDouble());
    PartTilePainter.draw(
      c,
      Rect.fromLTWH(-(w / 2).floorToDouble(), -(h / 2).floorToDouble(), w, h),
      white ? Kraft.white : Kraft.rarity[piece.grade],
    );
    final name = piece.kind.picture(small: small), of = HangarArt.size(name);
    if (of != null) {
      HangarArt.prop(
        c,
        name,
        -(of.width / 2).roundToDouble(),
        -(of.height / 2).roundToDouble(),
        paint: white ? _white : null,
      );
    }
    c.restore();
  }

  /// Rays of light out of [at], [turn] in steps.
  static void rays(Canvas c, Offset at, Color color, int turn, double reach) {
    final paint = Paint()
      ..isAntiAlias = false
      ..color = color;
    // straight blocks along eight lines, every other one shorter
    const ways = [
      Offset(0, -1), Offset(.7, -.7), Offset(1, 0), Offset(.7, .7), //
      Offset(0, 1), Offset(-.7, .7), Offset(-1, 0), Offset(-.7, -.7),
    ];
    for (final (i, way) in ways.indexed) {
      final long = (i + turn).isEven ? reach : reach * .7;
      for (var d = 20.0; d < long; d += 7) {
        final size = d < long * .55 ? 6.0 : (d < long * .8 ? 4.0 : 2.0);
        final p = at + way * d;
        c.drawRect(
          Rect.fromLTWH(
            (p.dx - size / 2).roundToDouble(),
            (p.dy - size / 2).roundToDouble(),
            size,
            size,
          ),
          paint,
        );
      }
    }
  }

  /// Strokes flying out of a hit; [t] 0..1.
  static void strokes(Canvas c, Offset at, double t, {double from = 14}) {
    if (t <= 0 || t >= 1) return;
    final far = from + (t * 16).floorToDouble();
    final paint = Paint()..isAntiAlias = false;
    for (final way in const [
      Offset(1, 0), Offset(-1, 0), Offset(.8, -.7), Offset(-.8, -.7), //
      Offset(.8, .7), Offset(-.8, .7),
    ]) {
      for (var i = 0; i < 4; i++) {
        final p = at + way * (far + i * 2);
        c.drawRect(
          Rect.fromLTWH(p.dx.roundToDouble(), p.dy.roundToDouble(), 2, 2),
          paint..color = i < 3 ? Kraft.cheeseLit : Kraft.white,
        );
      }
    }
  }
}
