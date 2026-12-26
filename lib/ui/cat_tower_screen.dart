import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/dot_screen.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/cat_tower.dart';
import '../data/profile.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'arcade_home_widgets.dart' show CurrencyArt;
import 'audio_feedback.dart';
import 'game_theme.dart';
import 'kraft.dart';
import 'part_tile.dart';

/// 캣타워: one way up, a step at a time. The cat hops onto the next step,
/// takes what lies there and keeps it for every flight. A finger moves the
/// view up and down; the touch of a step tells what is on it.
class CatTowerScreen extends StatefulWidget {
  const CatTowerScreen({
    super.key,
    required this.profile,
    required this.onChallenge,
  });
  final Profile profile;

  /// The harder flights over houses already looked after.
  final VoidCallback onChallenge;

  @override
  State<CatTowerScreen> createState() => _CatTowerScreenState();
}

/// Places on the tower, in picture dots (tools/pixel_art/tower.py).
abstract final class TowerPlan {
  static const step = 30.0, floor = 150.0, ground = 14.0;

  /// Middle of the top of step [n], up from the foot of the tower.
  static Offset at(int n) => Offset(
    n <= 0
        ? 40
        : n % CatTower.perFloor == 0
        ? 67
        : n.isOdd
        ? 95
        : 39,
    n <= 0 ? 6 : -n * step,
  );
  static String prize(int n) => 'prize-${CatTower.prize(n).name}';
}

