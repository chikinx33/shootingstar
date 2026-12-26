import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/pixel_stage.dart';
import '../game/engine.dart';
import '../l10n/app_language.dart';
import 'audio_feedback.dart';
import 'dot_hud.dart';
import 'game_theme.dart';
import 'sky_text.dart';

/// What a flight has to say, laid straight over the street: a thin line that
/// fills up to the next card, five hearts, the pause sign and, while a boss
/// is here, its bar. Everything else is the sky's.
class BattleHud extends StatefulWidget {
  const BattleHud({
    super.key,
    required this.game,
    required this.time,
    required this.onPause,
    this.quiet = false,
  });
  final GameEngine game;

  /// Seconds on the wall, whatever the flight's own time does.
  final double time;
  final VoidCallback? onPause;

  /// Only the pause sign: the sortie is still being shown.
  final bool quiet;

  /// Picture dots from the top: the hearts' row, and all of it with a boss.
  static const rows = 20, bossRows = 28;

  @override
  State<BattleHud> createState() => _BattleHudState();
}

class _BattleHudState extends State<BattleHud> {
  /// Where the hearts and the boss bar stood a moment ago; what was lost
  /// stays white until these catch up.
  late double _life = _hp, _boss = _bossHp;
  late double _time = widget.time;
  double _bossIn = 0;

  double get _hp => (widget.game.hp / widget.game.maxHp).clamp(0.0, 1.0);
  double get _bossHp => widget.game.bossHealth.clamp(0.0, 1.0);

