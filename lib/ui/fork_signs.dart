import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../game/engine.dart';
import '../l10n/app_language.dart';
import 'game_theme.dart';
import 'kraft.dart';

/// The two cardboard signs over the roads of a fork: where each one leads,
/// what is there, and on a red strip what it costs. They only tell; the cat
/// chooses by flying in.
class ForkSigns extends StatelessWidget {
  const ForkSigns({super.key, required this.game, required this.size});
  final GameEngine game;
  final Size size;

  static const width = 152.0, _low = 96.0;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final f = game.fork;
    if (f == null) return const SizedBox.shrink();
    final waiting = f.stage == ForkStage.wait;
    if (!waiting && (f.stage != ForkStage.enter || f.paid)) {
      return const SizedBox.shrink();
    }
    final k = size.width / 420;
    final still = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: Stack(
        children: [
          for (var i = 0; i < 2; i++)
            () {
              final at = (game.forkSpot(i) - game.camera) * k;
              // up and down only by whole dots
              var y = at.dy - 24 * Dots.cell - _low;
              if (waiting && !still) {
                final t = (f.time / .34 - i * .3).clamp(0.0, 1.0);
                y -= (1 - Curves.easeOutBack.transform(t)) * 220;
              }
              final mine = f.taken == i;
              if (!waiting && !mine) {
                y -= still ? 900 : f.time * f.time * 2600;
              }
              return Positioned(
                left: (at.dx - width / 2).clamp(
                  i == 0 ? 4.0 : size.width / 2 + 2,
                  i == 0 ? size.width / 2 - 2 - width : size.width - 4 - width,
                ),
                top: math.max(-300, Dots.snapCell(y)),
                width: width,
                height: _low,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: _Sign(
                    f.roads[i],
                    key: ValueKey('fork-sign-$i'),
                    lit: f.over == i || mine,
                    flash: mine && f.time < .1,
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

class _Sign extends StatelessWidget {
  const _Sign(this.road, {super.key, required this.lit, required this.flash});
  final Road road;
  final bool lit, flash;

  @override
  Widget build(BuildContext context) {
    Widget word(String text, Color color) => Text(
      tr(text),
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      style: GameType.style(
        GameType.body,
        color: color,
      ).copyWith(height: 1.125),
    );
    return Semantics(
      label: [
        tr(road.title),
        tr(road.gain),
        if (road.cost.isNotEmpty) tr(road.cost),
      ].join(', '),
      excludeSemantics: true,
      child: KraftBox(
        face: flash
            ? Kraft.white
            : lit
            ? Kraft.cheese
            : Kraft.face,
        shade: lit ? Kraft.cheeseDim : Kraft.shade,
        edge: lit ? Kraft.cheeseLip : Kraft.lip,
        ribs: false,
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            word(road.title, Kraft.ink),
            const SizedBox(height: 4),
            word(road.gain, Kraft.soft),
            if (road.cost.isNotEmpty) ...[
              const SizedBox(height: 4),
              ColoredBox(
                color: Kraft.tomato,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: word(road.cost, Kraft.white),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
