import 'package:flutter/material.dart';

import '../art/pixel_stage.dart';
import '../l10n/app_language.dart';
import 'audio_feedback.dart';
import 'game_theme.dart';

/// The craft's ultimate: a cat's paw that floats beside it. It fills from the
/// heel up while it charges and stays faint; full, it lights up and hops.
/// Until then touches pass through it to the steering.
class PawButton extends StatelessWidget {
  const PawButton({
    super.key,
    required this.charge,
    required this.ready,
    required this.firing,
    required this.time,
    required this.onPressed,
  });

  static const side = 48.0;

  /// 0..100 charge percentage.
  final double charge;
  final bool ready, firing;

  /// Seconds on the wall.
  final double time;
  final VoidCallback? onPressed;

  String get label => ready
      ? '궁극기 발사'
      : firing
      ? '궁극기 발사 중'
      : '궁극기 충전 ${charge.floor()}%';

  @override
  Widget build(BuildContext context) => Semantics(
    // own node: never merge "disabled" into the field/HUD around it
    container: true,
    button: true,
    enabled: onPressed != null,
    label: tr(label),
    excludeSemantics: true,
    onTap: ready ? onPressed : null,
    child: IgnorePointer(
      ignoring: !ready,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: audible(onPressed),
        child: SizedBox.square(
          dimension: side,
          child: CustomPaint(
            painter: _PawPainter(
              (charge / 100).clamp(0.0, 1.0),
              ready,
              firing,
              time,
            ),
          ),
        ),
      ),
    ),
  );
}

class _PawPainter extends CustomPainter {
  _PawPainter(this.charge, this.ready, this.firing, this.time);
  final double charge, time;
  final bool ready, firing;

  static const _w = 15.0, _h = 12.0;

  @override
  void paint(Canvas c, Size size) {
    final dot = PixelStage.cell * 360 / 420, cols = size.width / dot;
    final x = ((cols - _w) / 2).floorToDouble();
    final beat = (time * 4).floor() % 4;
    final y = ((cols - _h) / 2).floorToDouble() - (ready && beat == 1 ? 1 : 0);
    void paw(String name, {double from = 0, double opacity = 1}) {
      c.saveLayer(
        Rect.fromLTWH(x, y + from, _w, _h - from),
        Paint()..color = Kraft.white.withValues(alpha: opacity),
      );
      c.clipRect(Rect.fromLTWH(x, y + from, _w, _h - from), doAntiAlias: false);
      PixelStage.picture(c, name, Offset(x + _w / 2, y + _h / 2), 1);
      c.restore();
    }

    c.save();
    c.scale(dot);
    if (!ready) {
      paw('hud-paw-hollow', opacity: .45);
      if (firing) {
        if ((time * 8).floor().isEven) paw('hud-paw', opacity: .6);
      } else {
        // the outline rows are not part of the fill
        final rows = (10 * charge).floorToDouble();
        if (rows > 0) paw('hud-paw', from: _h - 1 - rows, opacity: .7);
      }
    } else {
      paw(beat < 2 ? 'hud-paw-lit' : 'hud-paw');
      final paint = Paint()
        ..isAntiAlias = false
        ..color = Kraft.white;
      for (final (sx, sy, on) in const [
        (-1.0, 0.0, 0),
        (15.0, 1.0, 1),
        (-1.0, 9.0, 2),
        (15.0, 10.0, 3),
      ]) {
        if (beat != on) continue;
        c.drawRect(Rect.fromLTWH(x + sx - 1, y + sy, 3, 1), paint);
        c.drawRect(Rect.fromLTWH(x + sx, y + sy - 1, 1, 3), paint);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_PawPainter old) =>
      old.charge != charge ||
      old.ready != ready ||
      old.firing != firing ||
      old.time != time;
}
