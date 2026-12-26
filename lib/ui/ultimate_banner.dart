import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import 'game_theme.dart';
import 'sky_text.dart';

/// A name stamped on the battle: a fusion, or the robot of the grand merge.
/// [t] runs 1 → 0.
class UltimateBanner extends StatelessWidget {
  const UltimateBanner({
    super.key,
    required this.name,
    required this.t,
    required this.over,
    this.at = -.2,
    this.band = false,
  });
  final String name, over;
  final double t;

  /// How high it stands (-1 top, 1 bottom).
  final double at;

  /// Stamped on a dark band that shoots across the screen.
  final bool band;

  @override
  Widget build(BuildContext context) {
    // white and a step high for two beats, then it sits; it blinks away
    final landing = t > .94;
    if (t < .12 && (t * 60).floor().isEven) return const SizedBox.shrink();
    return IgnorePointer(
      child: Align(
        alignment: Alignment(0, at),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (band)
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: ((1 - t) * 9).clamp(.2, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: GameColors.night,
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: Kraft.cheeseLit,
                          width: 2 * Dots.cell,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Align(
              heightFactor: 1,
              widthFactor: band ? null : 1,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: band ? 5 * Dots.cell : 0,
                ),
                child: Transform.translate(
                  offset: Offset(0, landing ? -3 * Dots.cell : 0),
                  child: SkyTitle(
                    name,
                    over: over,
                    color: landing ? Kraft.white : Kraft.cheeseLit,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
