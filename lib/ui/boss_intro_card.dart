import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../data/campaign.dart';
import '../l10n/app_language.dart';
import 'game_theme.dart';
import 'sky_text.dart';

/// A commander arrives: its name crosses the sky and is gone. The boss itself
/// is right there, so there is no portrait and nothing covers the fight.
class BossIntroCard extends StatefulWidget {
  const BossIntroCard({
    super.key,
    required this.world,
    required this.arrival,
    this.name,
  });

  final int world;

  /// Of a boss that belongs to no house.
  final String? name;

  /// Changes on every arrival so the name crosses for each commander.
  final int arrival;

  static const crossing = Duration(milliseconds: 1400);

  @override
  State<BossIntroCard> createState() => _BossIntroCardState();
}

class _BossIntroCardState extends State<BossIntroCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: BossIntroCard.crossing,
  );

  @override
  void initState() {
    super.initState();
    if (widget.arrival > 0) _show.forward();
  }

  @override
  void didUpdateWidget(BossIntroCard old) {
    super.didUpdateWidget(old);
    if (old.arrival != widget.arrival && widget.arrival > 0) {
      _show.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  /// In dots from the middle: rushes in, drifts past, rushes out.
  static double _at(double t) => t < .18
      ? 6 + 134 * (1 - Curves.easeOutCubic.transform(t / .18))
      : t > .84
      ? -6 - 134 * Curves.easeInCubic.transform((t - .84) / .16)
      : 6 - 12 * (t - .18) / .66;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final w = widget.world.clamp(0, bossNames.length - 1);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _show,
        builder: (context, child) {
          final t = _show.value;
          if (t <= 0 || t >= 1) return const SizedBox.shrink();
          return CustomPaint(
            painter: _GustPainter(t),
            child: Align(
              alignment: const Alignment(0, -.16),
              child: Transform.translate(
                offset: Offset(_at(t).roundToDouble() * Dots.cell, 0),
                child: child,
              ),
            ),
          );
        },
        child: Padding(
          key: const Key('boss-intro-card'),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SkyText(
            widget.name ?? bossNames[w],
            size: GameType.title,
            color: Kraft.cheeseLit,
          ),
        ),
      ),
    );
  }
}

/// The wind the name comes on.
class _GustPainter extends CustomPainter {
  _GustPainter(this.t);
  final double t;

  @override
  void paint(Canvas c, Size size) {
    final cols = size.width / Dots.cell;
    final y = (size.height / Dots.cell * .42).roundToDouble();
    final paint = Paint()
      ..isAntiAlias = false
      ..color = Kraft.tape;
    c.save();
    c.scale(Dots.cell);
    for (final (row, long, late) in const [
      (-13.0, 34.0, .0),
      (-9.0, 20.0, .1),
      (11.0, 28.0, .05),
      (15.0, 40.0, .14),
    ]) {
      final x = cols * (1.2 - (t * 1.7 - late) * 1.5);
      c.drawRect(Rect.fromLTWH(x.roundToDouble(), y + row, long, 1), paint);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_GustPainter old) => old.t != t;
}

/// After each commander falls, the Vacuum King grumbles over the wreck: a
/// flickering silhouette and one line. The controls are at rest just then.
class VacuumKingTransmission extends StatefulWidget {
  const VacuumKingTransmission({super.key, required this.defeat});

  /// Changes on every defeat so the transmission replays.
  final int defeat;

  static const lines = [
    '흐으읍… 고작 고양이 따위가?!',
    '내 함대를 감히… 다음 사령관을 보내라!',
    '봉인이 버티는 것도 지금뿐이다, 털뭉치들!',
    '크윽… 청소기 소리가 무섭지 않단 말이냐?',
  ];

  @override
  State<VacuumKingTransmission> createState() => _VacuumKingTransmissionState();
}

class _VacuumKingTransmissionState extends State<VacuumKingTransmission>
    with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );

  @override
  void didUpdateWidget(VacuumKingTransmission old) {
    super.didUpdateWidget(old);
    if (old.defeat != widget.defeat && widget.defeat > 0) {
      _show.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final line = VacuumKingTransmission
        .lines[widget.defeat % VacuumKingTransmission.lines.length];
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _show,
        builder: (context, child) {
          final t = _show.value;
          // a bad signal: it blinks on, and blinks off
          final gone = (t < .08 || t > .92) && (t * 50).floor().isEven;
          if (t <= 0 || t >= 1 || gone) return const SizedBox.shrink();
          return child!;
        },
        child: Align(
          alignment: const Alignment(0, -.1),
          child: Padding(
            key: const Key('vacuum-king-transmission'),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/art/story_v11/vacuum_king.webp',
                  width: 64,
                  height: 80,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.none,
                ),
                const SizedBox(height: 8),
                SkyText(line),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
