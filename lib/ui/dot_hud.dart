import 'package:flutter/material.dart';

import '../art/pixel_stage.dart';
import '../game/engine.dart';
import '../l10n/app_language.dart';
import 'audio_feedback.dart';
import 'game_theme.dart';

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

/// v14: the battle's top band on a pixel-stage house, in the same dots and
/// lettering as the field below it. Same facts and buttons as the plain one.
class DotHud extends StatelessWidget {
  const DotHud({
    super.key,
    required this.game,
    required this.title,
    required this.timer,
    required this.onPause,
    required this.onDetails,
  });
  final GameEngine game;
  final String title, timer;
  final VoidCallback? onPause, onDetails;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth, dot = width / PixelStage.columns;
      Widget words(String text, Color color, {Key? key}) => Text(
        text,
        key: key,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        textAlign: TextAlign.center,
        style: PixelStage.type(width, color),
      );
      Widget button(String tip, String icon, VoidCallback? tap) => IconButton(
        tooltip: tr(tip),
        onPressed: audible(tap),
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
        ),
        icon: DotIcon(icon, dot: dot),
      );
      Widget meter(
        String name,
        String full,
        String visible,
        double value,
        Color color,
        Key key, {
        String? icon,
      }) => Semantics(
        label: message('{0} · {1}', [name, full]),
        excludeSemantics: true,
        child: Row(
          children: [
            if (icon != null) ...[
              DotIcon(icon, dot: dot / 2, cells: 10),
              SizedBox(width: dot),
            ],
            words(visible, GameColors.textOnDark, key: key),
            SizedBox(width: dot * 2),
            Expanded(
              child: SizedBox(
                height: dot * 4,
                child: CustomPaint(
                  painter: _MeterPainter(value.clamp(0.0, 1.0), color, dot),
                ),
              ),
            ),
          ],
        ),
      );
      final hp = game.hp / game.maxHp;
      return Container(
        key: const Key('battle-hud-panel'),
        decoration: BoxDecoration(
          color: PixelStage.ink,
          border: Border(
            bottom: BorderSide(color: PixelStage.bandEdge, width: dot),
          ),
        ),
        padding: EdgeInsets.fromLTRB(dot * 3, 0, dot * 2, dot * 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  DotIcon(game.nightStage ? 'icon-moon' : 'icon-sun', dot: dot),
                  SizedBox(width: dot * 2),
                  Semantics(
                    header: true,
                    label: tr(title),
                    excludeSemantics: true,
                    child: words(
                      '${game.worldIndex + 1}-${game.stage.sector + 1}',
                      PixelStage.gold,
                    ),
                  ),
                  Expanded(
                    child: Semantics(
                      label: tr(timer),
                      excludeSemantics: true,
                      child: words(
                        timer.split(' / ').first,
                        GameColors.textOnDark,
                      ),
                    ),
                  ),
                  button('전투 정보', 'icon-book', onDetails),
                  button('일시정지', 'icon-pause', onPause),
                ],
              ),
            ),
            SizedBox(
              height: dot * 8,
              child: Row(
                children: [
                  Expanded(
                    child: meter(
                      '체력',
                      'HP ${game.hp.ceil()}/${game.maxHp.ceil()}',
                      '${game.hp.ceil()}',
                      hp,
                      hp < .3 ? PixelStage.low : PixelStage.life,
                      const Key('combat-hp'),
                      icon: 'icon-heart',
                    ),
                  ),
                  SizedBox(width: dot * 4),
                  Expanded(
                    child: meter(
                      '경험치',
                      'Lv.${game.level} · XP ${(game.xp / game.xpNeeded * 100).clamp(0, 100).floor()}%',
                      'Lv.${game.level}',
                      game.xp / game.xpNeeded,
                      PixelStage.growth,
                      const Key('combat-xp'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _MeterPainter extends CustomPainter {
  _MeterPainter(this.value, this.color, this.dot);
  final double value, dot;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cells = (size.width / dot).floor();
    void box(int x, int y, int w, int h, Color color) => canvas.drawRect(
      Rect.fromLTWH(x * dot, y * dot, w * dot, h * dot),
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );
    box(0, 0, cells, 4, PixelStage.bandEdge);
    final fill = value <= 0 ? 0 : (cells * value).round().clamp(1, cells);
    box(0, 0, fill, 4, color);
    box(0, 0, fill, 1, Color.lerp(color, GameColors.textOnDark, .5)!);
    box(0, 3, fill, 1, Color.lerp(color, PixelStage.ink, .3)!);
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.value != value || old.color != color || old.dot != dot;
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
