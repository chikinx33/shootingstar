import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/dot_screen.dart';
import '../art/game_icons.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../data/cat_tower.dart';
import '../data/content.dart';
import '../data/part_kit.dart';
import '../data/profile.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'arcade_home_widgets.dart' show CurrencyArt;
import 'audio_feedback.dart';
import 'game_decor.dart' show GameAppBar;
import 'game_theme.dart';
import 'hangar_scene.dart';
import 'item_info_card.dart' show StatIcons;
import 'kraft.dart';
import 'merge_show.dart';
import 'part_tile.dart';
import 'ship_hangar.dart';

/// 격납고: the craft on the roof, its eight places beside it and the box of
/// spare parts below. One thing is picked at a time (the craft, a place or a
/// spare part) and the big button does what that thing needs; with nothing
/// picked it merges everything that can be merged.
class HangarScreen extends StatefulWidget {
  const HangarScreen({
    super.key,
    required this.profile,
    this.top = 0,
    this.onShop,
  });
  final Profile profile;

  /// Height of what lies over the sky at the top.
  final double top;
  final VoidCallback? onShop;

  @override
  State<HangarScreen> createState() => _HangarScreenState();
}

/// The hangar opened from elsewhere (the flight log), with a way back.
class HangarPage extends StatelessWidget {
  const HangarPage({super.key, required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GameAppBar(title: Text(tr('격납고'), textAlign: TextAlign.center)),
    body: SafeArea(top: false, child: HangarScreen(profile: profile)),
  );
}

class _HangarScreenState extends State<HangarScreen>
    with TickerProviderStateMixin {
  Profile get p => widget.profile;

  /// The picked place (null: the craft), which also sorts the box, and the
  /// picked spare part.
  KitPlace? _slot;
  KitPiece? _spare;
  int _page = 0;
  late int _hull = p.selectedShip;

  late final _move = AnimationController(vsync: this);
  late final _home = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..addListener(_springBack);
  final _beat = ValueNotifier(0);
  final _push = ValueNotifier(Offset.zero);
  Offset _pushed = Offset.zero, _raw = Offset.zero;
  late final _state = HangarState(move: _move, beat: _beat, push: _push);
  final _pages = PageController();

  /// Merging: three parts gather, slam together and what they made shows.
  late final _gather = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && _scene != null) _slam();
    });
  late final _made = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && _scene != null) _after();
    });
  late HangarLayout _at;
  MergeScene? _scene;

  /// Whether everything is being merged, and how often it has slammed.
  bool _all = false;
  int _slams = 0;
  Timer? _clock;
  bool _live = false;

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
    _move.dispose();
    _home.dispose();
    _gather.dispose();
    _made.dispose();
    _beat.dispose();
    _push.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _play(CraftMove kind, [String slot = '']) {
    if (!_live) return;
    _state
      ..kind = kind
      ..slot = slot;
    _move.duration = Duration(
      milliseconds: switch (kind) {
        CraftMove.look => 240,
        CraftMove.land => 760,
        _ => 560,
      },
    );
    _move.forward(from: 0);
    if (kind != CraftMove.look) {
      // the knock comes when the part meets the craft
      Timer(_move.duration! * .55, HapticFeedback.mediumImpact);
    }
  }

  // ------------------------------------------------------------ what is where
  PartKit get _kit => p.kit;
  KitPiece _on(KitPlace place) => _kit.fitted[place]!;

  /// The box, sorted by the picked place.
  List<(KitPiece, int)> _spares() => _kit.pieces(_slot);

  Offset _middleOf(HangarLayout at, KitPiece piece, {required bool fitted}) {
    if (fitted) {
      final i = piece.place.index;
      return Offset(
        (i < 4 ? 3 : 135 - 3 - HangarLayout.slotWide) +
            HangarLayout.slotWide / 2,
        at.slots + (i % 4) * (HangarLayout.slot + at.slotGap) + 7,
      );
    }
    final i = _spares().indexWhere((s) => s.$1 == piece);
    // on another page, or not in the box yet: out of its middle
    if (i < 0 || i ~/ 8 != _page) {
      return Offset(67, at.shelf + HangarLayout.lid + at.cell);
    }
    return Offset(
      5 + (i % 4) * 31.25 + 15.5,
      at.shelf + HangarLayout.lid + (i % 8 ~/ 4 + .5) * at.cell,
    );
  }

  // ---------------------------------------------------------------- actions
  void _pick(KitPlace? slot, {KitPiece? spare}) => setState(() {
    if (slot != _slot) _turnTo(0);
    _slot = slot;
    _spare = spare;
  });

  void _turnTo(int page) {
    _page = page;
    if (_pages.hasClients) _pages.jumpToPage(page);
  }

  void _attach(KitPiece piece) {
    if (!p.fitPart(piece)) {
      AudioDirector.current?.play('error');
      return;
    }
    _pick(piece.place);
    _play(CraftMove.attach, piece.place.id);
  }

  void _raise(KitPlace place) {
    if (!p.raisePlace(place)) {
      AudioDirector.current?.play('error');
      return;
    }
    _play(CraftMove.grow, place.id);
  }

  // ---------------------------------------------------------------- merging
  /// Merges [piece], or everything there is.
  void _merge(HangarLayout at, [KitPiece? piece]) {
    final what = piece ?? _kit.nextMerge;
    if (what == null || _scene != null) return;
    _all = piece == null;
    _slams = 0;
    if (!_live) {
      final done = _all ? p.mergeParts() : [?p.mergePart(what)];
      if (done.isNotEmpty) _settle(done.last);
      return;
    }
    if (_all && _slot != null) _pick(null);
    _start(at, what);
  }

  void _start(HangarLayout at, KitPiece piece) {
    final on = _on(piece.place) == piece;
    final box = _middleOf(at, piece, fitted: false);
    setState(
      () => _scene = MergeScene(
        piece: piece,
        from: [
          on ? _middleOf(at, piece, fitted: true) : box,
          box + const Offset(-4, 0),
          box + const Offset(4, 0),
        ],
        middle: Offset(67, at.shelf - 52),
        home: box,
        dark: _slams > 0,
      ),
    );
    AudioDirector.current?.play('pick');
    _made.value = 0;
    // the first one takes its time, a row of them goes faster and faster
    _gather
      ..duration = Duration(milliseconds: math.max(210, 620 - _slams * 130))
      ..forward(from: 0);
  }

  void _slam() {
    final scene = _scene!;
    // the sixth takes all the rest along
    final done = _all && _slams >= 5
        ? p.mergeParts()
        : [?p.mergePart(scene.piece)];
    if (done.isEmpty) return _endShow();
    _slams++;
    final best = done.reduce((a, b) => b.made.grade >= a.made.grade ? b : a);
    final last = !_all || _kit.nextMerge == null;
    if (last && !best.fitted) {
      final i = _spares().indexWhere((s) => s.$1 == best.made);
      if (i >= 0) _turnTo(i ~/ 8);
    }
    HapticFeedback.mediumImpact();
    setState(
      () => _scene = MergeScene(
        piece: best.from,
        from: scene.from,
        middle: scene.middle,
        home: _middleOf(_at, best.made, fitted: best.fitted),
        made: best,
        last: last,
      ),
    );
    _made
      ..duration = Duration(
        milliseconds: last ? (best.made.grade >= 2 ? 1900 : 1350) : 200,
      )
      ..forward(from: 0);
  }

  void _after() {
    final scene = _scene!, next = scene.last ? null : _kit.nextMerge;
    if (next == null) {
      _settle(scene.made!);
    } else {
      _start(_at, next);
    }
  }

  /// A touch: straight to what came out, or on with it.
  void _hurry() {
    final scene = _scene;
    if (scene == null) return;
    if (scene.made == null || !scene.last) {
      _slams = 5;
      if (scene.made == null) _gather.value = 1;
    } else if (_made.value > .25 && _made.value < .84) {
      _made.forward(from: .84);
    }
  }

  void _endShow() => setState(() => _scene = null);

  void _settle(KitMerge done) {
    _scene = null;
    if (done.fitted) {
      _pick(done.made.place);
      _play(CraftMove.attach, done.made.place.id);
    } else {
      _pick(_slot, spare: done.made);
    }
  }

  Future<void> _changeShip() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ShipHangar(profile: p)),
    );
    if (!mounted) return;
    if (_hull != p.selectedShip) {
      _hull = p.selectedShip;
      _pick(null);
      _play(CraftMove.land);
    }
  }

  // ------------------------------------------------------- pushing the craft
  void _shove(DragUpdateDetails d) {
    _home.stop();
    _raw += d.delta / Dots.cell;
    // it gives way less the farther it is pushed
    final far = _raw.distance;
    _push.value = far < .1 ? Offset.zero : _raw / far * (14 * far / (far + 14));
  }

  void _letGo() {
    _pushed = _push.value;
    _raw = Offset.zero;
    if (_live) {
      _home.forward(from: 0);
    } else {
      _push.value = Offset.zero;
    }
  }

  void _springBack() => _push.value = Offset.lerp(
    _pushed,
    Offset.zero,
    Curves.elasticOut.transform(_home.value),
  )!;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final at = _at = HangarLayout(box.biggest, widget.top);
          final spares = _spares();
          final spare = _spare != null && _kit.count(_spare!) > 0
              ? _spare
              : null;
          final on = _slot == null ? null : _on(_slot!);
          return Stack(
            key: const Key('hangar'),
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: HangarPainter(
                      state: _state,
                      layout: at,
                      profile: p,
                      night: p.nightSortie,
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: Rect.fromLTRB(
                  0,
                  widget.top,
                  box.maxWidth,
                  at.shelf * Dots.cell,
                ),
                child: _dock(at),
              ),
              for (final (i, slot) in KitPlace.values.indexed)
                Positioned.fromRect(
                  rect: at.box(
                    i < 4 ? 3 : 135 - 3 - HangarLayout.slotWide,
                    at.slots + (i % 4) * (HangarLayout.slot + at.slotGap),
                    HangarLayout.slotWide,
                    HangarLayout.slot,
                  ),
                  child: _slotTile(slot, spare?.place),
                ),
              Positioned.fromRect(
                rect: at.box(at.powerX, at.shelf - 18, 43, 18),
                child: _power(),
              ),
              Positioned.fromRect(
                rect: at.box(
                  3,
                  at.shelf,
                  129,
                  HangarLayout.lid + at.cell * 2 + 5,
                ),
                child: _box(at, spares, spare, on),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                height: HangarLayout.button * Dots.cell,
                child: _buttons(at, spare),
              ),
              if (_scene case final scene?)
                Positioned.fill(
                  child: MergeShow(
                    key: const Key('merge-show'),
                    scene: scene,
                    gather: _gather,
                    made: _made,
                    onTap: _hurry,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// The craft in its box: tap picks it, a finger shoves it about, and parts
  /// dropped anywhere round it are fitted.
  Widget _dock(HangarLayout at) => DragTarget<KitPiece>(
    onAcceptWithDetails: (d) => _attach(d.data),
    builder: (context, over, _) => Center(
      child: Semantics(
        button: true,
        label: tr(ships[p.selectedShip].name),
        excludeSemantics: true,
        onTap: audible(() => _pick(null)),
        child: GestureDetector(
          key: const Key('hangar-craft'),
          behavior: HitTestBehavior.opaque,
          onTap: audible(() {
            _pick(null);
            _play(CraftMove.look);
          }, cue: 'select'),
          onPanUpdate: _shove,
          onPanEnd: (_) => _letGo(),
          onPanCancel: _letGo,
          child: SizedBox(
            width: 84 * Dots.cell,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    ),
  );

  // ------------------------------------------------------------ the 8 places
  Widget _slotTile(KitPlace slot, KitPlace? goal) {
    final piece = _on(slot);
    final picked = _spare == null && _slot == slot;
    void tap() {
      // a second tap on the same place looks at the whole craft again
      if (picked) {
        _pick(null);
        return;
      }
      _pick(slot);
      _play(CraftMove.look, slot.id);
    }

    return Semantics(
      button: true,
      selected: picked,
      label: message('{0} {1} Lv.{2}', [
        tr(piece.gradeName),
        tr(piece.kind.name),
        _kit.level(slot),
      ]),
      excludeSemantics: true,
      onTap: audible(tap),
      child: GestureDetector(
        key: Key('hangar-slot-${slot.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: audible(tap, cue: 'select'),
        child: ValueListenableBuilder(
          valueListenable: _beat,
          builder: (context, beat, child) => CustomPaint(
            painter: PartTilePainter(
              face: Kraft.rarity[piece.grade],
              picked: picked,
              // where the picked spare part would go
              lit: goal == slot && beat % 6 < 3,
              strip: true,
            ),
            child: child,
          ),
          child: Column(
            children: [
              Expanded(child: HangarPicture(piece.kind.picture(small: true))),
              SizedBox(
                height: 7 * Dots.cell,
                child: OverflowBox(
                  maxHeight: 24,
                  child: Text(
                    'Lv.${_kit.level(slot)}',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: GameType.style(GameType.body, color: Kraft.ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fighting power, printed on the front of the box.
  Widget _power() => Semantics(
    button: true,
    label: message('전투력 {0}', [_kit.power]),
    excludeSemantics: true,
    onTap: audible(_showPower),
    child: GestureDetector(
      key: const Key('hangar-power'),
      behavior: HitTestBehavior.opaque,
      onTap: audible(_showPower),
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const GameIconImage(
              'assets/art/menu_v13/trophy_gear_upgrades.webp',
              size: 26,
            ),
            const SizedBox(width: 4),
            Text(
              '${_kit.power}',
              textAlign: TextAlign.center,
              style: GameType.style(GameType.body, color: Kraft.ink),
            ),
          ],
        ),
      ),
    ),
  );

  // -------------------------------------------------------------- the box
  Widget _box(
    HangarLayout at,
    List<(KitPiece, int)> spares,
    KitPiece? spare,
    KitPiece? on,
  ) {
    final pages = math.max(1, (spares.length / 8).ceil());
    final page = _page.clamp(0, pages - 1);
    return KraftBox(
      child: Column(
        children: [
          SizedBox(
            height: HangarLayout.lid * Dots.cell,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: _lid(spare, on),
            ),
          ),
          SizedBox(
            height: at.cell * 2 * Dots.cell,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2 * Dots.cell),
              child: Stack(
                children: [
                  PageView.builder(
                    key: const Key('hangar-shelf'),
                    controller: _pages,
                    itemCount: pages,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, page) => Column(
                      children: [
                        for (var row = 0; row < 2; row++)
                          Row(
                            children: [
                              for (var i = 0; i < 4; i++)
                                SizedBox(
                                  width: 31.25 * Dots.cell,
                                  height: at.cell * Dots.cell,
                                  child: _cell(
                                    at,
                                    spares
                                        .skip(page * 8 + row * 4 + i)
                                        .firstOrNull,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (spares.isEmpty)
                    Center(
                      child: KraftBox(
                        face: Kraft.tape,
                        shade: Kraft.face,
                        ribs: false,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Text(
                          tr('남는 게 없다냥!'),
                          textAlign: TextAlign.center,
                          style: GameType.style(
                            GameType.body,
                            color: Kraft.ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 5 * Dots.cell,
            child: pages < 2
                ? null
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < math.min(pages, 12); i++)
                        Container(
                          width: 2 * Dots.cell,
                          height: 2 * Dots.cell,
                          margin: const EdgeInsets.only(
                            left: Dots.cell,
                            right: Dots.cell,
                            bottom: Dots.cell * 2,
                          ),
                          color: i == math.min(page, 11)
                              ? Kraft.ink
                              : Kraft.rib,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _cell(HangarLayout at, (KitPiece, int)? stack) {
    if (stack == null) {
      return const CustomPaint(
        painter: PartTilePainter(hollow: true),
        child: SizedBox.expand(),
      );
    }
    final (piece, n) = stack;
    final picked = piece == _spare;
    // the plain questions while rummaging: is it better, can it be merged?
    final better = piece.grade > _on(piece.place).grade;
    final alike = n + (_on(piece.place) == piece ? 1 : 0);
    void tap() => picked ? _showPiece(piece) : _pick(_slot, spare: piece);
    return Semantics(
      button: true,
      selected: picked,
      label: message('{0} {1} ×{2}', [
        tr(piece.gradeName),
        tr(piece.kind.name),
        n,
      ]),
      excludeSemantics: true,
      onTap: audible(tap),
      child: Draggable<KitPiece>(
        data: piece,
        // sideways turns the page, up takes the part out of the box
        affinity: Axis.vertical,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () {
          AudioDirector.current?.play('pick');
          _pick(_slot, spare: piece);
        },
        feedback: Transform.translate(
          offset: const Offset(-14 * Dots.cell, -30 * Dots.cell),
          child: SizedBox(
            width: 28 * Dots.cell,
            height: 44 * Dots.cell,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  bottom: 0,
                  child: HangarPicture(
                    'paw-${p.selectedShip.clamp(0, 2)}',
                    cells: const Size(22, 26),
                  ),
                ),
                HangarPicture(piece.kind.picture(), cells: const Size(28, 21)),
              ],
            ),
          ),
        ),
        childWhenDragging: const CustomPaint(
          painter: PartTilePainter(hollow: true),
          child: SizedBox.expand(),
        ),
        child: GestureDetector(
          key: ValueKey('hangar-piece-${piece.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: audible(tap, cue: 'select'),
          child: ValueListenableBuilder(
            valueListenable: _beat,
            builder: (context, beat, child) => CustomPaint(
              painter: PartTilePainter(
                face: Kraft.rarity[piece.grade],
                picked: picked,
              ),
              foregroundPainter: _MarksPainter(
                better: better,
                alike: piece.grade == PartKit.top ? 0 : math.min(3, alike),
                wink: beat % 6 < 3,
              ),
              child: child,
            ),
            child: Stack(
              children: [
                Positioned.fill(child: HangarPicture(piece.kind.picture())),
                if (n > 1)
                  Positioned(
                    left: 6,
                    bottom: 2,
                    child: Text(
                      '×$n',
                      textAlign: TextAlign.center,
                      style: GameType.style(GameType.body, color: Kraft.white)
                          .copyWith(
                            shadows: GameType.rim(GameType.body, Kraft.dark),
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Written on the lid: what is picked, and what it does.
  Widget _lid(KitPiece? spare, KitPiece? on) {
    final piece = spare ?? on;
    final snap = p.moduleLoadout;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                tr(piece?.kind.name ?? ships[p.selectedShip].name),
                key: const Key('hangar-picked'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GameType.style(GameType.body, color: Kraft.ink),
              ),
            ),
            if (piece != null) ...[
              const SizedBox(width: 8),
              Text(
                tr(piece.gradeName),
                textAlign: TextAlign.center,
                style: GameType.style(GameType.body, color: Kraft.cheeseLip),
              ),
            ],
          ],
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (piece == null) ...[
                  _stat('메인건', tr(snap.signatureName)),
                  const SizedBox(width: 12),
                  _stat('궁극기', tr(snap.ultimateName)),
                ] else ...[
                  _stat(
                    PartKit.label(piece.place),
                    partValue(piece.place, _kit.value(piece)),
                    was: spare == null || spare.grade == _on(spare.place).grade
                        ? null
                        : spare.grade > _on(spare.place).grade,
                  ),
                  if (_gifts(piece) case final gifts?) ...[
                    const SizedBox(width: 12),
                    _word(gifts),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The best thing its grade gives a part, in a word or two.
  String? _gifts(KitPiece piece) {
    for (var g = piece.grade; g > 1; g--) {
      if (partGift(piece.kind, g) case final gift?) return gift;
    }
    return null;
  }

  Widget _word(String text, [Color color = Kraft.soft]) => Text(
    tr(text),
    maxLines: 1,
    softWrap: false,
    textAlign: TextAlign.center,
    style: GameType.style(GameType.body, color: color),
  );

  /// A stat as picture and value; [was]: better (true) or worse than now.
  Widget _stat(String label, String value, {bool? was}) => Semantics(
    label: '${tr(label)} $value',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GameIconImage(StatIcons.of(label), size: 24),
        const SizedBox(width: 4),
        _word(
          value,
          was == null
              ? Kraft.soft
              : was
              ? Kraft.good
              : Kraft.tomato,
        ),
      ],
    ),
  );

  // ------------------------------------------------------------ the buttons
  Widget _buttons(HangarLayout at, KitPiece? spare) {
    final merges = _kit.merges, place = _slot;
    final Widget main, side;
    KraftButton key(String label, VoidCallback onPressed) => KraftButton(
      key: const Key('hangar-side'),
      height: HangarLayout.button * Dots.cell,
      label: label,
      onPressed: audible(onPressed),
    );
    CheeseButton big(String label, VoidCallback? onPressed) => CheeseButton(
      key: const Key('hangar-main'),
      label: label,
      onPressed: onPressed,
    );
    if (spare != null) {
      final can = _kit.canMerge(spare);
      main = can
          ? big('합체', () => _merge(at, spare))
          : big('붙이기', spare == _on(spare.place) ? null : () => _attach(spare));
      side = can && spare != _on(spare.place)
          ? key('붙이기', () => _attach(spare))
          : key('자세히', () => _showPiece(spare));
    } else if (place != null) {
      final level = _kit.level(place), price = PartKit.price(level);
      final held = level >= p.placeCap;
      main = level >= PartKit.maxLevel
          ? big('최고 레벨', null)
          : held
          ? big('집을 더 지켜라냥!', null)
          : CheeseButton(
              key: const Key('hangar-main'),
              label: '강화',
              price: [(CurrencyArt.churu, '츄르', price, p.credits >= price)],
              onPressed: () => _raise(place),
            );
      side = key('자세히', () => _showPiece(_on(place), fitted: true));
    } else {
      main = merges > 0
          ? big(message('합체 {0}', [merges]), () => _merge(at))
          : big('부품 상자', audible(widget.onShop));
      side = key('기체 바꾸기', _changeShip);
    }
    return Row(
      children: [
        Expanded(child: main),
        const SizedBox(width: 8),
        SizedBox(width: 112, child: side),
      ],
    );
  }

  // ------------------------------------------------------------- the sheets
  Future<void> _showPiece(KitPiece piece, {bool fitted = false}) =>
      showDialog<void>(
        context: context,
        builder: (_) => PartSheet(kit: _kit, piece: piece, fitted: fitted),
      );

  Future<void> _showPower() => showDialog<void>(
    context: context,
    builder: (_) => _PowerSheet(kit: _kit),
  );
}

/// One part up close: its number, and what it can do from which grade on.
class PartSheet extends StatelessWidget {
  const PartSheet({
    super.key,
    required this.kit,
    required this.piece,
    this.fitted = false,
  });
  final PartKit kit;
  final KitPiece piece;
  final bool fitted;

  @override
  Widget build(BuildContext context) {
    final place = piece.place, label = PartKit.label(place);
    Widget text(String t, [Color color = Kraft.ink]) => Text(
      t,
      textAlign: TextAlign.center,
      style: GameType.style(GameType.body, color: color),
    );
    return KraftSheet(
      title: piece.kind.name,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SizedBox(
                width: 33 * Dots.cell,
                height: 28 * Dots.cell,
                child: CustomPaint(
                  painter: PartTilePainter(face: Kraft.rarity[piece.grade]),
                  child: HangarPicture(piece.kind.picture()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    text(tr(piece.gradeName), Kraft.cheeseLip),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GameIconImage(StatIcons.of(label), size: 22),
                        const SizedBox(width: 4),
                        text(tr(label), Kraft.soft),
                        const SizedBox(width: 8),
                        text(partValue(place, kit.value(piece))),
                      ],
                    ),
                    if (fitted) text('Lv.${kit.level(place)}', Kraft.soft),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var g = 0; g <= PartKit.top; g++)
            _GradeRow(
              grade: g,
              here: g == piece.grade,
              reached: g <= piece.grade,
              gift:
                  partGift(piece.kind, g) ??
                  '${tr(label)} ${partValue(place, kit.value(KitPiece(piece.kind, g)))}',
            ),
        ],
      ),
    );
  }
}

/// One rung of a part's way up: the colour of the grade and what it brings.
class _GradeRow extends StatelessWidget {
  const _GradeRow({
    required this.grade,
    required this.here,
    required this.reached,
    required this.gift,
  });
  final int grade;
  final bool here, reached;
  final String gift;

  @override
  Widget build(BuildContext context) => Container(
    height: 30,
    color: here ? Kraft.tape : null,
    child: Row(
      children: [
        SizedBox(
          width: 62,
          height: 24,
          child: CustomPaint(
            painter: PartTilePainter(face: Kraft.rarity[grade]),
            child: Center(
              child: Text(
                tr(kitGradeNames[grade]),
                textAlign: TextAlign.center,
                style: GameType.style(GameType.body, color: Kraft.ink),
              ),
            ),
          ),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              gift,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: GameType.style(
                GameType.body,
                color: reached ? Kraft.ink : Kraft.soft,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// What the craft and the cat tower add up to, opened from the box's front.
class _PowerSheet extends StatelessWidget {
  const _PowerSheet({required this.kit});
  final PartKit kit;

  @override
  Widget build(BuildContext context) {
    Widget text(String t, Color color) => Text(
      t,
      textAlign: TextAlign.center,
      style: GameType.style(GameType.body, color: color),
    );
    return KraftSheet(
      title: message('전투력 {0}', [kit.power]),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (label, value) in [
            ('화력', kit.attack + CatTower.attack(kit.tower)),
            ('선체', kit.hull + CatTower.hull(kit.tower)),
            ('무적', kit.guard),
            ('흡수', kit.pickup),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  GameIconImage(StatIcons.of(label), size: 26),
                  const SizedBox(width: 8),
                  text(tr(label), Kraft.soft),
                  const Spacer(),
                  text(partValue(KitPlace.nose, value), Kraft.ink),
                ],
              ),
            ),
          for (final e in kit.perks.entries)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: text(
                        [tr(e.key.title), if (e.value > 1) '×2'].join(' '),
                        Kraft.cheeseLip,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: text(tr(e.key.line), Kraft.soft),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Corner marks over a part: better than what is on, and how many alike
/// there are out of the three a merge takes.
class _MarksPainter extends CustomPainter {
  const _MarksPainter({
    required this.better,
    required this.alike,
    required this.wink,
  });
  final bool better, wink;
  final int alike;

  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final h = (size.height / Dots.cell).roundToDouble();
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
    if (better) {
      // a green arrow up in the corner
      for (final (x, y, n) in const [
        (4.0, 0.0, 1.0),
        (3.0, 1.0, 3.0),
        (2.0, 2.0, 5.0),
        (1.0, 3.0, 7.0),
        (3.0, 4.0, 3.0),
        (3.0, 5.0, 3.0),
      ]) {
        cell(w - 12 + x, 2 + y, n + 2, 2, Kraft.dark);
      }
      for (final (x, y, n) in const [
        (4.0, 0.0, 1.0),
        (3.0, 1.0, 3.0),
        (2.0, 2.0, 5.0),
        (3.0, 3.0, 3.0),
        (3.0, 4.0, 3.0),
      ]) {
        cell(w - 11 + x, 3 + y, n, 1, Kraft.tape);
      }
    }
    if (alike > 0) {
      final ready = alike >= 3;
      cell(w - 14, h - 7, 12, 5, Kraft.dark);
      for (var i = 0; i < 3; i++) {
        cell(
          w - 13 + i * 3.5 + (i == 0 ? 0 : .5),
          h - 6,
          3,
          3,
          i >= alike
              ? Kraft.soft
              : ready && wink
              ? Kraft.white
              : Kraft.cheeseLit,
        );
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.better != better || old.alike != alike || old.wink != wink;
}