class _CatTowerScreenState extends State<CatTowerScreen>
    with TickerProviderStateMixin {
  Profile get p => widget.profile;
  late final _hop =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 380),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _land();
      });

  /// The prize shows itself after the landing.
  late final _joy = AnimationController(vsync: this);
  late final _view = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..addListener(_goHome);
  final _beat = ValueNotifier(0);

  /// How far the finger has moved the view away from the cat, in steps.
  final _look = ValueNotifier(0.0);
  double _from = 0;
  Timer? _clock;
  bool _live = false, _again = false;

  /// The step the panel tells about, if not the next one.
  int? _asked;

  int get _now => p.kit.tower;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _live = ShipSpriteArt.liveMotion(context) && !p.reducedEffects;
    final run = _live && TickerMode.valuesOf(context).enabled;
    if (run && _clock == null) {
      _clock = Timer.periodic(
        const Duration(milliseconds: 160),
        (_) => _beat.value++,
      );
    } else if (!run) {
      _clock?.cancel();
      _clock = null;
    }
    unawaited(HangarArt.load());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _hop.dispose();
    _joy.dispose();
    _view.dispose();
    _beat.dispose();
    _look.dispose();
    super.dispose();
  }

  void _climb() {
    if (_hop.isAnimating) {
      // a quick paw: land now and go on
      _again = true;
      _hop.value = 1;
      return;
    }
    if (!p.canClimb) {
      AudioDirector.current?.play('error');
      return;
    }
    setState(() => _asked = null);
    _home();
    if (!_live) {
      p.climbTower();
      return;
    }
    AudioDirector.current?.play('pick');
    _joy.value = 0;
    _hop.forward(from: 0);
  }

  void _land() {
    if (!mounted || !p.climbTower()) return;
    final big = CatTower.prize(_now).big;
    big ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    if (big) AudioDirector.current?.play('reward');
    _hop.value = 0;
    _joy
      ..duration = Duration(milliseconds: big ? 1700 : 800)
      ..forward(from: 0);
    if (_again) {
      _again = false;
      _climb();
    }
  }

  // ------------------------------------------------------------- the view
  void _goHome() => _look.value = _from * (1 - _view.value);

  void _home() {
    _from = _look.value;
    if (_live && _from != 0) {
      _view.forward(from: 0);
    } else {
      _look.value = 0;
    }
  }

  void _drag(DragUpdateDetails d) {
    _view.stop();
    _look.value = (_look.value + d.delta.dy / Dots.cell / TowerPlan.step).clamp(
      -_now.toDouble(),
      (CatTower.top - _now).toDouble(),
    );
  }

  void _touch(Offset at, _TowerView view) {
    final spot = Offset(at.dx / Dots.cell, at.dy / Dots.cell - view.foot);
    int? near;
    for (var n = 1; n <= CatTower.top; n++) {
      final step = TowerPlan.at(n);
      if ((spot.dx - step.dx).abs() < 26 &&
          spot.dy < step.dy + 8 &&
          spot.dy > step.dy - 24) {
        near = n;
      }
    }
    AudioDirector.current?.play('select');
    setState(() => _asked = near == _now + 1 ? null : near);
    if (near == null) _home();
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final rows = box.maxHeight / Dots.cell;
          _TowerView view() => _TowerView(
            rows: rows,
            panel: 55,
            climbed: _now,
            hop: _hop.value,
            look: _look.value,
          );
          return Stack(
            key: const Key('cat-tower'),
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: _drag,
                  onTapUp: (d) => _touch(d.localPosition, view()),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _TowerPainter(
                        state: this,
                        view: view,
                        night: p.nightSortie,
                        hull: p.selectedShip.clamp(0, 2),
                        asked: _asked,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(left: 8, top: 8, child: _sign()),
              Positioned(
                right: 8,
                top: 8,
                width: 88,
                child: KraftButton(
                  key: const Key('open-challenge'),
                  label: '도전',
                  onPressed: audible(widget.onChallenge),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 64,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _joy,
                    builder: (_, _) => _cheer(),
                  ),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                height: 52 * Dots.cell,
                child: _panel(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _text(String t, {Color color = Kraft.ink, double? size, bool? rim}) =>
      Text(
        t,
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
        style: GameType.style(size ?? GameType.body, color: color).copyWith(
          shadows: rim == true
              ? GameType.rim(size ?? GameType.body, Kraft.dark)
              : null,
        ),
      );

  /// Which floor it is; a touch shows all that was gathered so far.
  Widget _sign() => Semantics(
    button: true,
    label: message('{0}층', [CatTower.floor(_now) + 1]),
    excludeSemantics: true,
    onTap: audible(_showAll),
    child: GestureDetector(
      key: const Key('tower-sign'),
      onTap: audible(_showAll),
      child: KraftBox(
        lip: 3,
        ribs: false,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: SizedBox(
          height: 24,
          child: Center(
            widthFactor: 1,
            child: _text(message('{0}층', [CatTower.floor(_now) + 1])),
          ),
        ),
      ),
    ),
  );

  Widget _cheer() {
    final t = _joy.value;
    if (t <= 0 || t >= 1 || _now == 0) return const SizedBox.shrink();
    final prize = CatTower.prize(_now);
    return Opacity(
      opacity: t < .85 ? 1 : (1 - t) / .15,
      child: Center(
        child: KraftBox(
          tape: prize.big,
          ribs: false,
          lip: 3,
          padding: EdgeInsets.fromLTRB(16, prize.big ? 16 : 8, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (prize.big)
                _text(
                  message('{0}!', [tr(prize.title)]),
                  size: GameType.title,
                  color: Kraft.cheeseLip,
                ),
              _text(tr(prize.line)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel() {
    final top = _now >= CatTower.top;
    final n = _asked ?? math.min(_now + 1, CatTower.top);
    final prize = CatTower.prize(n), price = CatTower.price(_now + 1);
    return KraftBox(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                HangarPicture(TowerPlan.prize(n), cells: const Size(24, 17)),
                const SizedBox(width: 4),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _text(
                      top && _asked == null ? tr('꼭대기다냥!') : tr(prize.line),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _text(message('{0}칸', [n]), color: Kraft.cheeseLip),
                const SizedBox(width: 6),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 58,
            width: double.infinity,
            child: CheeseButton(
              key: const Key('tower-climb'),
              label: top ? '꼭대기' : '오르기',
              price: top
                  ? const []
                  : [(CurrencyArt.churu, '츄르', price, p.credits >= price)],
              onPressed: top ? null : _climb,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAll() => showDialog<void>(
    context: context,
    builder: (_) => KraftSheet(
      title: '모은 것',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final prize in TowerPrize.values)
            Opacity(
              opacity: CatTower.count(_now, prize) == 0 ? .45 : 1,
              child: Row(
                children: [
                  HangarPicture(
                    'prize-${prize.name}',
                    cells: const Size(24, 17),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _text(switch (prize) {
                        TowerPrize.attack => message('공격력 {0}', [
                          '+${(CatTower.attack(_now) * 100).toStringAsFixed(1)}%',
                        ]),
                        TowerPrize.hull => message('하트 튼튼 {0}', [
                          '+${(CatTower.hull(_now) * 100).round()}%',
                        ]),
                        _ => tr(prize.line),
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 40,
                    child: _text(
                      '×${CatTower.count(_now, prize)}',
                      color: Kraft.cheeseLip,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

/// What part of the tower is on the screen.
class _TowerView {
  _TowerView({
    required this.rows,
    required this.panel,
    required this.climbed,
    required this.hop,
    required this.look,
  });
  final double rows, panel, hop, look;
  final int climbed;

  /// 0..1 of the way through the air.
  double get air => ((hop - .22) / .78).clamp(0.0, 1.0);

  /// Row on the screen of the foot of the tower. The cat stays a little
  /// below the middle; at the foot the floor stays above the panel.
  double get foot {
    final at = climbed + Curves.easeInOut.transform(air) + look;
    final open = rows - panel;
    return math
        .max(open - 24, open * .72 + at * TowerPlan.step)
        .roundToDouble();
  }
}

class _TowerPainter extends CustomPainter {
  _TowerPainter({
    required this.state,
    required this.view,
    required this.night,
    required this.hull,
    required this.asked,
  }) : super(
         repaint: Listenable.merge([
           state._hop,
           state._joy,
           state._look,
           state._beat,
           TownArt.revision,
         ]),
       );
  final _CatTowerScreenState state;
  final _TowerView Function() view;
  final bool night;
  final int hull;
  final int? asked;

  static final _sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  static final _white = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false
    ..colorFilter = const ColorFilter.mode(Kraft.white, BlendMode.srcATop);

  @override
  void paint(Canvas c, Size size) {
    final v = view(), foot = v.foot, climbed = v.climbed;
    final beat = state._beat.value, joy = state._joy.value;
    c.save();
    c.clipRect(Offset.zero & size);
    c.scale(Dots.cell);
    final tag = night ? 'night' : 'day';
    final ground = foot - TowerPlan.ground;
    final room = TownArt.picture('${HangarArt.root}room_$tag');
    if (room != null) {
      for (var y = ground - TowerPlan.floor; y > -TowerPlan.floor * 2;) {
        if (y < v.rows && y > -TowerPlan.floor) {
          c.drawImage(room, Offset(0, y), _sharp);
        }
        y -= TowerPlan.floor;
      }
    }
    final floor = TownArt.picture('${HangarArt.root}floor_$tag');
    if (floor != null && ground < v.rows) {
      c.drawImage(floor, Offset(0, ground), _sharp);
      if (ground + 40 < v.rows) {
        c.drawImage(floor, Offset(0, ground + 40), _sharp);
      }
    }
    void prop(String name, double x, double y, [Paint? paint]) {
      final of = HangarArt.size(name);
      if (of == null || y > v.rows + 60 || y < -60) return;
      HangarArt.prop(
        c,
        name,
        (x - of.width / 2).roundToDouble(),
        y.roundToDouble(),
        paint: paint,
      );
    }

    final roof = foot + TowerPlan.at(CatTower.top).dy;
    for (var y = foot; y > roof - 34; y -= 10) {
      prop('tower-post', 67, y - 4);
    }
    prop('tower-base', 67, foot - 6);
    for (var n = CatTower.top; n > 0; n--) {
      final at = TowerPlan.at(n), y = foot + at.dy;
      if (y > v.rows + 30 || y < -40) continue;
      final big = CatTower.prize(n).big;
      final cloth = (n - 1) ~/ CatTower.perFloor % 4;
      // the step gives way under the landing
      final dip = n == climbed && joy > 0 && joy < .16 ? 2.0 : 0.0;
      prop(
        '${big ? 'tower-big' : 'tower-shelf'}-$cloth',
        at.dx,
        y - (big ? 6 : 2) + dip,
      );
      if (n <= climbed) continue;
      if (n == climbed + 1 && v.air > .9) continue;
      // the next one, or the one asked about, hops up and down
      final wink = n == (asked ?? climbed + 1) && beat % 6 < 3 ? 2 : 0;
      prop(TowerPlan.prize(n), at.dx, y - 22 - (big ? 4 : 0) - wink);
    }
    if (climbed >= CatTower.top - 6) prop('tower-house', 67, roof - 80);

    // the cat, in a curve over to the next step
    final from = TowerPlan.at(climbed);
    final to = TowerPlan.at(math.min(climbed + 1, CatTower.top));
    final t = v.air;
    final at = Offset.lerp(from, to, Curves.easeInOut.transform(t))!;
    final high = math.sin(t * math.pi) * 20;
    final crouch = v.hop > 0 && v.hop <= .22;
    final landed = joy > 0 && joy < .1;
    final prize = climbed > 0 ? CatTower.prize(climbed) : null;
    final glad = t > 0 || (joy > 0 && joy < .8);
    final feet = Offset(at.dx, foot + at.dy - high);
    if (joy > 0 && prize != null && prize.big) {
      PartPictures.rays(
        c,
        feet - const Offset(0, 22),
        Kraft.cheeseLit,
        (joy * 14).floor(),
        joy < .8 ? 54 : 0,
      );
    }
    final low = crouch || landed ? 2.0 : (beat % 14 < 6 && t == 0 ? 1.0 : 0.0);
    prop('cat-${glad ? 'up' : 'sit'}-$hull', at.dx - 2, feet.dy - 45 + low);
    if (joy > 0 && prize != null) {
      // what lay there jumps up over the cat's head
      final rise = Curves.easeOutBack.transform((joy / .25).clamp(0.0, 1.0));
      if (joy < .8) {
        prop(
          'prize-${prize.name}',
          at.dx,
          feet.dy - 40 - 24 * rise,
          joy < .08 ? _white : null,
        );
      }
      PartPictures.strokes(c, feet, joy / (prize.big ? .25 : .45));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_TowerPainter old) => true;
}
