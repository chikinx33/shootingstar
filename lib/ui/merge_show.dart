import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/town_art.dart';
import '../data/part_kit.dart';
import '../l10n/app_language.dart';
import 'game_theme.dart';
import 'part_tile.dart';

/// One merge on the hangar's stage, in picture dots.
class MergeScene {
  const MergeScene({
    required this.piece,
    required this.from,
    required this.middle,
    required this.home,
    this.made,
    this.last = false,
    this.dark = false,
  });

  /// The three that go in, where they come from, and where they meet.
  final KitPiece piece;
  final List<Offset> from;
  final Offset middle;

  /// Where what they made belongs, once it is [made].
  final Offset home;
  final KitMerge? made;

  /// Nothing comes after it: it is held up, named and put away.
  final bool last;

  /// One came before it, so the lights are already down.
  final bool dark;
}

/// Three alike fly out, tremble, slam together and come out as one better
/// part, which says what it can do now and goes home.
class MergeShow extends StatelessWidget {
  const MergeShow({
    super.key,
    required this.scene,
    required this.gather,
    required this.made,
    required this.onTap,
  });
  final MergeScene scene;
  final Animation<double> gather, made;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = scene.made;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _MergePainter(scene, gather, made)),
          ),
          if (done != null && scene.last)
            Positioned(
              left: 0,
              right: 0,
              top: (scene.middle.dy + 27) * Dots.cell,
              child: AnimatedBuilder(
                animation: made,
                builder: (context, child) => Opacity(
                  opacity: made.value > .12 && made.value < .82 ? 1 : 0,
                  child: child,
                ),
                child: _name(done.made),
              ),
            ),
        ],
      ),
    );
  }

  Widget _name(KitPiece piece) {
    Text line(String text, double size, Color color) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      style: GameType.style(
        size,
        color: color,
      ).copyWith(shadows: GameType.rim(size, Kraft.dark)),
    );
    final gift = partGift(piece.kind, piece.grade);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        children: [
          line(
            message('{0}!', [tr(piece.gradeName)]),
            GameType.title,
            Kraft.rarity[piece.grade],
          ),
          line(tr(piece.kind.name), GameType.body, Kraft.white),
          if (gift != null) line(gift, GameType.body, Kraft.cheeseLit),
        ],
      ),
    );
  }
}

class _MergePainter extends CustomPainter {
  _MergePainter(this.scene, this.gather, this.made)
    : super(repaint: Listenable.merge([gather, made, TownArt.revision]));
  final MergeScene scene;
  final Animation<double> gather, made;

  static double _part(double t, double a, double b) =>
      ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.clipRect(Offset.zero & size);
    c.scale(Dots.cell);
    final w = size.width / Dots.cell, h = size.height / Dots.cell;
    final shade = Paint()..isAntiAlias = false;
    void dim(double a) => c.drawRect(
      Rect.fromLTWH(0, 0, w + 1, h + 1),
      shade..color = Kraft.dark.withValues(alpha: a),
    );
    final at = scene.middle, done = scene.made;
    if (done == null) {
      final t = gather.value;
      dim(scene.dark ? .62 : .62 * _part(t, 0, .3));
      final out = Curves.easeOutCubic.transform(_part(t, 0, .42));
      final back = _part(t, .42, .78), slam = _part(t, .78, 1);
      // drawn apart a little more before they let go
      final reach = (23 + 5 * back) * (1 - slam * slam);
      final shiver = back > 0 && slam == 0
          ? ((t * 70).floor().isEven ? 1 : -1)
          : 0;
      if (back > .2) {
        final glow = Kraft.rarity[scene.piece.grade + 1];
        for (var i = 0; i < 3; i++) {
          final r = (4 + back * 6 - i * 3).roundToDouble();
          // a round spark, row by row
          for (var y = -r; y < r; y++) {
            final half = math.sqrt(r * r - (y + .5) * (y + .5)).roundToDouble();
            c.drawRect(
              Rect.fromLTWH(at.dx - half, at.dy + y, half * 2, 1),
              shade..color = i == 2 ? Kraft.white : glow,
            );
          }
        }
      }
      for (var i = 0; i < 3; i++) {
        final turn = -math.pi / 2 + i * math.pi * 2 / 3;
        final spot =
            at + Offset(math.cos(turn) * reach * 1.25, math.sin(turn) * reach);
        PartPictures.piece(
          c,
          scene.piece,
          Offset.lerp(scene.from[i], spot, out)!,
          shake: shiver.toDouble() * (i.isEven ? 1 : -1),
        );
      }
      c.restore();
      return;
    }
    final u = made.value, piece = done.made;
    if (!scene.last) {
      dim(.62);
      PartPictures.piece(c, piece, at, white: u < .5);
      PartPictures.strokes(c, at, u);
      c.restore();
      return;
    }
    final home = _part(u, .84, 1);
    dim(.62 * (1 - home));
    if (home == 0) {
      final turn = (u * 14).floor();
      if (piece.grade >= 2 && u > .06) {
        final reach = 34.0 + piece.grade * 8 + (turn.isEven ? 4 : 0);
        PartPictures.rays(c, at, Kraft.rarity[piece.grade], turn, reach);
      }
      final pop = u < .05 ? 3 : 2;
      PartPictures.piece(c, piece, at, times: pop, white: u < .09);
      PartPictures.strokes(c, at, _part(u, .02, .3), from: 30);
    } else {
      final go = home * home;
      PartPictures.piece(
        c,
        piece,
        Offset.lerp(at, scene.home, go)! -
            Offset(0, math.sin(go * math.pi) * 14),
        white: home > .9,
      );
    }
    if (u < .05) {
      c.drawRect(
        Rect.fromLTWH(0, 0, w + 1, h + 1),
        shade..color = Kraft.white.withValues(alpha: .7 * (1 - u / .05)),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_MergePainter old) => true;
}
