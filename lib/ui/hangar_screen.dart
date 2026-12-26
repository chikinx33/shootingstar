import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/dot_screen.dart';
import '../art/game_icons.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../data/cat_gear.dart';
import '../data/content.dart';
import '../data/profile.dart';
import '../data/ship_modules.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'arcade_home_widgets.dart' show CurrencyArt;
import 'audio_feedback.dart';
import 'game_decor.dart' show GameAppBar;
import 'game_theme.dart';
import 'hangar_scene.dart';
import 'item_info_card.dart' show StatIcons;
import 'kraft.dart';
import 'ship_hangar.dart';

/// A place on the craft: four take equipment, four take weapons.
class HangarSlot {
  const HangarSlot.gear(this.gear) : mount = null;
  const HangarSlot.weapon(this.mount) : gear = null;
  final CatGearSlot? gear;
  final String? mount;

  static const all = [
    HangarSlot.gear(CatGearSlot.nose),
    HangarSlot.gear(CatGearSlot.armor),
    HangarSlot.gear(CatGearSlot.wings),
    HangarSlot.gear(CatGearSlot.engines),
    HangarSlot.weapon('W1'),
    HangarSlot.weapon('W2'),
    HangarSlot.weapon('W3'),
    HangarSlot.weapon('S1'),
  ];

  String get id => gear?.name ?? mount!;
  String get name =>
      gear != null ? catGearSlotNames[gear]! : mountProfile(mount!).name;

  bool takes(HangarPiece piece) => gear != null
      ? piece.gear?.slot == gear
      : piece.part != null && mountAccepts(mount!, piece.part!.definition);
}

/// An owned piece of equipment or an owned weapon part.
class HangarPiece {
  const HangarPiece.gear(CatGearItem this.gear) : part = null;
  const HangarPiece.part(OwnedModulePart this.part) : gear = null;
  final CatGearItem? gear;
  final OwnedModulePart? part;

  String get id => gear != null ? 'g${gear!.id}' : 'p${part!.instanceId}';
  int get level => gear?.level ?? part!.level;
  int get maxLevel => gear?.maxLevel ?? 40;
  int get rarity => gear?.rarity ?? -1;
  String get name => gear?.name ?? part!.definition.name;
  Color get colour => rarity < 0 ? Kraft.plain : Kraft.rarity[rarity];
  String picture({bool small = false}) => gear != null
      ? HangarArt.gear(gear!, small: small)
      : HangarArt.part(part!.definition, small: small);
}