  @override
  void didUpdateWidget(BattleHud old) {
    super.didUpdateWidget(old);
    final g = widget.game;
    if (!identical(old.game, g)) {
      _life = _hp;
      _time = widget.time;
    }
    final dt = (widget.time - _time).clamp(0.0, .1);
    _time = widget.time;
    _life = g.hurtFlash > .3 ? _life : _life - dt * .8;
    _life = math.max(_life, _hp);
    if (g.boss == null) {
      _bossIn = 0;
      _boss = 1;
    } else {
      _bossIn = math.min(1, _bossIn + dt / .4);
      _boss = math.max(_bossHp, _boss - dt * .12);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final g = widget.game;
    return LayoutBuilder(
      builder: (context, box) {
        final dot = box.maxWidth / PixelStage.columns;
        Widget told(String label, Rect at, Key key) => Positioned.fromRect(
          rect: Rect.fromLTWH(
            at.left * dot,
            at.top * dot,
            at.width * dot,
            at.height * dot,
          ),
          child: IgnorePointer(
            child: Semantics(
              key: key,
              label: label,
              child: const SizedBox.expand(),
            ),
          ),
        );
        return Semantics(
          label: tr('전투 HUD'),
          container: true,
          explicitChildNodes: true,
          child: SizedBox(
            key: const Key('battle-hud-panel'),
            height: BattleHud.bossRows * dot,
            child: Stack(
              children: [
                if (!widget.quiet && g.smallHours && g.reached > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 19 * dot,
                    child: IgnorePointer(
                      child: SkyLine(
                        message('파도 {0}', [g.reached]),
                        key: const Key('combat-wave'),
                        hop: g.reached,
                      ),
                    ),
                  ),
                if (!widget.quiet) ...[
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _HudPainter(
                          life: _hp,
                          lost: _life,
                          hurt: g.hurtFlash,
                          card: g.cardGauge,
                          boss: g.boss == null ? null : _bossHp,
                          bossLost: _boss,
                          bossIn: _bossIn,
                          shielded: !g.bossExposed,
                          time: widget.time,
                          hearts: 5 + g.growth.hearts,
                        ),
                      ),
                    ),
                  ),
                  told(
                    message('{0} · {1}', [
                      '다음 카드',
                      '${(g.cardGauge * 100).floor()}%',
                    ]),
                    const Rect.fromLTWH(3, 1, 129, 5),
                    const Key('combat-xp'),
                  ),
                  told(
                    message('{0} · {1}', [
                      '체력',
                      'HP ${g.hp.ceil()}/${g.maxHp.ceil()}',
                    ]),
                    Rect.fromLTWH(3, 8, 60.0 + 12 * g.growth.hearts, 10),
                    const Key('combat-hp'),
                  ),
                  if (g.boss != null)
                    told(
                      message('보스 {0}단계, {1}', [g.bossPhase + 1, g.bossCue]),
                      const Rect.fromLTWH(14, 21, 107, 6),
                      const Key('combat-boss'),
                    ),
                ],
                Positioned(
                  right: 0,
                  top: 13 * dot - 24,
                  child: IconButton(
                    tooltip: tr('일시정지'),
                    onPressed: audible(widget.onPause),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                    ),
                    icon: DotIcon('hud-pause', dot: dot),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HudPainter extends CustomPainter {
  _HudPainter({
    required this.life,
    required this.lost,
    required this.hurt,
    required this.card,
    required this.boss,
    required this.bossLost,
    required this.bossIn,
    required this.shielded,
    required this.time,
    this.hearts = 5,
  });

  /// Five, and one more for each the cat tower has given.
  final int hearts;
  final double life, lost, hurt, card, bossLost, bossIn, time;
  final double? boss;
  final bool shielded;

  /// Quarters of a heart, so that being alive never shows none.
  int _quarters(double v) =>
      (v * hearts * 4 - .001).ceil().clamp(0, hearts * 4);

  /// How much of a heart's 11 columns its quarters cover.
  static const _reach = [0.0, 4.0, 6.0, 8.0, 11.0];

  @override
  void paint(Canvas c, Size size) {
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) {
      if (w > 0) c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    }

    /// A trough with cut corners.
    void trough(double x, double y, double w, double h) {
      cell(x + 1, y, w - 2, h, Kraft.dark);
      cell(x, y + 1, w, h - 2, Kraft.dark);
      cell(x + 1, y + 1, w - 2, h - 2, Kraft.tape);
    }

    c.save();
    c.scale(size.width / PixelStage.columns);

    // to the next card
    trough(3, 2, 129, 4);
    final reach = (127 * card).floorToDouble();
    cell(4, 3, reach, 1, Kraft.cheeseLit);
    cell(4, 4, reach, 1, Kraft.cheese);
    if (reach > 0) cell(3 + reach, 3, 1, 2, Kraft.white);

    // hearts
    final now = _quarters(life), was = _quarters(lost);
    final shake = hurt > .4 ? ((hurt * 40).floor().isEven ? 1.0 : -1.0) : 0.0;
    final beat = now <= 4 && (time * 3).floor().isEven ? -1.0 : 0.0;
    for (var i = 0; i < hearts; i++) {
      final x = 3.0 + i * 12 + shake, y = 8.0 + (i == 0 ? beat : 0);
      void part(String name, int quarters) {
        final n = (quarters - i * 4).clamp(0, 4);
        if (n == 0) return;
        c.save();
        c.clipRect(Rect.fromLTWH(x, y, _reach[n], 10), doAntiAlias: false);
        PixelStage.picture(c, name, Offset(x + 5.5, y + 5), 1);
        c.restore();
      }

      part('hud-hollow', hearts * 4);
      if (was > now) part('hud-white', was);
      part('hud-heart', now);
    }

    // the boss: its bar opens from the middle
    final health = boss;
    if (health != null) {
      final half = (54 * bossIn).roundToDouble();
      if (half > 2) {
        c.save();
        c.clipRect(
          Rect.fromLTWH(68 - half, 21, half * 2, 6),
          doAntiAlias: false,
        );
        trough(14, 21, 107, 6);
        double x(double v) => (105 * v).ceilToDouble();
        final (face, lit, dim) = shielded
            ? (PixelStage.growth, Kraft.white, PixelStage.bandEdge)
            : (Kraft.tomato, Kraft.cheeseLit, Kraft.lack);
        cell(15, 22, x(bossLost), 4, Kraft.white);
        cell(15, 22, x(health), 4, face);
        cell(15, 22, x(health), 1, Color.lerp(face, lit, .5)!);
        cell(15, 25, x(health), 1, Color.lerp(face, dim, .6)!);
        // where it changes its ways
        for (final at in const [.3, .65]) {
          cell(15 + x(at), 22, 1, 4, Kraft.dark);
        }
        c.restore();
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_HudPainter old) => true;
}
