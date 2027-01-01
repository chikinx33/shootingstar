import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/raster_assets.dart';
import '../art/game_icons.dart';
import '../art/town_art.dart';
import '../data/content_catalog.dart';
import '../data/day_favors.dart';
import '../data/fleet_journal.dart' show FleetReward;
import '../data/profile.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import 'audio_feedback.dart';
import 'game_motion.dart';
import 'game_theme.dart';
import 'kraft.dart';
import 'part_tile.dart';
import 'reward_popup.dart';

/// The lobby's board and mailbox, each one sheet of cardboard and nothing
/// behind it (docs/REBUILD_DESIGN.md, chapter 12).
Future<void> showFavors(
  BuildContext context,
  Profile p, {
  required VoidCallback onFly,
  required VoidCallback onHangar,
}) {
  // a board left up overnight must not show yesterday's notes
  if (p.refreshContentClock(DateTime.now())) p.contentChanged();
  return showDialog<void>(
    context: context,
    builder: (_) => FavorBoard(profile: p, onFly: onFly, onHangar: onHangar),
  );
}

Future<void> showMailbox(BuildContext context, Profile p) => showDialog<void>(
  context: context,
  builder: (_) => Mailbox(profile: p),
);

Text _word(String text, {Color color = Kraft.ink, int lines = 1}) => Text(
  text,
  maxLines: lines,
  overflow: TextOverflow.ellipsis,
  textAlign: TextAlign.center,
  style: GameType.style(GameType.body, color: color),
);

/// What lies in an envelope or on the board: pictures with their numbers.
class GiftRow extends StatelessWidget {
  const GiftRow(this.gift, {super.key, this.color = Kraft.ink});
  final FleetReward gift;
  final Color color;

