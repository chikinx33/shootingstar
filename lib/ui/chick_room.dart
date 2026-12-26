import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/alley_art.dart';
import '../art/dot_screen.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/chick_jobs.dart';
import '../data/chick_nest.dart';
import '../data/content_catalog.dart';
import '../data/houses.dart';
import '../data/profile.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'audio_feedback.dart';
import 'game_theme.dart';
import 'kraft.dart';
import 'snack_truck.dart' show SceneSheet;

/// The chicks' attic (docs/UI_DESIGN_SYSTEM.md, '병아리 둥지'). Everybody who
/// was rescued is somewhere in the room; the two that fly along sit on the
/// cushions, and the one spoken to comes forward.
class ChickRoom extends StatefulWidget {
  const ChickRoom({super.key, required this.profile, this.onFly});
  final Profile profile;

  /// Off to where missing chicks are found.
  final VoidCallback? onFly;

  static const sheet = 204.0;

  @override
  State<ChickRoom> createState() => _ChickRoomState();
}

class _ChickRoomState extends State<ChickRoom>
    with SingleTickerProviderStateMixin {
  Profile get p => widget.profile;
  late int _pick = p.deployedChicks.isNotEmpty
      ? p.deployedChicks.first
      : math.max(0, p.nest.rescued.indexWhere((n) => n > 0));

  /// The note about those still missing is being read.
  bool _note = false;
  final _beat = ValueNotifier(0);
  Timer? _clock;
  bool _live = false;

  /// A hop from where everybody was to where they are now.
  late final _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  Map<int, ChickSpot> _was = const {};
  Size _scene = Size.zero;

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
    unawaited(AlleyArt.load());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _hop.dispose();
    _beat.dispose();
    super.dispose();
  }

  Map<int, ChickSpot> _spots() => ChickSpot.of(
    _scene,
    home: [for (var i = 0; i < ChickNest.kinds; i++) p.nest.home(i)],
    aboard: p.deployedChicks,
    front: _note ? null : _pick,
  );

  void _move(VoidCallback change) {
    _was = _spots();
    setState(change);
    if (_live) {
      _hop.forward(from: 0);
    } else {
      _hop.value = 1;
    }
  }

  void _call(int kind) {
    if (kind == _pick && !_note) {
      // it jumps for joy
      if (_live) _hop.forward(from: 0);
      return;
    }
    _move(() {
      _pick = kind;
      _note = false;
    });
  }

  void _seat() {
    _move(() => p.toggleDeployChick(_pick));
    HapticFeedback.lightImpact();
    AudioDirector.current?.play('equip');
  }

  /// The farthest house open to the player whose thieves catch [kind].
  int? _houseOf(int kind) {
    for (var s = 99; s >= 0; s--) {
      if (s % ChickNest.kinds == kind &&
          (s == 0 || p.clearedStages.contains(s - 1))) {
        return s;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          _scene = Size(box.maxWidth, box.maxHeight - ChickRoom.sheet);
          final spots = _spots(), missing = p.nest.missing != null;
          final h = (_scene.height / Dots.cell).floorToDouble();
          final left = ((_scene.width / Dots.cell - 135) / 2).roundToDouble();
          Rect at(double x, double y, double w, double h) => Rect.fromLTWH(
            x * Dots.cell,
            y * Dots.cell,
            w * Dots.cell,
            h * Dots.cell,
          );
          return Stack(
            key: const Key('chick-room'),
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: 0,
                top: 0,
                width: _scene.width,
                height: _scene.height + 4 * Dots.cell,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _RoomPainter(
                      beat: _beat,
                      hop: _hop,
                      h: h,
                      left: left,
                      night: p.nightSortie,
                      spots: spots,
                      was: _was,
                      front: _note ? null : _pick,
                      poster: missing,
                      noted: _note,
                    ),
                  ),
                ),
              ),
              if (missing)
                Positioned.fromRect(
                  rect: at(left + 98, h - 114, 32, 30),
                  child: _touch(
                    const Key('chick-poster'),
                    '찾습니다',
                    _note,
                    () => _move(() => _note = true),
                  ),
                ),
              // the big ones lie over the small ones
              for (final big in const [false, true])
                for (final e in spots.entries)
                  if (e.value.big == big)
                    Positioned.fromRect(
                      rect: big
                          ? at(e.value.x - 20, e.value.foot - 34, 40, 38)
                          : at(e.value.x - 10, e.value.foot - 17, 20, 19),
                      child: _touch(
                        ValueKey('chick-${e.key}'),
                        petNames[e.key],
                        !_note && e.key == _pick,
                        () => _call(e.key),
                      ),
                    ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: ChickRoom.sheet,
                child: SceneSheet(child: _note ? _missing() : _chick()),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _touch(Key key, String name, bool picked, VoidCallback onTap) =>
      Semantics(
        button: true,
        selected: picked,
        label: tr(name),
        excludeSemantics: true,
        onTap: audible(onTap),
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: audible(onTap, cue: 'select'),
        ),
      );

  Widget _missing() => Column(
    children: [
      _word(tr('찾습니다')),
      Expanded(
        child: Center(
          child: Text(
            message('병아리 {0}마리가 아직 없다냥.\n집을 지키면 구해 온다냥!', [
              p.nest.rescued.where((n) => n == 0).length,
            ]),
            maxLines: 3,
            textAlign: TextAlign.center,
            style: GameType.style(GameType.body, color: Kraft.soft),
          ),
        ),
      ),
      SizedBox(
        height: 62,
        child: CheeseButton(
          key: const Key('chick-fly'),
          label: '구하러 가기',
          onPressed: audible(widget.onFly),
        ),
      ),
    ],
  );

  Widget _chick() {
    final job = ChickJob.of(_pick), nest = p.nest;
    final aboard = p.deployedChicks.contains(_pick);
    final feathers = nest.feathers(_pick), need = nest.need(_pick);
    final house = need == 0 || nest.missing != null ? null : _houseOf(_pick);
    Widget line(String when, String what) => Row(
      children: [
        SizedBox(width: 64, child: _word(tr(when), color: Kraft.lip)),
        Expanded(
          child: Text(
            tr(what),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GameType.style(GameType.body, color: Kraft.ink),
          ),
        ),
      ],
    );
    return Column(
      children: [
        Text(
          tr(petNames[_pick]),
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.center,
          style: GameType.style(GameType.body, color: Kraft.ink),
        ),
        const SizedBox(height: 4),
        line('늘', job.always),
        line('덮치면', job.onPounce),
        Expanded(
          child: Semantics(
            label: message('깃털 {0}개', [feathers]),
            child: Row(
              children: [
                for (var i = 0; i < ChickNest.top; i++)
                  AlleyPicture(
                    'feather-${i < feathers ? 1 : 0}',
                    cells: const Size(12, 12),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: need == 0
                      ? _word(tr('다 자랐다삐약!'), color: Kraft.soft)
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            KraftGauge(nest.rescued[_pick], need, height: 10),
                            _word('${nest.rescued[_pick]}/$need'),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        if (need > 0)
          _word(
            house == null
                ? tr('또 구하면 자란다냥!')
                : message('{0}에 또 잡혀 있다냥!', [tr(houseOf(house).place)]),
            color: Kraft.soft,
          ),
        const SizedBox(height: 4),
        SizedBox(
          height: 60,
          child: CheeseButton(
            key: const Key('pet-deploy'),
            label: aboard ? '쉬게 하기' : '데려가기',
            onPressed: audible(_seat),
          ),
        ),
      ],
    );
  }
}

Text _word(String text, {Color color = Kraft.ink}) => Text(
  text,
  maxLines: 1,
  softWrap: false,
  textAlign: TextAlign.center,
  style: GameType.style(GameType.body, color: color),
);

/// Where one chick stands, in picture dots: its middle and its feet.
class ChickSpot {
  const ChickSpot(this.x, this.foot, {this.big = false, this.seat = false});
  final double x, foot;

  /// Close to us, and on a cushion.
  final bool big, seat;

  static Map<int, ChickSpot> of(
    Size scene, {
    required List<bool> home,
    required List<int> aboard,
    int? front,
  }) {
    final h = (scene.height / Dots.cell).floorToDouble();
    final left = ((scene.width / Dots.cell - 135) / 2).roundToDouble();
    return {
      for (var k = 0; k < home.length; k++)
        if (home[k])
          k: aboard.contains(k)
              ? ChickSpot(
                  left + 24 + aboard.indexOf(k) * 87,
                  h - 8,
                  big: true,
                  seat: true,
                )
              : k == front
              ? ChickSpot(left + 67, h - 4, big: true)
              : k < 4
              ? ChickSpot(left + 57 + k * 20, h - 62)
              : ChickSpot(left + 12 + (k - 4) * 27, h - 40),
    };
  }
}

class _RoomPainter extends CustomPainter {
  _RoomPainter({
    required this.beat,
    required this.hop,
    required this.h,
    required this.left,
    required this.night,
    required this.spots,
    required this.was,
    required this.front,
    required this.poster,
    required this.noted,
  }) : super(repaint: Listenable.merge([beat, hop, TownArt.revision]));
  final ValueNotifier<int> beat;
  final Animation<double> hop;
  final double h, left;
  final bool night, poster, noted;
  final Map<int, ChickSpot> spots, was;
  final int? front;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(Dots.cell);
    AlleyArt.back(c, AlleyArt.attic(night), size.width / Dots.cell, h + 4);
    if (poster) {
      // the note swings a little while it is being read
      AlleyArt.prop(
        c,
        'poster',
        left + 102 + (noted && beat.value % 8 < 4 ? 1 : 0),
        h - 112,
      );
    }
    AlleyArt.prop(c, 'straw-back', left + 42, h - 82);
    void all(bool Function(int kind, ChickSpot spot) which) {
      for (final e in spots.entries) {
        if (which(e.key, e.value)) _chick(c, e.key, e.value);
      }
    }

    bool inNest(int k, ChickSpot s) => !s.big && k < 4;
    // whoever comes out of the nest is over its rim at once
    all(inNest);
    AlleyArt.prop(c, 'straw-front', left + 42, h - 76);
    all((k, s) => !s.big && k >= 4);
    for (final i in const [0, 1]) {
      AlleyArt.prop(c, 'cushion-$i', left + 4 + i * 87, h - 13);
    }
    all((k, s) => s.seat);
    all((k, s) => s.big && !s.seat);
    c.restore();
  }

  void _chick(Canvas c, int k, ChickSpot to) {
    final t = beat.value, on = hop.value;
    final from = was[k] ?? to;
    var x = to.x, foot = to.foot;
    final moved = from.x != to.x || from.foot != to.foot;
    if (on < 1 && (moved || k == front)) {
      x = from.x + (to.x - from.x) * on;
      foot =
          from.foot +
          (to.foot - from.foot) * on -
          math.sin(on * math.pi) * (moved ? 22 : 9);
    }
    final big = moved && on < .5 ? from.big : to.big;
    if (big) {
      final step = on < 1 || (k == front && t % 16 < 4) ? 1 + t % 2 : 0;
      AlleyArt.stand(c, 'big-$k-$step', (x - 15).roundToDouble(), foot);
      return;
    }
    // everybody has a tempo of their own; the sleepy one mostly sleeps
    final own = (t + k * 37) % 96;
    var pose = 0;
    if (on == 1) {
      if (k == 4 ? own < 80 : own < 14) {
        pose = 3;
      } else if (k >= 4 && own > 40 && own < 72) {
        // four steps there and four back
        final s = (own - 40) ~/ 2;
        pose = 1 + own % 2;
        x += (s < 8 ? s : 16 - s) * (k.isEven ? 1 : -1) * .75;
      }
    }
    AlleyArt.stand(c, 'chick-$k-$pose', (x - 7).roundToDouble(), foot);
  }

  @override
  bool shouldRepaint(_RoomPainter old) => true;
}
