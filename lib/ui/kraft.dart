import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import 'game_theme.dart';

/// A sheet of cardboard behind [child]: notched corners, the corrugated cut
/// along the top and, only when it can be pressed, a thick [lip] below.
class KraftBox extends StatelessWidget {
  const KraftBox({
    super.key,
    required this.child,
    this.face = Kraft.face,
    this.shade = Kraft.shade,
    this.edge = Kraft.lip,
    this.lip = 0,
    this.ribs = true,
    this.holes = false,
    this.tape = false,
    this.stamp = false,
    this.padding = EdgeInsets.zero,
  });
  final Widget child;
  final Color face, shade, edge;

  /// Picture dots below the face.
  final int lip;
  final bool ribs, holes, tape, stamp;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _KraftPainter(this),
    child: Padding(
      padding: padding + EdgeInsets.only(bottom: lip * Dots.cell),
      child: child,
    ),
  );
}

class _KraftPainter extends CustomPainter {
  _KraftPainter(this.box);
  final KraftBox box;

  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final h = (size.height / Dots.cell).roundToDouble() - box.lip;
    final lip = box.lip.toDouble(), paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
    cell(1, 0, w - 2, h + lip, Kraft.dark);
    cell(0, 1, w, h + lip - 2, Kraft.dark);
    cell(1, 1, w - 2, h + lip - 2, box.edge);
    cell(1, 1, w - 2, h - (lip > 0 ? 1 : 2), box.face);
    cell(1, h - 3, w - 2, 2, box.shade);
    if (box.ribs) {
      cell(1, 1, w - 2, 3, Kraft.rib);
      for (var x = 2.0; x < w - 3; x += 4) {
        cell(x, 2, 2, 1, Kraft.tape);
      }
    } else {
      cell(2, 1, w - 4, 1, Color.lerp(box.face, Kraft.white, .45)!);
    }
    if (box.holes) {
      // cheese: holes with a dark upper rim
      for (final (x, y, r) in [
        (7.0, 6.0, 3.0),
        (15.0, h - 8, 2.0),
        (w - 11, h - 9, 3.0),
        (w - 20, 5.0, 2.0),
      ]) {
        for (var j = -r; j <= r; j++) {
          final half = math.sqrt((r + .4) * (r + .4) - j * j).floorToDouble();
          cell(
            x - half,
            y + j,
            half * 2 + 1,
            1,
            j < -r + .5 ? box.edge : box.shade,
          );
        }
      }
    }
    if (box.tape) {
      final x = (w / 2 - 13).roundToDouble();
      cell(x, -2, 26, 6, Kraft.tape);
      for (var j = -2.0; j < 4; j += 2) {
        cell(x - 1, j, 1, 1, Kraft.tape);
        cell(x + 26, j, 1, 1, Kraft.tape);
      }
      if (box.stamp) {
        for (final (px, py, pw, ph) in const [
          (10.0, -1.0, 1.0, 1.0),
          (12.0, -2.0, 2.0, 1.0),
          (15.0, -1.0, 1.0, 1.0),
          (11.0, 0.0, 4.0, 3.0),
          (10.0, 1.0, 6.0, 1.0),
        ]) {
          cell(x + px, py, pw, ph, Kraft.tomato);
        }
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_KraftPainter old) =>
      old.box.face != box.face ||
      old.box.lip != box.lip ||
      old.box.stamp != box.stamp ||
      old.box.shade != box.shade;
}

/// Tells [builder] whether a finger is on it, so that what sticks out goes in.
class KraftPress extends StatefulWidget {
  const KraftPress({super.key, required this.builder});
  final Widget Function(bool pressed) builder;

  @override
  State<KraftPress> createState() => _KraftPressState();
}

class _KraftPressState extends State<KraftPress> {
  bool _down = false;
  void _set(bool v) {
    if (mounted && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: widget.builder(_down),
  );
}

/// The slab of cheese the lobby's one big action is cut from.
class CheeseSlab extends StatelessWidget {
  const CheeseSlab({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => KraftPress(
    builder: (pressed) => Padding(
      padding: EdgeInsets.only(top: pressed ? Dots.cell * 3 : 0),
      child: KraftBox(
        face: Kraft.cheese,
        shade: Kraft.cheeseDim,
        edge: Kraft.cheeseLip,
        lip: pressed ? 1 : 4,
        ribs: false,
        holes: true,
        child: child,
      ),
    ),
  );
}
