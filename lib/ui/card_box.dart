import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/houses.dart';
import '../game/engine.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'audio_feedback.dart';
import 'game_theme.dart';
import 'hangar_scene.dart';
import 'kraft.dart';
import 'skill_cards.dart';
import 'sky_text.dart';

/// Pictures of the run deck, all in assets/art/cards_v13.
abstract final class CardPictures {
  static const root = 'cards_v13/';
  static String part(RunKind k) => switch (k) {
    RunKind.vulcan => '${root}vulcan',
    RunKind.fish => '${root}part_fish',
    RunKind.mortar => '${root}mortar',
    RunKind.paw => '${root}part_paw',
    RunKind.yarn => '${root}part_yarn',
    RunKind.laser => '${root}laser',
    RunKind.crescent => '${root}crescent',
    RunKind.ball => '${root}bounce',
    RunKind.zap => '${root}zap',
  };
  static String mod(RunMod m) => '${root}mod_${m.name}';
  static String habit(CatHabit h) => '${root}hab_${h.name}';
  static const kibble = '${root}kibble', snack = '${root}repair';

  static List<String> get all => [
    for (final k in RunKind.values) part(k),
    for (final m in RunMod.values) mod(m),
    for (final h in CatHabit.values) habit(h),
    kibble,
    snack,
  ];
  static String asset(String name) => 'assets/art/$name.webp';
}

/// Picking a card (docs/REBUILD_DESIGN.md 13.5 ④): the craft hovers above an
/// open cardboard box with three wide cards. The first touch on a card shows
/// on the craft what it does, a second one on the same card takes it.
class CardBox extends StatefulWidget {
  const CardBox({
    super.key,
    required this.game,
    required this.onChoose,
    required this.onReroll,
    this.onLeave,
    this.sets = const {},
  });
  final GameEngine game;
  final ValueChanged<String> onChoose;
  final VoidCallback onReroll;

  /// Out of the trader's stall.
  final VoidCallback? onLeave;

  /// The set each piece of the airframe belongs to.
  final Map<String, String> sets;

  @override
  State<CardBox> createState() => _CardBoxState();
}

class _CardBoxState extends State<CardBox> with TickerProviderStateMixin {
  late final _deal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final _look = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final _take = AnimationController(vsync: this);
  String _hand = '';
  String? _seen, _taken;

  GameEngine get game => widget.game;
  bool get _still =>
      MediaQuery.disableAnimationsOf(context) ||
      !TickerMode.valuesOf(context).enabled;

  @override
  void initState() {
    super.initState();
    HangarArt.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open();
  }

  @override
  void didUpdateWidget(CardBox old) {
    super.didUpdateWidget(old);
    _open();
  }

  /// New cards slide up out of the box.
  void _open() {
    final hand = game.choices.map((c) => c.id).join(',');
    if (hand == _hand) return;
    _hand = hand;
    _seen = _taken = null;
    _take.value = 0;
    _look.value = 0;
    if (_still) {
      _deal.value = 1;
      return;
    }
    _deal.forward(from: 0);
    AudioDirector.current?.play('level');
  }

  @override
  void dispose() {
    _deal.dispose();
    _look.dispose();
    _take.dispose();
    super.dispose();
  }

