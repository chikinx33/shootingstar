import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/dot_screen.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/part_kit.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'audio_feedback.dart';
import 'game_theme.dart';
import 'kraft.dart';
import 'part_tile.dart';

Text _word(
  String text, {
  Color color = Kraft.ink,
  double size = GameType.body,
  bool rim = false,
}) => Text(
  text,
  maxLines: 1,
  softWrap: false,
  textAlign: TextAlign.center,
  style: GameType.style(
    size,
    color: color,
  ).copyWith(shadows: rim ? GameType.rim(size, Kraft.dark) : null),
);

/// Opens the box over the whole screen: it lands, shakes, light of the best
/// part leaks out, and the parts jump to their places, the best one last.
Future<void> showPartBox(
  BuildContext context,
  List<KitPiece> found, {
  bool still = false,
}) => Navigator.of(context, rootNavigator: true).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (_, _, _) => PartBoxShow(found: found, still: still),
  ),
);

class PartBoxShow extends StatefulWidget {
  const PartBoxShow({super.key, required this.found, this.still = false});
  final List<KitPiece> found;
  final bool still;

  @override
  State<PartBoxShow> createState() => _PartBoxShowState();
}

class _PartBoxShowState extends State<PartBoxShow>
    with SingleTickerProviderStateMixin {
  /// Alike ones together, the best at the end.
  late final List<(KitPiece, int)> stacks = () {
    final count = <KitPiece, int>{};
    for (final p in widget.found) {
      count[p] = (count[p] ?? 0) + 1;
    }
    final out = [for (final e in count.entries) (e.key, e.value)];
    out.sort((a, b) {
      final g = a.$1.grade.compareTo(b.$1.grade);
      return g != 0
          ? g
          : KitKind.all.indexOf(a.$1.kind) - KitKind.all.indexOf(b.$1.kind);
    });
    return out;
  }();
  int get best => stacks.last.$1.grade;

  /// Shaking, then one part after the other, then the best is held up.
  static const shake = 700, flight = 260;
  int get apart => stacks.length <= 3 ? 170 : 60;
  int get total =>
      shake + apart * (stacks.length - 1) + flight + (best >= 3 ? 500 : 200);

  late final _show = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: total),
  )..addListener(_cues);
  int _cue = 0;
  bool _ready = false;

  void _cues() {
    final ms = _show.value * total;
    if (_cue == 0 && ms >= shake) {
      _cue = 1;
      HapticFeedback.mediumImpact();
      AudioDirector.current?.play('reward');
    }
    final last = shake + apart * (stacks.length - 1) + flight;
    if (_cue == 1 && ms >= last) {
      _cue = 2;
      if (best >= 2) {
        HapticFeedback.heavyImpact();
        AudioDirector.current?.play('upgrade');
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    if (widget.still || !ShipSpriteArt.liveMotion(context)) {
      _show.value = 1;
    } else {
      _show.forward();
    }
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  void _tap() {
    if (_show.value < 1) {
      _show.value = 1;
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Semantics(
      label: [
        for (final (p, n) in stacks)
          '${tr(p.gradeName)} ${tr(p.kind.name)} ×$n',
      ].join(', '),
      child: GestureDetector(
        key: const Key('part-box-show'),
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: LayoutBuilder(
          builder: (context, box) {
            final bar = MediaQuery.paddingOf(context).bottom;
            final grid = _Grid(box.biggest, stacks.length, bar);
            return AnimatedBuilder(
              animation: _show,
              builder: (context, _) => Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ShowPainter(this, grid, _show.value * total),
                    ),
                  ),
                  if (_show.value == 1) ...[
                    for (var i = 0; i < stacks.length; i++)
                      Positioned(
                        left: (grid.at(i).dx - grid.wide / 2) * Dots.cell,
                        width: grid.wide * Dots.cell,
                        top: (grid.at(i).dy + grid.tall / 2 + 1) * Dots.cell,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _word(
                            grid.big
                                ? tr(stacks[i].$1.kind.name)
                                : '×${stacks[i].$2}',
                            color: Kraft.white,
                            rim: true,
                          ),
                        ),
                      ),
                    if (best >= 1)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: (grid.top - 26) * Dots.cell,
                        child: _word(
                          message('{0}!', [tr(kitGradeNames[best])]),
                          color: Kraft.rarity[best],
                          size: GameType.title,
                          rim: true,
                        ),
                      ),
                    Positioned(
                      left: 70,
                      right: 70,
                      bottom: 24 + bar,
                      height: 60,
                      child: CheeseButton(
                        key: const Key('part-box-done'),
                        label: '챙기기',
                        onPressed: audible(() => Navigator.pop(context)),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

/// Where the parts land, in picture dots.
class _Grid {
  /// [bar] is the phone's own strip at the foot; only the dark runs under it.
  _Grid(Size size, this.count, double bar)
    : w = size.width / Dots.cell,
      h = size.height / Dots.cell,
      clear = (size.height - bar) / Dots.cell;
  final double w, h, clear;
  final int count;

  bool get big => count <= 3;
  double get wide => big ? 42 : 25;
  double get tall => big ? 23 : 17;
  int get columns => big ? math.min(3, count) : 5;
  int get rows => (count / columns).ceil();
  double get step => big ? 40 : 25;
  double get top => (clear * .4 - rows * step / 2).roundToDouble();
  Offset get box =>
      Offset((w / 2).roundToDouble(), (clear * .72).roundToDouble());

  Offset at(int i) {
    final row = i ~/ columns;
    final here = math.min(columns, count - row * columns);
    return Offset(
      (w / 2 + (i % columns - (here - 1) / 2) * wide).roundToDouble(),
      top + row * step + tall / 2,
    );
  }
}

class _ShowPainter extends CustomPainter {
  _ShowPainter(this.show, this.grid, this.ms)
    : super(repaint: TownArt.revision);
  final _PartBoxShowState show;
  final _Grid grid;
  final double ms;

  @override
  void paint(Canvas c, Size size) {
    const shake = _PartBoxShowState.shake, flight = _PartBoxShowState.flight;
    c.save();
    c.scale(Dots.cell);
    final paint = Paint()..isAntiAlias = false;
    void all(Color color) => c.drawRect(
      Rect.fromLTWH(0, 0, grid.w + 1, grid.h + 1),
      paint..color = color,
    );
    all(Kraft.dark.withValues(alpha: .86 * (ms / 160).clamp(0.0, 1.0)));
    final glow = Kraft.rarity[show.best];
    final turn = (ms / 110).floor();
    // it drops in, then rattles harder and harder
    final drop = (ms / 200).clamp(0.0, 1.0);
    var box = grid.box - Offset(0, ((1 - drop * drop) * 130).roundToDouble());
    if (drop == 1 && ms < 260) box += const Offset(0, 2);
    final open = ms >= shake;
    if (!open && ms > 300) {
      final hard = ms > 520 ? 2.0 : 1.0;
      box += Offset((ms / 45).floor().isEven ? hard : -hard, 0);
    }
    final leak = ((ms - 320) / (shake - 320)).clamp(0.0, 1.0);
    if (leak > 0 && ms < shake + 500) {
      PartPictures.rays(
        c,
        box - const Offset(0, 22),
        glow,
        turn,
        24 + 34 * leak,
      );
    }
    if (open) HangarArt.prop(c, 'box-back', box.dx - 52, box.dy - 25);
    if (open && ms < shake + 450) {
      c.drawRect(
        Rect.fromLTWH(box.dx - 28, box.dy - 7, 56, 6),
        paint..color = Kraft.white,
      );
    }
    void part(int i) {
      final t = ((ms - shake - i * show.apart) / flight).clamp(0.0, 1.0);
      if (t <= 0) return;
      final to = grid.at(i), from = box - const Offset(0, 14);
      final (piece, _) = show.stacks[i];
      final star = i == show.stacks.length - 1 && piece.grade >= 2;
      PartPictures.piece(
        c,
        piece,
        Offset.lerp(from, to, Curves.easeOut.transform(t))! -
            Offset(0, math.sin(t * math.pi) * 22),
        small: !grid.big,
        white: t < .3 || (star && t < 1),
      );
      final hit = (ms - shake - i * show.apart - flight) / 260;
      if (grid.big || star) PartPictures.strokes(c, to, hit, from: 16);
    }

    if (open) {
      // the light of the best one lies under all of them
      final n = show.stacks.length - 1;
      if (show.best >= 2 && ms >= shake + n * show.apart + flight) {
        PartPictures.rays(
          c,
          grid.at(n),
          glow,
          turn,
          (grid.big ? 40 : 30) + show.best * 2,
        );
      }
      for (var i = 0; i < show.stacks.length; i++) {
        part(i);
      }
    }
    HangarArt.prop(c, 'box-front', box.dx - 44, box.dy);
    if (!open) {
      // light squeezes out under the lid, which lifts a little on every knock
      final gape = leak == 0 ? 0.0 : ((ms / 45).floor().isEven ? 3.0 : 1.0);
      if (gape > 0) {
        c.drawRect(
          Rect.fromLTWH(box.dx - 42, box.dy - gape, 84, gape + 1),
          paint..color = glow,
        );
      }
      HangarArt.prop(c, 'box-lid', box.dx - 46, box.dy - 14 - gape);
    } else if (ms < shake + 420) {
      final t = (ms - shake) / 420;
      HangarArt.prop(
        c,
        'box-lid',
        (box.dx - 46 + 60 * t).roundToDouble(),
        (box.dy - 20 - 150 * t + 90 * t * t).roundToDouble(),
      );
    }
    if (open && ms < shake + 90) all(Kraft.white.withValues(alpha: .6));
    c.restore();
  }

  @override
  bool shouldRepaint(_ShowPainter old) => old.ms != ms;
}
