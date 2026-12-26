import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../art/raster_assets.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/content.dart';
import '../data/profile.dart';
import '../services/audio_director.dart';
import 'dot_hud.dart';
import 'game_theme.dart';
import 'game_ui.dart';
import 'kraft.dart';
import 'reward_popup.dart';
import 'supporter_cosmetic.dart';
import 'town_scene.dart';

/// The lobby is a place, not a menu (docs/UI_DESIGN_SYSTEM.md '동네 로비'):
/// the house to guard in the middle of a street that slides sideways, the cat
/// and its craft on the roof, and the lobby's functions as things in the yard.
class FixedLobby extends StatefulWidget {
  const FixedLobby({
    super.key,
    required this.profile,
    required this.top,
    required this.onLaunch,
    required this.onMap,
    required this.onBoard,
    required this.onMail,
    required this.onCat,
    required this.onHangar,
    required this.onNest,
    this.onHours,
    this.onGiant,
  });
  final Profile profile;

  /// Height of the counters lying over the sky.
  final double top;
  final VoidCallback onLaunch, onMap, onCat, onHangar, onNest;

  /// 오늘의 부탁 and the letters.
  final VoidCallback onBoard, onMail;

  /// The clock in the yard, once it is there: 새벽 세 시.
  final VoidCallback? onHours;

  /// The wanted poster, up on weekends: 거대 보스 소동.
  final VoidCallback? onGiant;

  @override
  State<FixedLobby> createState() => _FixedLobbyState();
}

class _FixedLobbyState extends State<FixedLobby> with TickerProviderStateMixin {
  Profile get p => widget.profile;

