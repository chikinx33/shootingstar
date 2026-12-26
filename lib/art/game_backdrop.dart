import 'package:flutter/material.dart';

import 'flight_scene_art.dart';

/// Behind every screen but the lobby: the cats' attic hangar, a still picture
/// that repaints once, when it finishes decoding.
class GameBackdrop extends StatelessWidget {
  const GameBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              key: const Key('menu-background'),
              painter: GameBackdropPainter(),
            ),
          ),
        ),
      ),
      child,
    ],
  );
}

class GameBackdropPainter extends CustomPainter {
  GameBackdropPainter() : super(repaint: FlightSceneArt.menuRevision);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..color = const Color(0xFF1C1E52));
    final room = FlightSceneArt.menuBackdrop;
    if (room != null) FlightSceneArt.paintCover(canvas, size, room);
    canvas.restore();
  }

  @override
  bool shouldRepaint(GameBackdropPainter old) => false;
}
