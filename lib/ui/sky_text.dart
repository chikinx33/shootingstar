import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../l10n/app_language.dart';
import 'game_theme.dart';

/// Lettering that stands straight on the battlefield: no box behind it, only
/// a dark rim thick enough to be read over the street and the bullets.
class SkyText extends StatelessWidget {
  const SkyText(
    this.text, {
    super.key,
    this.color = Kraft.tape,
    this.size = GameType.body,
  });
  final String text;
  final Color color;

  /// [GameType.body] or [GameType.title].
  final double size;

  static const _around = [
    Offset(-1, 0),
    Offset(1, 0),
    Offset(0, -1),
    Offset(0, 1),
    Offset(-1, -1),
    Offset(1, -1),
    Offset(-1, 1),
    Offset(1, 1),
  ];

  @override
  Widget build(BuildContext context) => Text(
    tr(text),
    maxLines: 2,
    textAlign: TextAlign.center,
    style: GameType.style(size, color: color).copyWith(
      shadows: [
        for (final at in _around)
          Shadow(color: Kraft.dark, offset: at * Dots.cell),
        const Shadow(color: Kraft.dark, offset: Offset(0, Dots.cell * 1.5)),
      ],
    ),
  );
}

/// One line that hops in when its words change.
class SkyLine extends StatelessWidget {
  const SkyLine(this.text, {super.key, this.color = Kraft.tape, this.hop});
  final String text;
  final Color color;

  /// Hops again only when this changes (a countdown keeps still).
  final Object? hop;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: TweenAnimationBuilder<double>(
      key: ValueKey(hop ?? text),
      tween: Tween(begin: 4, end: 0),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutBack,
      builder: (context, up, child) => Transform.translate(
        offset: Offset(0, up.roundToDouble() * Dots.cell),
        child: child,
      ),
      child: SkyText(text, color: color),
    ),
  );
}

/// Big words with a small line under them. What follows the first " · " goes
/// to the small line.
class SkyTitle extends StatelessWidget {
  const SkyTitle(this.text, {super.key, this.over, this.color = Kraft.tape});
  final String text;
  final String? over;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final words = tr(text).split(' · ');
    return Semantics(
      liveRegion: true,
      label: tr(text),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (over != null) SkyText(over!),
          SkyText(words.first, color: color, size: GameType.title),
          if (words.length > 1) SkyText(words.skip(1).join(' ')),
        ],
      ),
    );
  }
}