  /// The house the lobby stands at (or is on its way to).
  late int _at = p.selectedStage;
  late final _slide = AnimationController.unbounded(
    vsync: this,
    value: _at.toDouble(),
  );
  late final _dusk = AnimationController(
    vsync: this,
    value: p.nightSortie ? 1 : 0,
    duration: const Duration(milliseconds: 420),
  );
  final _beat = ValueNotifier(0), _landed = ValueNotifier(-9);
  late final _town = TownState(
    slide: _slide,
    dusk: _dusk,
    beat: _beat,
    landed: _landed,
  );
  Timer? _clock, _hush;
  String? _speech;
  bool _live = false, _moving = false;
  late bool _dark = p.nightSortie;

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
  }

  @override
  void didUpdateWidget(FixedLobby old) {
    super.didUpdateWidget(old);
    // the map (or a cleared house) chose another one
    if (!_moving && p.selectedStage != _at) {
      _at = p.selectedStage;
      _slide.value = _at.toDouble();
    }
    if (!_moving) _fall(p.nightSortie);
  }

  @override
  void dispose() {
    _clock?.cancel();
    _hush?.cancel();
    _slide.dispose();
    _dusk.dispose();
    _beat.dispose();
    _landed.dispose();
    super.dispose();
  }

  void _fall(bool night) {
    if (night == _dark) return;
    _dark = night;
    final to = night ? 1.0 : 0.0;
    if (_live) {
      _dusk.animateTo(to);
    } else {
      _dusk.value = to;
    }
  }

  final _courier = GlobalKey();
  bool _byCourier = false;

  /// The messenger chick hands over what the guarded houses earned.
  void _collect() {
    final now = DateTime.now(), before = RewardSnapshot(p);
    if (!p.claimPatrol(now)) {
      _say('아직 모으는 중이다삐약!', courier: true);
      return;
    }
    AudioDirector.current?.play('reward');
    final box = _courier.currentContext?.findRenderObject();
    RewardFlights.show(
      context,
      before.earned(p),
      from: box is RenderBox && box.hasSize
          ? box.localToGlobal(box.size.center(Offset.zero))
          : null,
    );
    _say('내 영역에서 모아 왔다삐약!', courier: true);
  }

  void _say(String line, {bool courier = false}) {
    _hush?.cancel();
    setState(() {
      _speech = line;
      _byCourier = courier;
    });
    _hush = Timer(const Duration(milliseconds: 1900), () {
      if (mounted) setState(() => _speech = null);
    });
  }

  /// Slides to house [to]; a house whose neighbour still needs help stays
  /// dark and the street springs back.
  Future<void> _go(int to) async {
    final open = to == _at || p.canStage(to);
    if (!open && to >= 0 && to < stages.length) {
      _say('여기부터 지키고 가자냥!');
    }
    final night = p.nightSortie, goal = open ? to : _at;
    _at = goal;
    _moving = true;
    if (_live) {
      final far = (_slide.value - goal).abs();
      await _slide
          .animateTo(
            goal.toDouble(),
            duration: Duration(milliseconds: 180 + (far * 260).round()),
            curve: Curves.easeInOut,
          )
          .orCancel
          .catchError((_) {});
    } else {
      _slide.value = goal.toDouble();
    }
    // a newer drag or tap took over
    if (!mounted || _at != goal || _slide.value != goal) return;
    _moving = false;
    // also when a drag caught the street on its way to this house
    if (p.selectedStage != goal) {
      if (_live) _landed.value = _beat.value;
      AudioDirector.current?.play('select');
      p.selectStage(goal, night: night);
      _fall(p.nightSortie);
    }
  }

  void _drag(DragUpdateDetails d) {
    _moving = true;
    final next = _slide.value - d.delta.dx / 360;
    final to = next > _at ? _at + 1 : _at - 1;
    // a closed house gives way only a little
    final reach = p.canStage(to) ? 1.0 : .22;
    _slide.value = next.clamp(_at - reach, _at + reach);
  }

  void _drop(DragEndDetails d) {
    final pull = _slide.value - _at, speed = -(d.primaryVelocity ?? 0);
    final go = pull.abs() > .2 || (speed.abs() > 260 && speed * pull > 0);
    _go(go ? _at + pull.sign.toInt() : _at);
  }

  void _night(bool night) {
    if (night && !p.nightOpen(_at)) {
      _say('낮부터 지켜 내자냥!');
      return;
    }
    p.selectStage(_at, night: night);
    _fall(p.nightSortie);
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final now = DateTime.now(), board = p.favorsOpen;
    final quests = board ? p.favors.waiting : 0, mails = p.letters.length;
    final earned = (
      ready: p.patrolMinutes(now) >= 120,
      churu: p.patrolYield(now).credits,
    );
    return LayoutBuilder(
      key: const Key('fixed-lobby'),
      builder: (context, box) {
        final at = TownLayout(box.biggest);
        const controls = 148.0;
        final floor = box.maxHeight - controls;
        // a tap area never lies under the counters or the controls
        Widget thing(Rect r, String label, VoidCallback onTap, {Key? key}) {
          final top = r.top < widget.top ? widget.top : r.top;
          final bottom = r.bottom > floor ? floor : r.bottom;
          return Positioned(
            left: r.left,
            top: top,
            width: r.width,
            height: bottom - top,
            child: Semantics(
              button: true,
              label: tr(label),
              excludeSemantics: true,
              onTap: audible(onTap),
              child: GestureDetector(
                key: key,
                behavior: HitTestBehavior.opaque,
                onTap: audible(onTap),
                child: const SizedBox.expand(),
              ),
            ),
          );
        }

        final cat = at.box(13, 113, 44, 41, far: true);
        final top = cat.top < widget.top ? widget.top : cat.top;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onHorizontalDragUpdate: _drag,
                onHorizontalDragEnd: _drop,
                onHorizontalDragCancel: () {
                  if (_slide.value != _at && !_slide.isAnimating) _go(_at);
                },
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: const Key('town-street'),
                    painter: TownPainter(
                      state: _town,
                      hull: p.selectedShip.clamp(0, 2),
                      open: p.canStage,
                      board: board,
                      quests: quests > 0,
                      mails: mails > 0,
                      income: earned.ready,
                      clock: widget.onHours != null,
                      wanted: widget.onGiant != null,
                      print: p.memories.ready(p.selectedShip),
                      kept: (stage, night) => p.stars.mask(stage, night: night),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: widget.top,
              bottom: controls,
              child: const IgnorePointer(
                child: SizedBox.expand(key: Key('fixed-lobby-field')),
              ),
            ),
            if (p.commerce?.cosmeticActive == true)
              Positioned.fromRect(
                rect: Rect.fromLTRB(cat.left, top, cat.right, cat.bottom),
                child: const IgnorePointer(
                  child: SupporterCosmetic(child: SizedBox.expand()),
                ),
              ),
            thing(
              cat,
              p.memories.ready(p.selectedShip) ? '수호묘 선택 · 발도장 찍기' : '수호묘 선택',
              widget.onCat,
              key: const Key('lobby-ship-select'),
            ),
            thing(at.box(58, 106, 48, 48, far: true), '내 기체', widget.onHangar),
            thing(
              at.box(106, 100, 29, 34, far: true),
              '다음 집',
              () => _go(_at + 1),
            ),
            if (widget.onHours case final onHours?)
              thing(
                at.box(0, 169, 25, 34),
                '새벽 세 시',
                onHours,
                key: const Key('lobby-hours'),
              ),
            if (widget.onGiant case final onGiant?)
              thing(
                at.box(111, 171, 24, 34),
                '거대 보스 소동',
                onGiant,
                key: const Key('lobby-giant'),
              ),
            thing(at.box(0, 203, 22, 22), '병아리', widget.onNest),
            thing(
              at.box(12, 226, 28, 21),
              message('내 영역 · 츄르 {0}', [earned.churu]),
              _collect,
              key: _courier,
            ),
            thing(
              at.box(79, 209, 21, 38),
              mails > 0 ? message('우편 · {0}통', [mails]) : '우편',
              widget.onMail,
            ),
            if (board)
              thing(
                at.box(101, 205, 34, 42),
                quests > 0 ? message('오늘의 부탁 · 보상 {0}개', [quests]) : '오늘의 부탁',
                widget.onBoard,
              ),
            if (_speech != null)
              Positioned(
                left: 16,
                top: _byCourier ? null : cat.bottom + 14,
                bottom: _byCourier
                    ? box.maxHeight - at.box(0, 214, 1, 1).top
                    : null,
                child: IgnorePointer(
                  child: _Speech(_speech!, below: _byCourier),
                ),
              ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(child: _nameTag()),
                      const SizedBox(width: 8),
                      _sunAndMoon(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _launchButton(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The cardboard sign with the house's name; its ends lead to the
  /// neighbours, the middle opens the map of the town.
  Widget _nameTag() {
    Widget end(IconData icon, String label, int to) {
      final open = p.canStage(to);
      return Semantics(
        button: true,
        label: tr(label),
        excludeSemantics: true,
        onTap: audible(() => _go(to)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: audible(() => _go(to)),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: RasterIcon(
                icon,
                size: 26,
                color: open ? Kraft.ink : Kraft.rib,
              ),
            ),
          ),
        ),
      );
    }

    final tag = KraftBox(
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            end(Icons.chevron_left, '이전 집', _at - 1),
            Expanded(
              child: Semantics(
                button: true,
                label: tr('동네 지도'),
                excludeSemantics: true,
                onTap: audible(widget.onMap),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: audible(widget.onMap),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Center(
                      child: Text(
                        tr(stages[_at].name),
                        key: const Key('lobby-house-name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GameType.style(GameType.body, color: Kraft.ink),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            end(Icons.chevron_right, '다음 집으로', _at + 1),
          ],
        ),
      ),
    );
    final stars = p.stars.of(_at, night: p.nightSortie);
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        tag,
        // the things that stayed, the best flight's
        Positioned(
          top: -20,
          child: Semantics(
            key: const Key('lobby-stars'),
            label: message('별 {0}개', [stars]),
            child: IgnorePointer(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    TownPicture(
                      i < stars ? 'star-1' : 'star-0',
                      cells: const Size(13, 13),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// One switch for the whole street: day is normal, night is hard.
  Widget _sunAndMoon() {
    final night = p.nightSortie, open = p.nightOpen(_at);
    Widget half(String icon, bool on, bool lit) => SizedBox(
      width: 45,
      height: 48,
      child: on
          ? KraftBox(
              face: night ? GameColors.steel : Kraft.tape,
              shade: night ? GameColors.ink : Kraft.face,
              lip: 2,
              ribs: false,
              child: Center(child: DotIcon(icon, dot: 8 / 3)),
            )
          : Center(
              child: Opacity(
                opacity: lit ? .8 : .35,
                child: DotIcon(icon, dot: 8 / 3),
              ),
            ),
    );
    return Semantics(
      button: true,
      toggled: night,
      label: tr('밤에 지키기'),
      excludeSemantics: true,
      onTap: audible(() => _night(!night)),
      child: GestureDetector(
        key: const Key('lobby-night'),
        behavior: HitTestBehavior.opaque,
        onTap: audible(() => _night(!night)),
        child: KraftBox(
          face: Kraft.rib,
          shade: Kraft.rib,
          ribs: false,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              half('icon-sun', !night, true),
              half('icon-moon', night, open),
            ],
          ),
        ),
      ),
    );
  }

  /// The lobby's one big action, cut from cheese.
  Widget _launchButton() => GameActionButton(
    key: const Key('launch'),
    displayLabel: '지키러 가기',
    primary: true,
    cheese: true,
    onPressed: audible(widget.onLaunch),
    label: message('{0} · 지키러 가기', [tr(stages[_at].name)]),
  );
}

/// A line of the guardian cat's on a scrap of tape, its tail to the roof.
class _Speech extends StatelessWidget {
  const _Speech(this.line, {this.below = false});
  final String line;

  /// Its owner stands below the scrap, not above.
  final bool below;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        KraftBox(
          face: Kraft.tape,
          shade: Kraft.face,
          ribs: false,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            tr(line),
            textAlign: TextAlign.center,
            style: GameType.style(GameType.body, color: Kraft.ink),
          ),
        ),
        Positioned(
          left: 32,
          top: below ? null : -8,
          bottom: below ? -8 : null,
          child: Transform.flip(
            flipY: below,
            child: const SizedBox(
              width: 16,
              height: 8 + 8 / 3,
              child: CustomPaint(painter: _TailPainter()),
            ),
          ),
        ),
      ],
    ),
  );
}

class _TailPainter extends CustomPainter {
  const _TailPainter();
  @override
  void paint(Canvas canvas, Size size) {
    const d = 8 / 3;
    void cell(double x, double y, double w, Color color) => canvas.drawRect(
      Rect.fromLTWH(x * d, y * d, w * d, d),
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );
    for (var j = 0; j < 4; j++) {
      cell(0, j * 1.0, j + 2.0, Kraft.dark);
      if (j > 0) cell(1, j * 1.0, j * 1.0, Kraft.tape);
    }
  }

  @override
  bool shouldRepaint(_TailPainter old) => false;
}