  void _touch(String id) {
    // the finger may still be on its way down from the flight
    if (_taken != null || _deal.value < .7) return;
    final audio = AudioDirector.current;
    if (_seen != id) {
      setState(() => _seen = id);
      audio?.play('pick');
      if (_still) {
        _look.value = .7;
      } else {
        _look
          ..value = 0
          ..repeat(count: 40);
      }
      return;
    }
    if ((game.priceOf(id) ?? 0) > (game.deck?.kibble ?? 0)) {
      audio?.play('error');
      return;
    }
    final fuse = RunCard.of(id) is FuseCard;
    setState(() => _taken = id);
    audio?.play(fuse ? 'evolution' : 'equip');
    _look.stop();
    _take
      ..duration = Duration(milliseconds: _still ? 60 : (fuse ? 900 : 480))
      ..forward(from: 0).whenComplete(() {
        if (mounted && _taken == id) widget.onChoose(id);
      });
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final deck = game.deck;
    final cards = game.choices;
    return LayoutBuilder(
      builder: (context, box) {
        const foot = 68.0, gap = 8.0;
        final high = Dots.snapCell(
          ((box.maxHeight * .6 - foot) / 3 - gap).clamp(76.0, 108.0),
        );
        final below = (high + gap) * 3 + foot + 12;
        final above = math.max(0.0, box.maxHeight - below);
        return Stack(
          key: const Key('card-box'),
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: above + 14,
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: _CraftPainter(
                    game: game,
                    sets: widget.sets,
                    look: _look,
                    take: _take,
                    card: _seen == null ? null : RunCard.of(_seen!),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              top: above - 24,
              child: const CustomPaint(painter: _BoxPainter()),
            ),
            Positioned(
              left: 60,
              right: 60,
              top: 8,
              child: _taken != null
                  ? const SizedBox.shrink()
                  : SkyLine(
                      _seen != null
                          ? '한 번 더 눌러라냥!'
                          : game.handKind == HandKind.shop
                          ? '뭘 살까냥?'
                          : '하나 골라라냥!',
                      key: const Key('card-hint'),
                      color: _seen == null ? Kraft.white : Kraft.cheeseLit,
                    ),
            ),
            if (deck != null)
              Positioned(
                right: 10,
                top: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      CardPictures.asset(CardPictures.kibble),
                      width: 28,
                      height: 24,
                      filterQuality: FilterQuality.none,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 4),
                    SkyText('${deck.kibble}', color: Kraft.white),
                  ],
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              top: above + 8,
              child: AnimatedBuilder(
                animation: Listenable.merge([_deal, _take]),
                builder: (context, _) => Column(
                  children: [
                    for (var i = 0; i < cards.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: gap),
                        child: Transform.translate(
                          offset: _shift(i, cards[i].id, box.maxHeight),
                          child: SizedBox(
                            height: high,
                            child: _taken == cards[i].id && _take.value >= .3
                                ? null
                                : _Card(
                                    key: Key('upgrade-${cards[i].id}'),
                                    game: game,
                                    choice: cards[i],
                                    seen: _seen == cards[i].id,
                                    price: game.priceOf(cards[i].id),
                                    flash: _taken == cards[i].id,
                                    onTap: () => _touch(cards[i].id),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_taken == null)
              Positioned(
                left: 60,
                right: 60,
                bottom: 8,
                height: 56,
                child: _again(deck),
              )
            else
              for (var i = 0; i < cards.length; i++)
                if (cards[i].id == _taken)
                  _flight(
                    cards[i],
                    Offset(24, above + 16 + i * (high + gap)),
                    Offset(
                      box.maxWidth / 2 - _tile / 2,
                      (above + 14) * .55 - _tile / 2,
                    ),
                  ),
          ],
        );
      },
    );
  }

  static const _tile = 60.0;

  /// What was on the card leaps up to the craft.
  Widget _flight(UpgradeChoice choice, Offset from, Offset to) =>
      AnimatedBuilder(
        animation: _take,
        builder: (context, child) {
          final t = ((_take.value - .3) / .5).clamp(0.0, 1.0);
          final at = Offset.lerp(from, to, Curves.easeIn.transform(t))!;
          final side = math.sin(t * math.pi) * 40;
          return Positioned(
            left: at.dx - side,
            top: at.dy,
            width: _tile,
            height: _tile,
            child: t <= 0 || t >= 1 ? const SizedBox.shrink() : child!,
          );
        },
        child: IgnorePointer(child: _CardPicture(choice)),
      );

  /// Up out of the box one after the other; the others drop back once one
  /// is taken.
  Offset _shift(int i, String id, double high) {
    if (_taken != null) {
      if (id == _taken) return Offset.zero;
      return Offset(
        0,
        high * Curves.easeIn.transform((_take.value / .6).clamp(0.0, 1.0)),
      );
    }
    final t = ((_deal.value - i * .16) / .6).clamp(0.0, 1.0);
    return Offset(0, (1 - Curves.easeOutBack.transform(t)) * high * .8);
  }

  Widget _again(RunDeck? deck) {
    if (game.handKind == HandKind.found) return const SizedBox.shrink();
    if (game.handKind == HandKind.shop) {
      return KraftButton(
        key: const Key('leave-stall'),
        label: '나가기',
        height: 56,
        onPressed: audible(widget.onLeave ?? () {}),
      );
    }
    final price = deck?.redrawPrice ?? 0;
    final can = deck == null
        ? game.rerolls > 0 && !game.chestSelection
        : deck.canRedraw;
    if (deck == null && !can) return const SizedBox.shrink();
    return KraftPriceButton(
      key: const Key('reroll-upgrades'),
      label: '다시 뽑기',
      image: CardPictures.asset(CardPictures.kibble),
      price: deck == null ? game.rerolls : price,
      onPressed: can && _taken == null
          ? audible(() {
              widget.onReroll();
              if (mounted) setState(_open);
            })
          : null,
    );
  }
}

/// What is on the craft, on the pause sheet: one tile for every place.
class DeckRow extends StatelessWidget {
  const DeckRow(this.deck, {super.key});
  final RunDeck deck;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < RunDeck.seats; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        _tile(i < deck.parts.length ? deck.parts[i] : null),
      ],
    ],
  );