/// 격납고: the craft on the roof, its eight places beside it and the box of
/// spare parts below. One thing is picked at a time (the craft, a place or a
/// spare part) and the big button does what that thing needs.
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
  HangarSlot? _slot;
  String? _spare;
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
  HangarPiece? _on(HangarSlot slot) {
    if (slot.gear != null) {
      final item = p.catGear.equippedIn(slot.gear!);
      return item == null ? null : HangarPiece.gear(item);
    }
    final part = p.moduleLoadout.parts[slot.mount];
    return part == null ? null : HangarPiece.part(part);
  }

  /// Everything that is not on the craft and fits it, the best first.
  List<HangarPiece> _spares() {
    final mounted = {
      for (final part in p.moduleLoadout.parts.values) part.instanceId,
    };
    final out =
        [
              for (final i in p.catGear.items)
                if (!p.catGear.isEquipped(i)) HangarPiece.gear(i),
              for (final i in p.shipModules.owned.values)
                if (!mounted.contains(i.instanceId)) HangarPiece.part(i),
            ]
            .where(
              (i) => _slot == null
                  ? HangarSlot.all.any((s) => s.takes(i))
                  : _slot!.takes(i),
            )
            .toList();
    out.sort((a, b) {
      final r = b.rarity.compareTo(a.rarity);
      return r != 0 ? r : b.level.compareTo(a.level);
    });
    return out;
  }

  /// Where [piece] would go: the picked place, an empty one, or the first.
  HangarSlot _target(HangarPiece piece) {
    if (_slot != null && _slot!.takes(piece)) return _slot!;
    final fits = HangarSlot.all.where((s) => s.takes(piece)).toList();
    return fits.where((s) => _on(s) == null).firstOrNull ?? fits.first;
  }

  // ---------------------------------------------------------------- actions
  void _pick(HangarSlot? slot, {String? spare}) => setState(() {
    if (slot?.id != _slot?.id) {
      _page = 0;
      if (_pages.hasClients) _pages.jumpToPage(0);
    }
    _slot = slot;
    _spare = spare;
  });

  void _attach(HangarPiece piece, [HangarSlot? to]) {
    final slot = to ?? _target(piece);
    final done = piece.gear != null
        ? p.equipCatGear(piece.gear!.id)
        : p.equipModule(slot.mount!, piece.part!.instanceId);
    if (!done) {
      AudioDirector.current?.play('error');
      return;
    }
    _pick(slot);
    _play(CraftMove.attach, slot.id);
  }

  void _grow(HangarPiece? piece) {
    final done = piece == null
        ? p.upgradeAirframe()
        : piece.gear != null
        ? p.upgradeCatGear(piece.gear!.id)
        : p.upgradeModule(piece.part!.instanceId);
    if (!done) {
      AudioDirector.current?.play('error');
      return;
    }
    if (_spare == null) _play(CraftMove.grow, _slot?.id ?? 'armor');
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
          final at = HangarLayout(box.biggest, widget.top);
          final spares = _spares();
          final spare = spares.where((s) => s.id == _spare).firstOrNull;
          final on = _slot == null ? null : _on(_slot!);
          final goal = spare == null ? null : _target(spare);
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
              for (final (i, slot) in HangarSlot.all.indexed)
                Positioned.fromRect(
                  rect: at.box(
                    i < 4 ? 3 : 135 - 3 - HangarLayout.slotWide,
                    at.slots + (i % 4) * (HangarLayout.slot + at.slotGap),
                    HangarLayout.slotWide,
                    HangarLayout.slot,
                  ),
                  child: _slotTile(slot, goal),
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
                child: _buttons(spare, on, spares.isEmpty),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The craft in its box: tap picks it, a finger shoves it about, and parts
  /// dropped anywhere round it are fitted.
  Widget _dock(HangarLayout at) => DragTarget<HangarPiece>(
    onAcceptWithDetails: (d) {
      final box = context.findRenderObject()! as RenderBox;
      final y = box.globalToLocal(d.offset).dy / Dots.cell;
      final fits = HangarSlot.all.where((s) => s.takes(d.data)).toList();
      // a gun goes to the wings or, dropped low, to the tail
      _attach(
        d.data,
        fits.length < 2
            ? fits.first
            : y > at.craft.dy + 16
            ? fits.last
            : _target(d.data),
      );
    },
    builder: (context, over, _) => Center(
      child: Semantics(
        button: true,
        label: message('{0} Lv.{1}', [
          tr(ships[p.selectedShip].name),
          p.moduleLoadout.airframeLevel,
        ]),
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
  Widget _slotTile(HangarSlot slot, HangarSlot? goal) {
    final piece = _on(slot);
    final picked = _spare == null && _slot?.id == slot.id;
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
      label: piece == null
          ? message('{0} 비어 있음', [tr(slot.name)])
          : message('{0} {1} Lv.{2}', [
              tr(slot.name),
              tr(piece.name),
              piece.level,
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
            painter: _TilePainter(
              face: piece?.colour,
              picked: picked,
              // where the picked spare part would go
              lit: goal?.id == slot.id && beat % 6 < 3,
              strip: true,
            ),
            child: child,
          ),
          child: Column(
            children: [
              Expanded(
                child: piece == null
                    ? const SizedBox.expand()
                    : HangarPicture(piece.picture(small: true)),
              ),
              SizedBox(
                height: 7 * Dots.cell,
                child: OverflowBox(
                  maxHeight: 24,
                  child: Text(
                    piece == null ? '' : 'Lv.${piece.level}',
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
    label: message('장비 전투력 {0}', [p.catGear.power]),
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
              '${p.catGear.power}',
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
    List<HangarPiece> spares,
    HangarPiece? spare,
    HangarPiece? on,
  ) {
    final pages = math.max(1, (spares.length / 8).ceil());
    final page = _page.clamp(0, pages - 1);
    return KraftBox(
      child: Column(
        children: [
          SizedBox(
            height: HangarLayout.lid * Dots.cell,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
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

  Widget _cell(HangarPiece? piece) {
    if (piece == null) {
      return const CustomPaint(
        painter: _TilePainter(hollow: true),
        child: SizedBox.expand(),
      );
    }
    final picked = piece.id == _spare;
    final now = _on(_target(piece));
    // the plain question while rummaging: is it better than what is on?
    final better =
        piece.gear != null &&
        now?.gear != null &&
        piece.gear!.value > now!.gear!.value;
    final picture = HangarPicture(piece.picture());
    return Semantics(
      button: true,
      selected: picked,
      label: message('{0} Lv.{1}', [tr(piece.name), piece.level]),
      excludeSemantics: true,
      onTap: audible(() => _pick(_slot, spare: piece.id)),
      child: Draggable<HangarPiece>(
        data: piece,
        // sideways turns the page, up takes the part out of the box
        affinity: Axis.vertical,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () {
          AudioDirector.current?.play('pick');
          _pick(_slot, spare: piece.id);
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
                HangarPicture(piece.picture(), cells: const Size(28, 21)),
              ],
            ),
          ),
        ),
        childWhenDragging: const CustomPaint(
          painter: _TilePainter(hollow: true),
          child: SizedBox.expand(),
        ),
        child: GestureDetector(
          key: ValueKey('hangar-piece-${piece.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: audible(() => _pick(_slot, spare: piece.id), cue: 'select'),
          child: CustomPaint(
            painter: _TilePainter(face: piece.colour, picked: picked),
            foregroundPainter: better ? const _BetterPainter() : null,
            child: Stack(
              children: [
                Positioned.fill(child: picture),
                Positioned(
                  left: 6,
                  bottom: 2,
                  child: Text(
                    'Lv.${piece.level}',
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
  Widget _lid(HangarPiece? spare, HangarPiece? on) {
    final piece = spare ?? on;
    final snap = p.moduleLoadout;
    final empty = _slot != null && piece == null;
    final title = piece != null
        ? piece.name
        : empty
        ? _slot!.name
        : ships[p.selectedShip].name;
    final level = piece?.level ?? snap.airframeLevel;
    final was = spare == null ? null : _on(_target(spare));
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                tr(title),
                key: const Key('hangar-picked'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GameType.style(GameType.body, color: Kraft.ink),
              ),
            ),
            if (!empty) ...[
              const SizedBox(width: 8),
              Text(
                'Lv.$level',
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
                if (empty)
                  _word('비었다냥!')
                else if (piece == null) ...[
                  _stat('메인건', tr(snap.signatureName)),
                  const SizedBox(width: 12),
                  _stat('궁극기', tr(snap.ultimateName)),
                ] else
                  for (final (i, s) in hangarStats(
                    piece,
                    _target(piece),
                  ).indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    _stat(
                      s.$1,
                      s.$3(s.$2),
                      was: () {
                        if (was == null) return null;
                        final old = hangarStats(
                          was,
                          _target(piece),
                        ).where((o) => o.$1 == s.$1).firstOrNull;
                        return old == null || old.$3(old.$2) == s.$3(s.$2)
                            ? null
                            : s.$2 > old.$2;
                      }(),
                    ),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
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
        GameIconImage(StatIcons.of(label), size: 22),
        const SizedBox(width: 3),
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
  Widget _buttons(HangarPiece? spare, HangarPiece? on, bool nothing) {
    final empty = _slot != null && spare == null && on == null;
    final Widget main;
    if (spare != null) {
      main = _CheeseButton(
        key: const Key('hangar-main'),
        label: '붙이기',
        onPressed: () => _attach(spare),
      );
    } else if (empty) {
      main = _CheeseButton(
        key: const Key('hangar-main'),
        label: '상점 가기',
        onPressed: widget.onShop == null ? null : audible(widget.onShop),
      );
    } else {
      final level = on?.level ?? p.moduleLoadout.airframeLevel;
      final maxed = level >= (on?.maxLevel ?? 40);
      final churu = on?.gear?.upgradeChuru ?? p.moduleUpgradeCredits(level);
      final dust = on?.gear?.upgradeStardust ?? p.moduleUpgradePlans(level);
      main = _CheeseButton(
        key: const Key('hangar-main'),
        label: maxed ? '최고 레벨' : '강화',
        price: maxed
            ? const []
            : [
                (CurrencyArt.churu, '츄르', churu, p.credits >= churu),
                if (dust > 0)
                  (CurrencyArt.stardust, '별가루', dust, p.blueprints >= dust),
              ],
        onPressed: maxed ? null : () => _grow(on),
      );
    }
    final piece = spare ?? on;
    return Row(
      children: [
        Expanded(child: main),
        if (!empty) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 112,
            child: KraftButton(
              key: const Key('hangar-side'),
              height: HangarLayout.button * Dots.cell,
              label: piece == null ? '기체 바꾸기' : '자세히',
              onPressed: audible(
                piece == null
                    ? _changeShip
                    : () => _showPiece(piece, spare == null ? _slot : null),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------- the sheets
  Future<void> _showPiece(HangarPiece piece, HangarSlot? on) =>
      showDialog<void>(
        context: context,
        builder: (_) => _PieceSheet(
          profile: p,
          piece: piece,
          slot: on ?? _target(piece),
          fitted: on != null,
          onGone: () => _pick(_slot),
        ),
      );

  Future<void> _showPower() => showDialog<void>(
    context: context,
    builder: (_) => _PowerSheet(profile: p),
  );
}

String _percent(double v) {
  final pct = v * 100;
  return '+${pct == pct.roundToDouble() ? pct.round() : pct.toStringAsFixed(1)}%';
}

/// Label, value and how it is written, for the lid and the detail sheet.
List<(String, double, String Function(double))> hangarStats(
  HangarPiece piece,
  HangarSlot slot,
) {
  final gear = piece.gear;
  if (gear != null) return [(gear.statLabel, gear.value, _percent)];
  final part = piece.part!;
  final s = resolvePartStats(part, mountProfile(slot.mount ?? 'W1'));
  String one(double v) => v.toStringAsFixed(1);
  if (!part.definition.weapon) {
    return [('지원 효율', s.supportPower, (v) => '${(v * 100).round()}%')];
  }
  return [
    ('피해', s.damage, one),
    ('초당 발사', s.fireRate, one),
    ('발사 수', s.count.toDouble(), (v) => '${v.round()}'),
    if (s.pierce > 0) ('관통', s.pierce.toDouble(), (v) => '+${v.round()}'),
  ];
}

/// The big cheese button with its price beside the word.
class _CheeseButton extends StatelessWidget {
  const _CheeseButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.price = const [],
  });
  final String label;
  final VoidCallback? onPressed;

  /// Picture, name, amount, and whether there is enough of it.
  final List<(String, String, int, bool)> price;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    label: [
      tr(label),
      for (final (_, name, amount, _) in price) '${tr(name)} $amount',
    ].join(' · '),
    excludeSemantics: true,
    onTap: onPressed,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: CheeseSlab(
        off: onPressed == null,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr(label),
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: GameType.style(GameType.title, color: Kraft.ink),
                ),
                for (final (image, _, amount, enough) in price) ...[
                  const SizedBox(width: 10),
                  Image.asset(
                    image,
                    width: 26,
                    height: 26,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '$amount',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: GameType.style(
                      GameType.body,
                      color: enough ? Kraft.ink : Kraft.lack,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// One piece up close: its numbers, its set, and what is done rarely
/// (locking, taking off, taking apart).
class _PieceSheet extends StatefulWidget {
  const _PieceSheet({
    required this.profile,
    required this.piece,
    required this.slot,
    required this.fitted,
    required this.onGone,
  });
  final Profile profile;
  final HangarPiece piece;
  final HangarSlot slot;
  final bool fitted;

  /// Called when the piece left its place or the box.
  final VoidCallback onGone;

  @override
  State<_PieceSheet> createState() => _PieceSheetState();
}

class _PieceSheetState extends State<_PieceSheet> {
  /// Taking apart asks once more, on the button itself.
  bool _sure = false;
  Profile get p => widget.profile;

  void _apart() {
    if (!_sure) {
      setState(() => _sure = true);
      return;
    }
    final gear = widget.piece.gear;
    final done = gear != null
        ? p.dismantleCatGear(gear.id)
        : p.salvageModule(widget.piece.part!.instanceId);
    if (!done) return;
    Navigator.pop(context);
    widget.onGone();
  }

  void _off() {
    if (!p.equipModule(widget.slot.mount!, null)) return;
    Navigator.pop(context);
    widget.onGone();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: p,
    builder: (context, _) {
      final piece = widget.piece, gear = piece.gear, part = piece.part;
      final locked = gear?.locked ?? false;
      final loose = gear != null
          ? !widget.fitted && !locked
          : p.canSalvageModule(part!.instanceId);
      final churu = gear?.dismantleChuru ?? 20 + piece.level * 5;
      final dust = gear?.dismantleStardust ?? 1 + piece.level ~/ 3;
      Widget text(String t, [Color color = Kraft.ink]) => Text(
        t,
        textAlign: TextAlign.center,
        style: GameType.style(GameType.body, color: color),
      );
      return KraftSheet(
        title: piece.name,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 33 * Dots.cell,
                  height: 28 * Dots.cell,
                  child: CustomPaint(
                    painter: _TilePainter(face: piece.colour),
                    child: HangarPicture(piece.picture()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      text(
                        [
                          if (gear != null) tr(catGearRarityNames[gear.rarity]),
                          'Lv.${piece.level}/${piece.maxLevel}',
                        ].join('  '),
                        Kraft.cheeseLip,
                      ),
                      for (final (label, value, write) in hangarStats(
                        piece,
                        widget.slot,
                      ))
                        Row(
                          children: [
                            GameIconImage(StatIcons.of(label), size: 22),
                            const SizedBox(width: 4),
                            Text(
                              tr(label),
                              textAlign: TextAlign.center,
                              style: GameType.style(
                                GameType.body,
                                color: Kraft.soft,
                              ),
                            ),
                            const Spacer(),
                            text(write(value)),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (gear != null)
              for (final (need, effect) in [
                (2, catGearSet(gear.set).two),
                (4, catGearSet(gear.set).four),
              ])
                _SetLine(
                  need: need,
                  have: p.catGear.setCounts[gear.set] ?? 0,
                  effect: effect,
                )
            else
              text(tr(part!.definition.effect), Kraft.soft),
            const SizedBox(height: 12),
            Row(
              children: [
                if (gear != null)
                  Expanded(
                    child: KraftButton(
                      key: const Key('hangar-lock'),
                      label: locked ? '잠금 해제' : '잠금',
                      onPressed: audible(() => p.toggleCatGearLock(gear.id)),
                    ),
                  )
                else if (widget.fitted)
                  Expanded(
                    child: KraftButton(
                      key: const Key('hangar-off'),
                      label: '떼기',
                      onPressed: audible(_off),
                    ),
                  ),
                if (!widget.fitted) ...[
                  if (gear != null) const SizedBox(width: 8),
                  Expanded(
                    child: KraftButton(
                      key: const Key('hangar-apart'),
                      label: _sure ? '정말 분해!' : '분해',
                      semanticLabel: message('분해 · 츄르 {0} · 별가루 {1}', [
                        churu,
                        dust,
                      ]),
                      face: _sure ? Kraft.tomato : Kraft.face,
                      ink: _sure ? Kraft.white : Kraft.ink,
                      onPressed: loose ? audible(_apart) : null,
                    ),
                  ),
                ],
              ],
            ),
            if (!widget.fitted && loose) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (image, amount) in [
                    (CurrencyArt.churu, churu),
                    (CurrencyArt.stardust, dust),
                  ]) ...[
                    GameIconImage(image, size: 26),
                    const SizedBox(width: 2),
                    text('+$amount', Kraft.good),
                    const SizedBox(width: 10),
                  ],
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
}

/// A set effect with as many paws filled as pieces are worn.
class _SetLine extends StatelessWidget {
  const _SetLine({
    required this.need,
    required this.have,
    required this.effect,
  });
  final int need, have;
  final String effect;

  @override
  Widget build(BuildContext context) {
    final on = have >= need;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              '${math.min(have, need)}/$need',
              textAlign: TextAlign.center,
              style: GameType.style(
                GameType.body,
                color: on ? Kraft.good : Kraft.soft,
              ),
            ),
          ),
          Flexible(
            child: Text(
              tr(effect),
              textAlign: TextAlign.center,
              style: GameType.style(
                GameType.body,
                color: on ? Kraft.good : Kraft.soft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What all the equipment adds up to, opened from the box's front.
class _PowerSheet extends StatelessWidget {
  const _PowerSheet({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final b = profile.catGear.bonuses, counts = profile.catGear.setCounts;
    return KraftSheet(
      title: message('전투력 {0}', [profile.catGear.power]),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, value) in [
            ('화력', b.damage),
            ('선체', b.hull),
            ('방어', b.reduction),
            ('무적', b.guard),
            ('흡수', b.pickup),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  GameIconImage(StatIcons.of(label), size: 26),
                  const SizedBox(width: 8),
                  Text(
                    tr(label),
                    textAlign: TextAlign.center,
                    style: GameType.style(GameType.body, color: Kraft.soft),
                  ),
                  const Spacer(),
                  Text(
                    _percent(value),
                    textAlign: TextAlign.center,
                    style: GameType.style(GameType.body, color: Kraft.ink),
                  ),
                ],
              ),
            ),
          for (final set in catGearSets)
            if ((counts[set.id] ?? 0) >= 2) ...[
              const SizedBox(height: 8),
              Text(
                tr(set.name),
                textAlign: TextAlign.center,
                style: GameType.style(GameType.body, color: Kraft.cheeseLip),
              ),
              _SetLine(
                need: counts[set.id]! >= 4 ? 4 : 2,
                have: counts[set.id]!,
                effect: counts[set.id]! >= 4 ? set.four : set.two,
              ),
            ],
        ],
      ),
    );
  }
}

/// A compartment of the box or a place beside the craft. The face tells the
/// rarity; an empty place is a dashed outline, an empty compartment is bare
/// cardboard.
class _TilePainter extends CustomPainter {
  const _TilePainter({
    this.face,
    this.picked = false,
    this.lit = false,
    this.strip = false,
    this.hollow = false,
  });
  final Color? face;
  final bool picked, lit, strip, hollow;

  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final h = (size.height / Dots.cell).roundToDouble();
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
    if (hollow) {
      cell(0, 0, w, h, Kraft.rib);
      cell(1, 1, w - 2, h - 2, Kraft.lip);
      cell(1, 1, w - 2, 2, Kraft.soft);
      cell(1, h - 2, w - 2, 1, Kraft.rib);
      c.restore();
      return;
    }
    final frame = picked || lit ? Kraft.tape : Kraft.dark;
    final body = face;
    if (body == null) {
      // nothing here yet: a dashed outline over the roof
      cell(1, 1, w - 2, h - 2, Kraft.hole);
      for (var x = 1.0; x < w - 2; x += 4) {
        cell(x, 0, 2, 1, Kraft.tape);
        cell(x, h - 1, 2, 1, Kraft.tape);
      }
      for (var y = 1.0; y < h - 2; y += 4) {
        cell(0, y, 1, 2, Kraft.tape);
        cell(w - 1, y, 1, 2, Kraft.tape);
      }
      if (lit || picked) {
        cell(1, 1, w - 2, 1, Kraft.cheeseLit);
        cell(1, h - 2, w - 2, 1, Kraft.cheeseLit);
        cell(1, 1, 1, h - 2, Kraft.cheeseLit);
        cell(w - 2, 1, 1, h - 2, Kraft.cheeseLit);
      }
      cell(w / 2 - .5, h / 2 - 3, 1, 7, Kraft.tape);
      cell(w / 2 - 3.5, h / 2, 7, 1, Kraft.tape);
      c.restore();
      return;
    }
    cell(1, 0, w - 2, h, frame);
    cell(0, 1, w, h - 2, frame);
    if (!picked) cell(1, 1, w - 2, h - 2, Kraft.dark);
    final low = strip ? 7.0 : 0.0;
    final inset = picked ? 2.0 : 1.0;
    cell(inset, inset, w - inset * 2, h - inset * 2, body);
    cell(inset, inset, w - inset * 2, 1, Color.lerp(body, Kraft.white, .45)!);
    cell(
      inset,
      h - low - inset - 1,
      w - inset * 2,
      1,
      Color.lerp(body, Kraft.dark, .25)!,
    );
    if (picked) {
      // a thick white frame with a dark line inside
      cell(2, 2, w - 4, 1, Kraft.dark);
      cell(2, h - 3, w - 4, 1, Kraft.dark);
      cell(2, 2, 1, h - 4, Kraft.dark);
      cell(w - 3, 2, 1, h - 4, Kraft.dark);
    }
    if (strip) cell(inset, h - low, w - inset * 2, low - inset, Kraft.tape);
    c.restore();
  }

  @override
  bool shouldRepaint(_TilePainter old) =>
      old.face != face ||
      old.picked != picked ||
      old.lit != lit ||
      old.hollow != hollow;
}

/// "Better than what is on": an arrow up in the corner, over the picture.
class _BetterPainter extends CustomPainter {
  const _BetterPainter();

  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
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
    c.restore();
  }

  @override
  bool shouldRepaint(_BetterPainter old) => false;
}
