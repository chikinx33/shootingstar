import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import 'game_theme.dart';
import 'sky_text.dart';

/// The name of an ultimate, stamped on the slowed-down battle. [t] runs 1 → 0.
class UltimateBanner extends StatelessWidget {
  const UltimateBanner({
    super.key,
    required this.name,
    required this.t,
    this.over = '궁극 변신!',
  });
  final String name, over;
  final double t;

  @override
  Widget build(BuildContext context) {
    // white and a step high for two beats, then it sits; it blinks away
    final landing = t > .94;
    if (t < .12 && (t * 60).floor().isEven) return const SizedBox.shrink();
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -.2),
        child: Transform.translate(
          offset: Offset(0, landing ? -3 * Dots.cell : 0),
          child: SkyTitle(
            name,
            over: over,
            color: landing ? Kraft.white : Kraft.cheeseLit,
          ),
        ),
      ),
    );
  }
}