  Widget _tile(RunPart? p) => Semantics(
    label: p == null ? null : tr(p.title),
    child: SizedBox(
      width: 48,
      child: Column(
        children: [
          SizedBox.square(
            dimension: 48,
            child: p == null
                ? const CustomPaint(painter: _TilePainter(Kraft.shade))
                : _CardPicture(
                    (p.merged
                            ? FuseCard(p.travel, p.effect)
                            : JoinCard(p.travel))
                        .choice,
                  ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: Dots.cell * 5,
            child: p == null
                ? null
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < (p.merged ? 4 : RunPart.slots); i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Dots.cell / 2,
                          ),
                          child: Container(
                            width: Dots.cell * (p.merged ? 3 : 5),
                            color: i < p.mods.length
                                ? Kraft.cheeseLip
                                : Kraft.lip.withValues(alpha: .35),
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

/// One wide card: a big picture, a name, one short line.
class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.game,
    required this.choice,
    required this.seen,
    required this.flash,
    required this.onTap,
    this.price,
  });
  final GameEngine game;
  final UpgradeChoice choice;
  final bool seen, flash;

  /// In kibble, on the trader's stall.
  final int? price;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final card = RunCard.of(choice.id);
    final special = card is FuseCard || card is RareCard;
    final dear = price != null && price! > (game.deck?.kibble ?? 0);
    return Semantics(
      button: true,
      selected: seen,
      label: [
        tr(choice.title),
        _words(card),
        if (price != null) '$price',
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: KraftPress(
          builder: (down) => Padding(
            padding: EdgeInsets.only(top: down ? Dots.cell * 2 : 0),
            child: KraftBox(
              face: flash
                  ? Kraft.white
                  : seen
                  ? Kraft.cheese
                  : special
                  ? Kraft.cheeseLit
                  : Kraft.face,
              shade: seen ? Kraft.cheeseDim : Kraft.shade,
              edge: seen || special ? Kraft.cheeseLip : Kraft.lip,
              lip: down ? 1 : 3,
              ribs: false,
              holes: seen && !flash,
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 5),
              child: Row(
                children: [
                  AspectRatio(aspectRatio: 1, child: _CardPicture(choice)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, room) => Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // big letters only where two lines fit under them
                          _line(
                            choice.title,
                            room.maxHeight < 72 + Dots.cell
                                ? GameType.heading
                                : GameType.title,
                            Kraft.ink,
                          ),
                          const SizedBox(height: Dots.cell),
                          // letters are never squeezed, so long words take a
                          // second line
                          Text(
                            _words(card),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: GameType.style(
                              GameType.body,
                              color: Kraft.soft,
                            ).copyWith(height: 1.125),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (price != null) ...[
                    const SizedBox(width: 6),
                    Image.asset(
                      CardPictures.asset(CardPictures.kibble),
                      width: 28,
                      height: 24,
                      filterQuality: FilterQuality.none,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$price',
                      textAlign: TextAlign.center,
                      style: GameType.style(
                        GameType.body,
                        color: dear ? Kraft.tomato : Kraft.ink,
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

  /// What it does; a change also says to which part.
  String _words(RunCard? card) => switch (card) {
    RareCard(:final mods) => [for (final m in mods) tr(m.title)].join(' + '),
    ModCard(:final kind, :final mod) => '${tr(kind.title)}: ${tr(mod.line)}',
    FuseCard(:final one, :final two) => '${tr(one.travel)} ${tr(two.effect)}',
    _ => tr(choice.description),
  };

  Widget _line(String text, double size, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      tr(text),
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      style: GameType.style(size, color: color).copyWith(height: 1.125),
    ),
  );
}

/// The picture of a card on its coloured ground.
class _CardPicture extends StatelessWidget {
  const _CardPicture(this.choice);
  final UpgradeChoice choice;

  @override
  Widget build(BuildContext context) {
    final card = RunCard.of(choice.id);
    Widget art(String name, {double k = 1, Alignment at = Alignment.center}) =>
        Align(
          alignment: at,
          child: FractionallySizedBox(
            widthFactor: k,
            heightFactor: k,
            child: Image.asset(
              CardPictures.asset(name),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        );
    final (ground, pictures) = switch (card) {
      JoinCard(:final kind) => (
        Kraft.rarity[2],
        [art(CardPictures.part(kind), k: .84)],
      ),
      RareCard(:final kind, :final mods) => (
        Kraft.rarity[3],
        [
          art(CardPictures.part(kind), k: .62, at: Alignment.topCenter),
          for (final (i, m) in mods.indexed)
            art(
              CardPictures.mod(m),
              k: .5,
              at: i == 0 ? Alignment.bottomLeft : Alignment.bottomRight,
            ),
        ],
      ),
      ModCard(:final kind, :final mod) => (
        Kraft.tape,
        [
          art(CardPictures.part(kind), k: .5, at: Alignment.topLeft),
          art(CardPictures.mod(mod), k: .7, at: Alignment.bottomRight),
        ],
      ),
      FuseCard(:final one, :final two) => (
        Kraft.rarity[3],
        [
          art('${CardPictures.root}burst'),
          art(CardPictures.part(one), k: .6, at: Alignment.topLeft),
          art(CardPictures.part(two), k: .6, at: Alignment.bottomRight),
        ],
      ),
      HabitCard(:final habit) => (
        Kraft.rarity[1],
        [art(CardPictures.habit(habit), k: .84)],
      ),
      SnackCard() => (Kraft.tape, [art(CardPictures.snack, k: .8)]),
      null => (
        Kraft.plain,
        [
          if (SkillCardArt.art(choice) case final asset?)
            Image.asset(asset, fit: BoxFit.contain),
        ],
      ),
    };
    return CustomPaint(
      painter: _TilePainter(ground),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Stack(fit: StackFit.expand, children: pictures),
      ),
    );
  }
}

/// The coloured ground behind a card's picture.
class _TilePainter extends CustomPainter {
  const _TilePainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final h = (size.height / Dots.cell).roundToDouble();
    final p = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), p..color = color);
    c.save();
    c.scale(Dots.cell);
    cell(1, 0, w - 2, h, Kraft.dark);
    cell(0, 1, w, h - 2, Kraft.dark);
    cell(1, 1, w - 2, h - 2, color);
    cell(1, 1, w - 2, 1, Color.lerp(color, Kraft.dark, .3)!);
    cell(1, h - 3, w - 2, 2, Color.lerp(color, Kraft.white, .35)!);
    c.restore();
  }

  @override
  bool shouldRepaint(_TilePainter old) => old.color != color;
}

/// The inside of the box the cards lie in, its flaps folded open.
class _BoxPainter extends CustomPainter {
  const _BoxPainter();
  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final h = (size.height / Dots.cell).ceilToDouble();
    final p = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), p..color = color);
    c.save();
    c.scale(Dots.cell);
    // the far wall and its cut edge
    cell(0, 8, w, h - 8, Kraft.dark);
    cell(0, 9, w, h - 9, Kraft.rib);
    cell(0, 9, w, 1, Kraft.face);
    // the floor, darker, and the two side walls
    cell(3, 17, w - 6, h - 17, Kraft.lip);
    cell(3, 17, w - 6, 2, Color.lerp(Kraft.lip, Kraft.dark, .35)!);
    // the flaps lie open to both sides
    for (var i = 0.0; i < 16; i++) {
      final wide = 21 - i;
      for (final right in const [false, true]) {
        final x = right ? w - wide : 0.0;
        cell(x, i, wide, 1, i == 0 ? Kraft.dark : Kraft.face);
        cell(right ? x - 1 : wide, i, 1, 1, Kraft.dark);
        if (i > 12) cell(x, i, wide, 1, Kraft.shade);
      }
    }
    for (final right in const [false, true]) {
      cell(right ? w - 6 : 0, 16, 6, 1, Kraft.dark);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_BoxPainter old) => false;
}

/// The craft over the garden with everything that is on it so far, and what
/// the card under the finger would do to it.
class _CraftPainter extends CustomPainter {
  _CraftPainter({
    required this.game,
    required this.sets,
    required this.look,
    required this.take,
    required this.card,
  }) : super(repaint: Listenable.merge([look, take, TownArt.revision]));
  final GameEngine game;
  final Map<String, String> sets;
  final Animation<double> look, take;
  final RunCard? card;

  /// Where the parts sit round the craft, in picture dots.
  static const seats = [
    Offset(-46, -2),
    Offset(46, -2),
    Offset(-42, 26),
    Offset(42, 26),
    Offset(0, -36),
  ];

  static final _sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  static final _white = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false
    ..colorFilter = const ColorFilter.mode(Kraft.white, BlendMode.srcATop);
  static final _ink = Paint()..isAntiAlias = false;

  void _cell(Canvas c, double x, double y, double w, double h, Color color) =>
      c.drawRect(
        Rect.fromLTWH(
          x.roundToDouble(),
          y.roundToDouble(),
          w.roundToDouble(),
          h.roundToDouble(),
        ),
        _ink..color = color,
      );

  void _picture(Canvas c, String name, Offset at, {Paint? paint}) {
    final image = TownArt.picture(name);
    if (image == null) return;
    c.drawImage(
      image,
      Offset(
        (at.dx - image.width / 2).roundToDouble(),
        (at.dy - image.height / 2).roundToDouble(),
      ),
      paint ?? _sharp,
    );
  }

  @override
  void paint(Canvas c, Size size) {
    final rows = (size.height / Dots.cell).ceilToDouble();
    final night = game.nightStage;
    c.save();
    c.clipRect(Offset.zero & size);
    c.scale(Dots.cell);
    _cell(c, 0, 0, 135, rows, night ? GameTown.nightSky : GameTown.daySky);
    final stage = game.stageIndex.clamp(0, 99);
    final hood = neighborhoodOf(stage);
    // the lawn in front of the house reaches down to the box
    final up = rows - 214;
    for (final (name, x, y) in [
      (TownArt.back(hood, night), 0.0, 0.0),
      (TownArt.yard(hood, night), 0.0, 134.0),
      (TownArt.house(stage, night), 0.0, 104.0),
    ]) {
      final image = TownArt.picture(name);
      if (image != null) c.drawImage(image, Offset(x, y + up), _sharp);
    }

    final deck = game.deck;
    final parts = deck?.parts ?? const <RunPart>[];
    final t = look.value;
    final middle = Offset(67, (rows * .55).roundToDouble());
    // a part that comes complete lands like any other
    final now = switch (card) {
      RareCard(:final kind, :final mods) =>
        parts.any((p) => !p.merged && p.travel == kind)
            ? ModCard(kind, mods.first)
            : JoinCard(kind),
      final other => other,
    };
    // how far the new part has come: it flies in, slams on and stays
    final fly = now == null ? 1.0 : (t / .28).clamp(0.0, 1.0);
    final slam = now != null && t >= .28 && t < .36;
    final hop = slam ? 2.0 : 0.0;
    final craft = middle + Offset(0, hop);

    if (now is JoinCard && t > .4) {
      _sample(c, now.kind, craft, ((t - .4) / .6).clamp(0.0, 1.0));
    }

    final coming = now is JoinCard ? game.bayOf(now.kind) : null;
    final hidden = {
      ...ShipSpriteArt.hiddenFor(game.moduleLoadout),
      ...game.detachedLayers,
    };
    final own = coming == null
        ? const <String>{}
        : {
            ...?InFlightAssembly.layers[coming],
            // a piece of the airframe comes back with it
            ...?InFlightAssembly.layers[game.hullPieces.firstOrNull],
          };
    final beat = (t * 24).floor();
    for (final id in HangarPainter.order) {
      if (hidden.contains(id) && !own.contains(id)) continue;
      var at = craft;
      Paint? paint;
      if (own.contains(id)) {
        final side = id.endsWith('_l')
            ? -1.0
            : id.endsWith('_r')
            ? 1.0
            : 0.0;
        at += Offset(side * 50, side == 0 ? -60 : -14) * (1 - fly);
        if (slam) paint = _white;
      }
      // the card has reached the craft
      if (take.value > .8 && take.value < .93) paint = _white;
      HangarArt.layer(
        c,
        HangarPainter.layerName(game.shipIndex.clamp(0, 2), id, sets, beat),
        at.dx.roundToDouble(),
        at.dy.roundToDouble(),
        paint: paint,
      );
    }

    // what is on it, each with its two places for changes
    for (var i = 0; i < parts.length && i < seats.length; i++) {
      final p = parts[i];
      var at = craft + seats[i];
      if (now is FuseCard && !p.merged) {
        final first = p.travel == now.one, second = p.travel == now.two;
        if (first || second) {
          final to = craft + const Offset(0, 14);
          final k = take.value > 0 ? 1.0 : fly * fly;
          at = Offset.lerp(at, to + Offset(first ? -7 : 7, 0), k)!;
          _part(c, p, at, white: slam);
          continue;
        }
      }
      _part(c, p, at);
      if (now is ModCard && !p.merged && p.travel == now.kind) {
        final from = Offset(at.dx, -14);
        _picture(
          c,
          CardPictures.mod(now.mod),
          Offset.lerp(from, at + const Offset(0, -4), fly)!,
          paint: slam ? _white : null,
        );
        if (t > .36) _strokes(c, at, t);
      }
    }
    if (now is JoinCard && parts.length < seats.length) {
      final to = craft + seats[parts.length];
      _picture(
        c,
        CardPictures.part(now.kind),
        Offset.lerp(to + Offset(to.dx.sign * 40, -50), to, fly)!,
        paint: slam ? _white : null,
      );
      if (t > .36) _strokes(c, to, t);
    }
    if (now is FuseCard && t > .28) {
      _strokes(c, craft + const Offset(0, 14), t);
      _strokes(c, craft + const Offset(0, 14), t + .12);
    }
    final over = switch (now) {
      HabitCard(:final habit) => CardPictures.habit(habit),
      SnackCard() => CardPictures.snack,
      _ => null,
    };
    if (over != null) {
      final at = craft + const Offset(0, 16);
      _picture(c, over, Offset.lerp(at - const Offset(60, 26), at, fly)!);
      if (t > .28) _strokes(c, at, t);
    }
    if (take.value > .8) {
      _strokes(c, craft, .3 + (take.value - .8) * 1.5);
    }
    if (take.value > .55 && now is FuseCard) {
      final flash = (1 - (take.value - .55) / .45).clamp(0.0, 1.0);
      _cell(c, 0, 0, 135, rows, Kraft.white.withValues(alpha: flash));
    }
    c.restore();
  }

  void _part(Canvas c, RunPart p, Offset at, {bool white = false}) {
    if (p.merged) {
      _picture(c, CardPictures.part(p.effect), at + const Offset(6, 3));
    }
    _picture(
      c,
      CardPictures.part(p.travel),
      p.merged ? at - const Offset(5, 2) : at,
      paint: white ? _white : null,
    );
    if (p.merged) return;
    for (var i = 0; i < RunPart.slots; i++) {
      final x = at.dx - 6 + i * 7, y = at.dy + 11;
      _cell(c, x, y, 6, 5, Kraft.dark);
      _cell(
        c,
        x + 1,
        y + 1,
        4,
        3,
        i < p.mods.length ? Kraft.cheeseLit : Kraft.soft,
      );
    }
  }

  /// Three strokes on both sides of where something slammed on.
  void _strokes(Canvas c, Offset at, double t) {
    final far = ((t - .3) * 40).floorToDouble();
    if (far < 0 || far > 12) return;
    for (final side in const [-1.0, 1.0]) {
      for (final (ox, oy) in const [(0.0, -7.0), (3.0, 0.0), (0.0, 7.0)]) {
        for (var i = 0; i < 4; i++) {
          _cell(
            c,
            at.dx + side * (12 + far + ox + i),
            at.dy + oy + oy.sign * i,
            2,
            2,
            i < 3 ? Kraft.cheeseLit : Kraft.white,
          );
        }
      }
    }
  }

  /// A short show of how a part shoots.
  void _sample(Canvas c, RunKind kind, Offset at, double t) {
    void dot(Offset p, double r, Color color) {
      _cell(c, p.dx - r - 1, p.dy - r, r * 2 + 2, r * 2, Kraft.dark);
      _cell(c, p.dx - r, p.dy - r - 1, r * 2, r * 2 + 2, Kraft.dark);
      _cell(c, p.dx - r, p.dy - r, r * 2, r * 2, color);
    }

    final nose = at + const Offset(0, -26);
    switch (kind) {
      case RunKind.vulcan:
        for (var i = -1; i <= 1; i++) {
          for (var n = 0; n < 3; n++) {
            final f = (t * 2 + n / 3) % 1;
            dot(nose + Offset(i * (6 + f * 26), -f * 60), 1.5, Kraft.cheeseLit);
          }
        }
      case RunKind.fish:
        for (final s in const [-1.0, 1.0]) {
          final a = t * math.pi;
          _picture(
            c,
            CardPictures.part(kind),
            at + Offset(s * (30 + math.sin(a) * 26), 10 - t * 80),
          );
        }
      case RunKind.mortar:
        final f = (t * 1.4) % 1;
        final to = at + Offset(44, -30);
        dot(
          Offset.lerp(at, to, f)! - Offset(0, math.sin(f * math.pi) * 40),
          3,
          Kraft.cheese,
        );
      case RunKind.paw:
        for (var i = 0; i < 2; i++) {
          final a = t * math.pi * 3 + i * math.pi;
          _picture(
            c,
            CardPictures.part(kind),
            at + Offset(math.cos(a) * 52, math.sin(a) * 30),
          );
        }
      case RunKind.yarn || RunKind.ball:
        final x = (t * 3) % 2;
        _picture(
          c,
          CardPictures.part(kind),
          nose + Offset((x < 1 ? x : 2 - x) * 90 - 45, -t * 40 + 10),
        );
      case RunKind.laser:
        if (t < .8) {
          _cell(c, nose.dx - 2, 0, 4, nose.dy, Kraft.tomato);
          _cell(c, nose.dx - 1, 0, 2, nose.dy, Kraft.white);
        }
      case RunKind.crescent:
        _picture(
          c,
          CardPictures.part(kind),
          nose - Offset(0, math.sin(t * math.pi) * 50),
        );
      case RunKind.zap:
        if ((t * 10).floor().isEven) {
          var from = nose;
          for (final p in const [
            Offset(-26, -10),
            Offset(4, -22),
            Offset(34, -12),
            Offset(52, -30),
          ]) {
            final to = nose + p;
            for (var i = 0; i <= 14; i++) {
              final q = Offset.lerp(from, to, i / 14)!;
              _cell(c, q.dx - 1, q.dy - 1, 3, 3, Kraft.cheeseLit);
            }
            from = to;
          }
        }
    }
  }

  @override
  bool shouldRepaint(_CraftPainter old) => true;
}
