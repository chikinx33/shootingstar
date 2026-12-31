import 'dart:async';

import 'package:flutter/material.dart';

import '../art/alley_art.dart';
import '../art/dot_screen.dart';
import '../art/raster_assets.dart';
import '../art/round_art.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/contest.dart';
import '../data/profile.dart';
import '../data/round_book.dart';
import '../game/engine.dart' show GiantFight;
import '../l10n/app_language.dart';
import 'account_screen.dart';
import 'audio_feedback.dart';
import 'cat_pictures.dart';
import 'game_slots.dart';
import 'game_theme.dart';
import 'card_box.dart' show CardPictures;
import 'kraft.dart';
import 'round_words.dart';
import 'snack_truck.dart' show SceneSheet;

/// Where a round everybody flies is entered (docs/UI_DESIGN_SYSTEM.md,
/// '새벽 세 시'): a place, the list of names held up in it, and below the next
/// thing to be won with the one big button.
class RoundScreen extends StatefulWidget {
  const RoundScreen({
    super.key,
    required this.profile,
    required this.onFly,
    this.giant = false,
    this.contest,
  });
  final Profile profile;

  /// The washing machine's weekend instead of the small hours.
  final bool giant;

  /// Flies the round and comes back when it is over.
  final Future<void> Function() onFly;

  /// Set only by tests and pictures.
  final Contest? contest;

  static const sheet = 152.0;

  @override
  State<RoundScreen> createState() => _RoundScreenState();
}

class _RoundScreenState extends State<RoundScreen> {
  Profile get p => widget.profile;
  RoundBook get book => widget.giant ? p.giant : p.hours;
  late final RoundWords _words = RoundWords(widget.giant ? 'giant' : 'hours');
  late final Contest _contest = widget.contest ?? Contest(p.online);
  final _beat = ValueNotifier(0);
  Timer? _clock;
  bool _away = false;

  @override
  void initState() {
    super.initState();
    p.page(book);
    unawaited(_contest.ask(book));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run =
        ShipSpriteArt.liveMotion(context) &&
        !p.reducedEffects &&
        TickerMode.valuesOf(context).enabled;
    if (run && _clock == null) {
      _clock = Timer.periodic(
        const Duration(milliseconds: 160),
        (_) => _beat.value++,
      );
    } else if (!run) {
      _clock?.cancel();
      _clock = null;
    }
    unawaited(RoundArt.load());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _beat.dispose();
    if (widget.contest == null) _contest.dispose();
    super.dispose();
  }

  Future<void> _fly() async {
    if (_away) return;
    _away = true;
    await widget.onFly();
    _away = false;
    if (!mounted) return;
    setState(() => p.page(book));
    unawaited(_contest.ask(book));
  }

