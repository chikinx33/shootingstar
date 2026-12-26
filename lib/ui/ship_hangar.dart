import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/dot_screen.dart';
import '../art/game_icons.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/cat_memories.dart';
import '../data/content.dart';
import '../data/profile.dart';
import '../game/engine.dart' show CatWay;
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'arcade_home_widgets.dart' show CurrencyArt;
import 'audio_feedback.dart';
import 'cat_pictures.dart';
import 'flight_history_screen.dart';
import 'game_decor.dart' show GameAppBar;
import 'game_theme.dart';
import 'kraft.dart';
import 'pounce_demo.dart';
import 'supporter_screen.dart';

/// 고양이 고르기: what this cat's pounce does is played over and over, its
/// five paw prints lie below, and the three cats sit at the foot. A cat's
/// memories, one for every house it guarded, become prints here.
class ShipHangar extends StatefulWidget {
  const ShipHangar({super.key, required this.profile});
  final Profile profile;

  @override
  State<ShipHangar> createState() => _ShipHangarState();
}

class _ShipHangarState extends State<ShipHangar>
    with SingleTickerProviderStateMixin {
  Profile get p => widget.profile;
  late int _cat = p.selectedShip.clamp(0, ships.length - 1);

  /// The print the line below tells about, if not the next one.
  int? _asked;

  late final _stamp = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..addListener(_knock);
  bool _knocked = true;

  @override
  void dispose() {
    _stamp.dispose();
    super.dispose();
  }

  /// The print itself is given when the paw comes down.
  void _knock() {
    if (_knocked || _stamp.value < PrintRow.hit) return;
    _knocked = true;
    if (!p.stampCat(_cat)) return;
    HapticFeedback.heavyImpact();
    AudioDirector.current?.play('upgrade');
  }

  void _press() {
    final live = ShipSpriteArt.liveMotion(context) && !p.reducedEffects;
    if (_stamp.isAnimating || !p.memories.ready(_cat)) return;
    setState(() => _asked = p.memories.printsOf(_cat));
    if (!live) {
      p.stampCat(_cat);
      return;
    }
    _knocked = false;
    AudioDirector.current?.play('pick');
    _stamp.forward(from: 0);
  }

  void _look(int cat) {
    if (_stamp.isAnimating) return;
    setState(() {
      _cat = cat;
      _asked = null;
    });
    _stamp.value = 0;
  }

  void _take() {
    if (!p.unlockedShips.contains(_cat)) {
      if (!p.unlockShip(_cat)) return;
      AudioDirector.current?.play('purchase');
    }
    p.selectShip(_cat);
  }

  Text _word(
    String text, {
    double size = GameType.body,
    Color color = Kraft.ink,
    Key? key,
  }) => Text(
    text,
    key: key,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: GameType.style(size, color: color),
  );

  static String name(int cat) => tr(ships[cat].name).split(' · ').first;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
      appBar: GameAppBar(
        title: Text(tr('고양이 고르기'), textAlign: TextAlign.center),
        actions: [
          PopupMenuButton<String>(
            tooltip: tr('더 보기'),
            onOpened: audible(() {}),
            onCanceled: audible(() {}, cue: 'back'),
            onSelected: audibleChange((value) {
              final page = switch (value) {
                '출격 기록' => FlightHistoryScreen(profile: p),
                _ => SupporterScreen(profile: p),
              };
              Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => page),
              );
            }),
            itemBuilder: (_) => [
              for (final item in ['출격 기록', '후원 외형'])
                PopupMenuItem(
                  value: item,
                  child: Text(tr(item), textAlign: TextAlign.center),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AnimatedBuilder(
          animation: p,
          builder: (context, _) => ColoredBox(
            color: p.nightSortie ? GameTown.nightRoof : GameTown.dayRoof,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final small = box.maxHeight < 590;
                      return Column(
                        children: [
                          PounceDemo(
                            key: ValueKey('ship-pounce-$_cat'),
                            ship: _cat,
                          ),
                          const SizedBox(height: 8),
                          Expanded(child: _page()),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (var i = 0; i < ships.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(child: _tile(i, small ? 72 : 96)),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(height: small ? 72 : 80, child: _decision()),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The cat's page: its pounce, its prints and the way to the next one.
  Widget _page() {
    final way = CatWay.of(_cat), book = p.memories;
    final done = book.printsOf(_cat);
    final asked = _asked ?? math.min(done, CatMemories.top - 1);
    return KraftBox(
      tape: true,
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _word(tr(way.title), size: GameType.title),
            _word(tr(way.line)),
            PrintRow(
              key: const Key('cat-prints'),
              prints: done,
              ready: book.ready(_cat),
              asked: asked,
              play: _stamp,
              stamped: _knocked && _stamp.value > 0 ? done - 1 : done,
              onAsk: (i) => setState(() => _asked = i),
              labels: [
                for (final print in PawPrint.values) tr(print.lineOf(_cat)),
              ],
            ),
            _word(
              tr(PawPrint.values[asked].lineOf(_cat)),
              key: const Key('cat-print-line'),
              color: asked < done ? Kraft.good : Kraft.soft,
            ),
            SizedBox(height: 48, child: _toNext(book)),
          ],
        ),
      ),
    );
  }

  Widget _toNext(CatMemories book) {
    final need = book.need(_cat), have = book.piecesOf(_cat);
    if (need == 0) {
      return Center(child: _word(tr('추억이 가득하다냥!'), color: Kraft.good));
    }
    if (book.ready(_cat)) {
      return SizedBox(
        width: 240,
        child: KraftButton(
          key: ValueKey('cat-stamp-$_cat'),
          label: '발도장 찍기',
          face: Kraft.cheeseLit,
          onPressed: audible(_press),
        ),
      );
    }
    return Semantics(
      label: message('추억 조각 {0}/{1}', [have, need]),
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            GameIcons.memories[_cat],
            width: 40,
            height: 40,
            filterQuality: FilterQuality.medium,
          ),
          const SizedBox(width: 8),
          CustomPaint(
            size: Size(Dots.snapCell(168), 9 * Dots.cell),
            painter: _GaugePainter(have, need),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 56, child: _word('$have/$need')),
        ],
      ),
    );
  }

  Widget _tile(int i, double height) {
    final owned = p.unlockedShips.contains(i), picked = i == _cat;
    final with_ = i == p.selectedShip;
    void tap() => _look(i);
    return Semantics(
      button: true,
      selected: picked,
      label: [
        tr(ships[i].name),
        if (with_) tr('함께 나는 중'),
        if (!owned) '${tr('츄르')} ${ships[i].unlockCost}',
      ].join(' · '),
      excludeSemantics: true,
      onTap: audible(tap),
      child: GestureDetector(
        key: ValueKey('ship-slot-$i'),
        behavior: HitTestBehavior.opaque,
        onTap: audible(tap, cue: 'select'),
        child: KraftBox(
          face: picked ? Kraft.tape : Kraft.face,
          shade: picked ? Kraft.face : Kraft.shade,
          ribs: false,
          child: SizedBox(
            height: height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: height < 90 ? 0 : 6,
                  child: Image.asset(
                    CatPictures.faces[i],
                    width: height < 90 ? 52 : 60,
                    height: height < 90 ? 52 : 60,
                    filterQuality: FilterQuality.medium,
                    // a cat still to be brought home is only half there
                    color: owned ? null : Kraft.face.withValues(alpha: .6),
                    colorBlendMode: BlendMode.srcATop,
                  ),
                ),
                Positioned(bottom: height < 90 ? 2 : 8, child: _word(name(i))),
                if (p.memories.ready(i) && owned)
                  const Positioned(
                    right: 4,
                    top: 4,
                    child: TownPicture('star-1', cells: Size(13, 13)),
                  ),
                if (with_)
                  const Positioned(
                    left: 4,
                    top: 4,
                    child: TownPicture('life-1', cells: Size(11, 10)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _decision() {
    final owned = p.unlockedShips.contains(_cat), cost = ships[_cat].unlockCost;
    final with_ = _cat == p.selectedShip, enough = p.credits >= cost;
    return CheeseButton(
      key: ValueKey('ship-select-$_cat'),
      label: with_
          ? '함께 나는 중'
          : owned
          ? '같이 가자냥'
          : '데려오기',
      price: [if (!owned) (CurrencyArt.churu, '츄르', cost, enough)],
      onPressed: with_ || !owned && !enough
          ? null
          : audible(_take, cue: 'equip'),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.have, this.need);
  final int have, need;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width / Dots.cell, h = size.height / Dots.cell;
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
    cell(1, 0, w - 2, h, Kraft.dark);
    cell(0, 1, w, h - 2, Kraft.dark);
    cell(1, 1, w - 2, h - 2, Kraft.rib);
    final full = ((w - 2) * have / need).floorToDouble();
    if (full > 0) {
      cell(1, 1, full, h - 2, Kraft.cheese);
      cell(1, 2, full, 1, Kraft.cheeseLit);
      cell(1, h - 2, full, 1, Kraft.cheeseDim);
    }
    // one notch for every memory while they can be told apart
    if (need <= 12) {
      for (var i = 1; i < need; i++) {
        cell(1 + ((w - 2) * i / need).floorToDouble(), 1, 1, h - 2, Kraft.lip);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.have != have || old.need != need;
}

/// The five prints side by side. While [play] runs, memories gather over the
/// next place and a big paw comes down on it.
class PrintRow extends StatelessWidget {
  const PrintRow({
    super.key,
    required this.prints,
    required this.ready,
    required this.asked,
    required this.play,
    required this.stamped,
    required this.onAsk,
    required this.labels,
  });
  final int prints, asked;
  final bool ready;
  final Animation<double> play;

  /// Which place the paw comes down on.
  final int stamped;
  final ValueChanged<int> onAsk;
  final List<String> labels;

  /// When it comes down.
  static const hit = .5;
  static const cells = Size(23, 22);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 5 * cells.width * Dots.cell + 4,
    height: 26 * Dots.cell,
    child: CustomPaint(
      foregroundPainter: _PrintPainter(this),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i < prints,
                label: labels[i],
                onTap: audible(() => onAsk(i)),
                child: GestureDetector(
                  key: ValueKey('cat-print-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: audible(() => onAsk(i), cue: 'select'),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _PrintPainter extends CustomPainter {
  _PrintPainter(this.row)
    : super(repaint: Listenable.merge([row.play, TownArt.revision]));
  final PrintRow row;

  static final _sharp = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  void _put(Canvas c, String name, Offset at, {double k = 1, Paint? paint}) {
    final from = TownArt.prop(name), sheet = TownArt.picture('props');
    if (from == null || sheet == null) return;
    final w = from.width * k, h = from.height * k;
    c.drawImageRect(
      sheet,
      from,
      Rect.fromLTWH(
        (at.dx - w / 2).roundToDouble(),
        (at.dy - h / 2).roundToDouble(),
        w,
        h,
      ),
      paint ?? _sharp,
    );
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(Dots.cell);
    final wide = size.width / Dots.cell / 5;
    Offset spot(int i) => Offset(wide * (i + .5), 12);
    final t = row.play.value, busy = t > 0 && t < 1;
    for (var i = 0; i < 5; i++) {
      final fresh = busy && i == row.stamped;
      final kind = i < row.prints
          ? 1
          : i == row.prints && (row.ready || busy && t < PrintRow.hit)
          ? 2
          : 0;
      if (i == row.asked) _mark(c, spot(i), wide);
      if (fresh && t < PrintRow.hit) {
        _put(c, 'stamp-0', spot(i));
      } else {
        _put(c, 'stamp-$kind', spot(i));
      }
    }
    if (busy) _show(c, spot(row.stamped), t);
    c.restore();
  }

  /// Two little corners under the one that is spoken of.
  void _mark(Canvas c, Offset at, double wide) {
    final paint = Paint()
      ..isAntiAlias = false
      ..color = Kraft.lip;
    final x = at.dx.roundToDouble();
    c.drawRect(Rect.fromLTWH(x - 6, 25, 12, 1), paint);
    c.drawRect(Rect.fromLTWH(x - 4, 24, 8, 1), paint);
  }

  void _show(Canvas c, Offset at, double t) {
    final paint = Paint()..isAntiAlias = false;
    const come = .3, hit = PrintRow.hit;
    if (t < come) {
      // memories out of the gauge below, one after the other
      for (var i = 0; i < 4; i++) {
        final q = ((t - i * .045) / (come - .135)).clamp(0.0, 1.0);
        if (q <= 0 || q >= 1) continue;
        final from = Offset(20.0 + i * 6, 44);
        final way = Offset.lerp(from, at, q * q)!;
        final arc = math.sin(q * math.pi) * 14;
        final x = way.dx.roundToDouble(), y = (way.dy - arc).roundToDouble();
        // a little photograph, a face in it
        for (final (box, color) in [
          (Rect.fromLTWH(x - 5, y - 6, 10, 12), Kraft.dark),
          (Rect.fromLTWH(x - 4, y - 5, 8, 10), Kraft.white),
          (Rect.fromLTWH(x - 3, y - 4, 6, 6), GameTown.daySky),
          (Rect.fromLTWH(x - 2, y - 2, 4, 3), Kraft.cheese),
          (Rect.fromLTWH(x - 2, y - 3, 1, 1), Kraft.cheese),
          (Rect.fromLTWH(x + 1, y - 3, 1, 1), Kraft.cheese),
        ]) {
          c.drawRect(box, paint..color = color);
        }
      }
      return;
    }
    if (t < hit) {
      // the paw waits high up for a moment, then drops
      final q = (t - come) / (hit - come);
      final fall = q < .55 ? 0.0 : (q - .55) / .45;
      final up = 26 * (1 - fall * fall);
      final k = fall > .7 ? 1.0 : 2.0;
      paint.color = Kraft.hole;
      final s = 6 + 6 * fall;
      c.drawRect(
        Rect.fromLTWH(
          (at.dx - s).roundToDouble(),
          at.dy + 8,
          (s * 2).roundToDouble(),
          2,
        ),
        paint,
      );
      _put(c, 'stamp-2', at - Offset(0, up), k: k);
      return;
    }
    // down: a white flash of it, a ring of dust, sparks
    final age = (t - hit) / (1 - hit);
    if (age < .12) {
      _put(
        c,
        'stamp-1',
        at,
        k: 1,
        paint: Paint()
          ..filterQuality = FilterQuality.none
          ..isAntiAlias = false
          ..colorFilter = const ColorFilter.mode(Kraft.white, BlendMode.srcIn),
      );
    }
    if (age < .7) {
      final q = 1 - (1 - age / .7) * (1 - age / .7);
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6 + .2, far = 12 + q * (i.isEven ? 15 : 10);
        final s = age < .3 ? 3.0 : (age < .5 ? 2.0 : 1.0);
        paint.color = i.isEven ? Kraft.cheeseLit : Kraft.tape;
        c.drawRect(
          Rect.fromLTWH(
            (at.dx + math.cos(a) * far - s / 2).roundToDouble(),
            (at.dy + math.sin(a) * far * .8 - s / 2).roundToDouble(),
            s,
            s,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PrintPainter old) => true;
}