  static List<(String, String, int)> of(FleetReward r) => [
    if (r.credits > 0) (GameIcons.churu, '츄르', r.credits),
    if (r.plans > 0) (GameIcons.stardust, '별가루', r.plans),
    if (r.gearKeys > 0) (GameIcons.gearTicket, '상자 열쇠', r.gearKeys),
  ];

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (image, name, n)) in of(gift).indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Semantics(
            label: '${tr(name)} $n',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  image,
                  width: 26,
                  height: 26,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
                const SizedBox(width: 2),
                _word('$n', color: color),
              ],
            ),
          ),
        ],
        for (final (i, (piece, n)) in gift.pieces.indexed) ...[
          if (i > 0 || of(gift).isNotEmpty) const SizedBox(width: 8),
          Semantics(
            label: '${PartChip.nameOf(piece)} $n',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PartChip(piece, n),
                const SizedBox(width: 4),
                _word(PartChip.nameOf(piece), color: color),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// 오늘의 부탁.
class FavorBoard extends StatefulWidget {
  const FavorBoard({
    super.key,
    required this.profile,
    required this.onFly,
    required this.onHangar,
  });
  final Profile profile;

  /// Off to guard the house the lobby stands at.
  final VoidCallback onFly;

  /// Where boxes are opened and parts merged.
  final VoidCallback onHangar;

  @override
  State<FavorBoard> createState() => _FavorBoardState();
}

class _FavorBoardState extends State<FavorBoard> {
  Profile get p => widget.profile;

  /// Paid while the board is up: their stamps come down.
  final _fresh = <int>{};

  void _take() {
    final before = RewardSnapshot(p), b = p.favors;
    _fresh.addAll([
      for (var i = 0; i < 3; i++)
        if (b.ready(i)) i,
    ]);
    if (!p.takeFavors()) return;
    HapticFeedback.mediumImpact();
    AudioDirector.current?.play('reward');
    RewardFlights.show(context, before.earned(p));
  }

  /// Where the favours still open are done: the sky first.
  (String, VoidCallback?) get _way {
    final b = p.favors;
    final open = [
      for (var i = 0; i < b.today.length; i++)
        if (!b.paid[i]) b.today[i],
    ];
    if (open.any((f) => !f.home)) return ('지키러 가기', widget.onFly);
    // the courier waits right behind the board
    if (open.contains(Favor.turf)) return ('알았다냥', null);
    return ('격납고로', widget.onHangar);
  }

  void _go() {
    final way = _way.$2;
    Navigator.pop(context);
    way?.call();
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) {
        final b = p.favors, ready = b.waiting > 0;
        return KraftSheet(
          title: '오늘의 부탁',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < b.today.length; i++) ...[
                _note(i),
                const SizedBox(height: 8),
              ],
              SizedBox(
                height: 40,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _word(tr('셋 다 하면')),
                    const SizedBox(width: 12),
                    Opacity(
                      opacity: b.complete ? .45 : 1,
                      child: const GiftRow(DayFavors.all),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 80,
                width: double.infinity,
                child: CheeseButton(
                  key: const Key('favor-action'),
                  label: ready
                      ? '받기'
                      : b.complete
                      ? '내일 또 보자냥'
                      : _way.$1,
                  onPressed: ready
                      ? audible(_take, cue: 'confirm')
                      : b.complete
                      ? null
                      : audible(_go),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _note(int i) {
    final b = p.favors, what = b.today[i], paid = b.paid[i];
    final ready = b.ready(i);
    return Semantics(
      label: message('{0} {1}/{2}', [
        tr(what.line).replaceAll('\n', ' '),
        b.done[i],
        what.target,
      ]),
      excludeSemantics: true,
      child: KraftBox(
        key: ValueKey('favor-$i'),
        face: ready ? Kraft.cheeseLit : Kraft.tape,
        shade: ready ? Kraft.cheese : Kraft.face,
        ribs: false,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              SizedBox(width: 64, child: Center(child: _picture(what))),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: _word(tr(what.line), lines: 2)),
                    if (what.target > 1 && !paid && !ready) ...[
                      const SizedBox(height: 4),
                      _Meter(b.done[i], what.target),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 64,
                child: Center(
                  child: paid
                      ? PopIn(
                          key: ValueKey('favor-stamp-$i-${_fresh.contains(i)}'),
                          child: const TownPicture(
                            'stamp-1',
                            cells: Size(23, 22),
                          ),
                        )
                      : const GiftRow(DayFavors.each),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _picture(Favor f) {
    final (name, w, h) = switch (f) {
      Favor.win => ('nav-town', 24.0, 20.0),
      Favor.things => ('teddy', 17.0, 17.0),
      Favor.whole => ('star-1', 13.0, 13.0),
      Favor.chase => ('note-0', 19.0, 18.0),
      Favor.boss => ('note-1', 19.0, 18.0),
      Favor.pounce => ('stamp-1', 23.0, 22.0),
      Favor.yarn => ('note-2', 19.0, 18.0),
      Favor.night => ('note-3', 19.0, 18.0),
      Favor.box => ('note-4', 19.0, 18.0),
      Favor.merge => ('note-5', 19.0, 18.0),
      Favor.turf => ('courier-0', 23.0, 18.0),
    };
    return TownPicture(name, cells: Size(w, h));
  }
}

/// How far a favour has got.
class _Meter extends StatelessWidget {
  const _Meter(this.have, this.need);
  final int have, need;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 20,
    child: Row(
      children: [
        Expanded(child: KraftGauge(math.min(have, need), need, height: 7)),
        const SizedBox(width: 6),
        _word('${math.min(have, need)}/$need', color: Kraft.soft),
      ],
    ),
  );
}

/// 우편함: letters from the cats of the guarded houses, and what the game
/// itself sends.
class Mailbox extends StatefulWidget {
  const Mailbox({super.key, required this.profile});
  final Profile profile;

  @override
  State<Mailbox> createState() => _MailboxState();
}

class _MailboxState extends State<Mailbox> {
  static const _onPage = 3;
  Profile get p => widget.profile;
  int _page = 0;

  void _open(Iterable<RewardMail> letters) {
    final before = RewardSnapshot(p);
    if (!p.openMail([for (final m in letters) m.id])) return;
    HapticFeedback.mediumImpact();
    AudioDirector.current?.play('reward');
    RewardFlights.show(context, before.earned(p));
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) {
        final all = p.letters.toList();
        final pages = math.max(1, (all.length / _onPage).ceil());
        final page = math.min(_page, pages - 1);
        return KraftSheet(
          title: '우편함',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (all.isEmpty) ...[
                const SizedBox(height: 12),
                const TownPicture('mailbox-0', cells: Size(25, 32)),
                const SizedBox(height: 12),
                _word(tr('집을 지키면 편지가 온다냥')),
                const SizedBox(height: 16),
              ] else ...[
                for (final m in all.skip(page * _onPage).take(_onPage)) ...[
                  _letter(m),
                  const SizedBox(height: 8),
                ],
                if (pages > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _turn(Icons.chevron_left, '이전', page, page - 1, pages),
                      SizedBox(width: 72, child: _word('${page + 1}/$pages')),
                      _turn(Icons.chevron_right, '다음', page, page + 1, pages),
                    ],
                  ),
                SizedBox(
                  height: 80,
                  width: double.infinity,
                  child: CheeseButton(
                    key: const Key('mail-all'),
                    label: '몽땅 받기',
                    onPressed: audible(() => _open(all), cue: 'confirm'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _turn(IconData icon, String label, int page, int to, int pages) =>
      IconButton(
        tooltip: tr(label),
        onPressed: to < 0 || to >= pages
            ? null
            : audible(() => setState(() => _page = to)),
        icon: RasterIcon(
          icon,
          size: 26,
          color: to < 0 || to >= pages ? Kraft.rib : Kraft.ink,
        ),
      );

  Widget _letter(RewardMail m) => Semantics(
    button: true,
    label: [
      tr(m.title),
      if (m.line.isNotEmpty) tr(m.line).replaceAll('\n', ' '),
      for (final (_, name, n) in GiftRow.of(m.gift)) '${tr(name)} $n',
    ].join('. '),
    excludeSemantics: true,
    onTap: audible(() => _open([m])),
    child: GestureDetector(
      key: ValueKey('mail-${m.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: audible(() => _open([m])),
      child: KraftBox(
        face: Kraft.tape,
        shade: Kraft.face,
        ribs: false,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (m.line.isNotEmpty) ...[
                _word(tr(m.line), lines: 2),
                const SizedBox(height: 2),
              ],
              Row(
                children: [
                  Expanded(child: _word(tr(m.title), color: Kraft.soft)),
                  const SizedBox(width: 8),
                  Flexible(child: GiftRow(m.gift)),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