  Future<void> _account() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => AccountScreen(profile: p)),
    );
    if (mounted) unawaited(_contest.ask(book));
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: Kraft.dark,
      body: LayoutBuilder(
        builder: (context, box) {
          final foot = RoundScreen.sheet + safe.bottom;
          return Stack(
            key: const Key('round-screen'),
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: box.maxHeight - foot + 4 * Dots.cell,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _RoomPainter(
                      _beat,
                      p.selectedShip.clamp(0, 2),
                      widget.giant,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: foot + 2 * Dots.cell,
                child: Center(
                  heightFactor: 1,
                  child: SizedBox(
                    width: 119 * Dots.cell,
                    height: RoundPaper.high,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_contest, p]),
                      builder: (context, _) => RoundPaper(
                        book: book,
                        contest: _contest,
                        onAccount: _account,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: foot,
                child: SceneSheet(child: _next()),
              ),
              if (widget.giant)
                Positioned(
                  right: 8,
                  top: safe.top + 8,
                  child: _GivenPart(RoundBook.seedOf(book.round)),
                ),
              Positioned(
                left: 4,
                top: safe.top + 4,
                child: IconButton(
                  key: const Key('round-back'),
                  tooltip: tr('뒤로'),
                  onPressed: audible(
                    () => Navigator.maybePop(context),
                    cue: 'back',
                  ),
                  icon: RasterIcon(
                    Icons.arrow_back,
                    size: 32,
                    color: widget.giant ? Kraft.dark : Kraft.tape,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The nearest prize still to be won this week, and off.
  Widget _next() {
    final prize = book.next;
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: prize == null
              ? Center(
                  child: Text(
                    tr('선물은 다 받았다냥!'),
                    textAlign: TextAlign.center,
                    style: GameType.style(GameType.body, color: Kraft.soft),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        _words.until(prize.goal),
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: GameType.style(GameType.body, color: Kraft.ink),
                      ),
                    ),
                    const SizedBox(width: 12),
                    GameRewardSlot(GameReward.of(prize.gift).first, size: 45),
                  ],
                ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 72,
          child: CheeseButton(
            key: const Key('round-fly'),
            label: _words.go,
            onPressed: audible(_fly, cue: 'confirm'),
          ),
        ),
      ],
    );
  }
}

/// The names of the week, on a sheet of paper.
class RoundPaper extends StatelessWidget {
  const RoundPaper({
    super.key,
    required this.book,
    required this.contest,
    required this.onAccount,
  });
  final RoundBook book;
  final Contest contest;
  final VoidCallback onAccount;

  RoundWords get _words => RoundWords.of(book);

  static const line = 24.0, high = 28 + line * 6 + 28;

  @override
  Widget build(BuildContext context) {
    final table = contest.table;
    // the server gives a guest no place
    final guest = !contest.signedIn && (table?.place ?? 0) == 0;
    final empty = table == null || table.rows.isEmpty;
    return KraftBox(
      face: Kraft.tape,
      shade: Kraft.face,
      ribs: false,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 28, child: _text(_words.table, color: Kraft.soft)),
          Expanded(child: empty ? _own(guest) : _table(table, guest)),
        ],
      ),
    );
  }

  static Widget _text(
    String text, {
    Color color = Kraft.ink,
    double size = GameType.body,
    int lines = 1,
    bool name = false,
  }) => Text(
    // a player's name is nobody's to translate
    name ? text : tr(text),
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: GameType.style(size, color: color),
  );

  /// Nobody else to show: one's own best, and why.
  Widget _own(bool guest) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _text(
        book.best > 0 ? _words.score(book.best) : _words.hail,
        size: GameType.title,
      ),
      if (book.record > book.best) ...[
        const SizedBox(height: 4),
        _text(_words.record(book.record), color: Kraft.soft),
      ],
      const SizedBox(height: 8),
      if (guest)
        KraftButton(
          key: const Key('round-account'),
          label: '이름 걸기',
          onPressed: audible(onAccount),
        )
      else
        _text(
          contest.failed
              ? '순위가 안 보인다냥.\n기록은 남아 있다냥!'
              : contest.asking
              ? '순위를 읽는 중이다냥'
              : '첫 줄이 비었다냥!',
          color: Kraft.soft,
          lines: 2,
        ),
    ],
  );

  /// The first five, and one's own line under them if it is farther down.
  /// A guest sees the first three and the way in.
  Widget _table(ContestTable table, bool guest) {
    final own = table.place > 5
        ? ContestRow(tr('나'), book.best, book.hull, me: true)
        : null;
    return Column(
      key: const Key('round-table'),
      children: [
        for (final (i, r) in table.rows.take(guest ? 3 : 5).indexed)
          _row(i + 1, r),
        if (guest) ...[
          const Spacer(),
          KraftButton(
            key: const Key('round-account'),
            label: '이름 걸기',
            onPressed: audible(onAccount),
          ),
        ],
        if (own != null) _row(table.place, own),
      ],
    );
  }

  Widget _row(int place, ContestRow r) => SizedBox(
    height: line,
    child: ColoredBox(
      color: r.me ? Kraft.cheeseLit : Kraft.tape,
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: _text(
              '$place',
              color: place <= 3 ? Kraft.tomato : Kraft.soft,
            ),
          ),
          Expanded(child: _text(r.name, name: true)),
          SizedBox(
            width: _words.giant ? 80 : 56,
            child: _text(RoundWords.number(r.score), name: true),
          ),
        ],
      ),
    ),
  );
}

/// The part everybody starts with this weekend.
class _GivenPart extends StatelessWidget {
  const _GivenPart(this.round);
  final int round;

  @override
  Widget build(BuildContext context) {
    final kind = GiantFight.partOf(round).kind;
    return KraftBox(
      face: Kraft.tape,
      shade: Kraft.face,
      ribs: false,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            CardPictures.asset(CardPictures.part(kind)),
            scale: 1 / Dots.cell,
            filterQuality: FilterQuality.none,
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RoundPaper._text('이번 주말 부품', color: Kraft.soft),
              RoundPaper._text(kind.title),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.beat, this.hull, this.giant)
    : super(repaint: Listenable.merge([beat, TownArt.revision]));
  final ValueNotifier<int> beat;
  final int hull;
  final bool giant;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / Dots.cell, h = size.height / Dots.cell - 4;
    final left = ((w - 135) / 2).roundToDouble();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(Dots.cell);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h + 4), Paint()..color = Kraft.dark);
    AlleyArt.back(
      canvas,
      giant ? RoundArt.laundromat : RoundArt.room,
      w,
      h.floorToDouble() + 4,
    );
    // the paper's top edge: the cat looks over it
    final edge = (h - 2 - RoundPaper.high / Dots.cell).floorToDouble();
    if (giant) {
      final t = beat.value ~/ 2 % 2;
      RoundArt.prop(canvas, 'washer-$t', left + 19, edge - 80);
    } else {
      final swing = const [0, 0, 1, 2, 2, 1][beat.value ~/ 2 % 6];
      RoundArt.prop(canvas, 'tail-$swing', left + 54, edge - 43);
      RoundArt.prop(canvas, 'clock', left + 44, edge - 87);
    }
    final cat = TownArt.picture(CatPictures.townName(hull));
    if (cat != null) {
      final breath = beat.value % 10 < 4 ? 1.0 : 0.0;
      canvas.drawImage(
        cat,
        Offset(left + (giant ? 5 : 46), edge - 27 + breath),
        RoundArt.sharp,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RoomPainter old) => old.hull != hull;
}
