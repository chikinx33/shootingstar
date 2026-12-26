import 'package:flutter/material.dart';

import '../art/pixel_stage.dart';

/// A picture of the dot sheet ([name] in `assets/art/pixel_v1`) with square
/// dots of [dot] logical pixels. Loads the sheet by itself when needed.
class DotIcon extends StatefulWidget {
  const DotIcon(this.name, {super.key, required this.dot, this.cells = 11});
  final String name;
  final double dot;

  /// Side of its box in dots.
  final int cells;

  @override
  State<DotIcon> createState() => _DotIconState();
}

class _DotIconState extends State<DotIcon> {
  @override
  void initState() {
    super.initState();
    if (!PixelStage.ready) {
      PixelStage.load().then((_) {
        if (mounted) setState(() {});
      }, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.dot * widget.cells,
    child: CustomPaint(painter: _DotIconPainter(widget.name, widget.dot)),
  );
}

class _DotIconPainter extends CustomPainter {
  _DotIconPainter(this.name, this.dot);
  final String name;
  final double dot;
  final bool ready = PixelStage.ready;

  @override
  void paint(Canvas canvas, Size size) =>
      PixelStage.picture(canvas, name, size.center(Offset.zero), dot);

  @override
  bool shouldRepaint(_DotIconPainter old) =>
      old.name != name || old.dot != dot || old.ready != ready;
}

/// Where the finger holds and how far it has moved, as a one-dot ring.
class DotRing extends StatelessWidget {
  const DotRing(this.size, {super.key});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _RingPainter(size > 40 ? .35 : .8)),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.opacity);
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final n = (size.width / PixelStage.cell).round() | 1;
    final dot = size.width / n, r = n / 2;
    final paint = Paint()
      ..isAntiAlias = false
      ..color = PixelStage.gold.withValues(alpha: opacity);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final away = Offset(x + .5 - r, y + .5 - r).distance;
        if (away <= r && away > r - 1) {
          canvas.drawRect(Rect.fromLTWH(x * dot, y * dot, dot, dot), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.opacity != opacity;
}
