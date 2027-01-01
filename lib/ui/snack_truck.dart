import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/alley_art.dart';
import '../art/dot_screen.dart';
import '../art/game_icons.dart';
import '../art/hangar_art.dart';
import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/fleet_journal.dart' show FleetReward;
import '../data/part_kit.dart';
import '../data/profile.dart';
import '../data/shop_ledger.dart';
import '../l10n/app_language.dart';
import '../services/audio_director.dart';
import '../services/ops.dart';
import 'audio_feedback.dart';
import 'favor_board.dart' show GiftRow;
import 'game_decor.dart' show GameAppBar;
import 'game_theme.dart';
import 'kraft.dart';
import 'part_box.dart';
import 'part_tile.dart';
import 'reward_popup.dart';
import 'supporter_screen.dart';

/// What the snack truck has: on its counter the box for what a cat earned and
/// today's two parts for churu, and in front of it what the store sells.
enum Ware {
  box('부품 상자', ''),
  fine('오늘의 부품', ''),
  rare('오늘의 부품', ''),
  starter('첫 출격 꾸러미', 'shop_v1/starter'),
  fund('수호 성장 기금', 'shop_v1/fund'),
  monthly('월간 간식 지원', 'shop_v1/monthly'),
  adPass('광고 패스 30일', 'shop_v1/adpass'),
  supporter('후원 외형', 'shop_v1/supporter'),
  ad('광고 보급 상자', 'shop_v1/ad');

  const Ware(this.title, this.picture);
  final String title, picture;

  bool get counter => index < 3;

  DayPart? get part => switch (this) {
    fine => DayPart.fine,
    rare => DayPart.rare,
    _ => null,
  };

  ShopItem? get item => switch (this) {
    starter => ShopItem.starter,
    fund => ShopItem.growthFund,
    monthly => ShopItem.monthly,
    adPass => ShopItem.adPass,
    supporter => ShopItem.supporter,
    _ => null,
  };
}

/// The shop (docs/UI_DESIGN_SYSTEM.md, '골목 상점'): a truck in the alley.
/// One thing is picked at a time; the sheet below says what is in it and the
/// cheese button does the one thing there is to do with it.
class SnackTruck extends StatefulWidget {
  const SnackTruck({super.key, required this.profile});
  final Profile profile;

  /// The sheet's height; the scene has all the rest. Short phones go without
  /// the last line of it, so that the truck keeps its roof.
  static const sheet = 190.0, roomy = 208.0;
  static double sheetOf(double height) =>
      (height - 120 * Dots.cell).clamp(sheet, roomy);

  @override
  State<SnackTruck> createState() => _SnackTruckState();
}

class _SnackTruckState extends State<SnackTruck> {
  Profile get p => widget.profile;
  Ware _ware = Ware.box;
  final _beat = ValueNotifier(0);
  Timer? _clock;
  bool _live = false;

  /// The world whose part of the growth fund is being looked at.
  int? _world;

  /// The beat until which the merchant is pleased.
  int _glad = 0;

  /// Set once the player asked the store for something: from then on the
  /// store's own words are shown, and what it brings flies in.
  bool _asked = false;
  RewardSnapshot? _before;
  late int _bought = p.shop.tokens.length;

  @override
  void initState() {
    super.initState();
    p.addListener(_delivered);
    Ops.instance.event('shop_open');
  }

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
    unawaited(HangarArt.load());
  }

  @override
  void dispose() {
    _clock?.cancel();
    p.removeListener(_delivered);
    _beat.dispose();
    super.dispose();
  }

  void _delivered() {
    if (p.shop.tokens.length <= _bought) return;
    _bought = p.shop.tokens.length;
    final before = _before;
    if (before == null || !mounted) return;
    _before = null;
    showTransactionFeedback(context, p, before);
    _please();
  }

  void _please() => _glad = _beat.value + 10;

  void _pick(Ware ware) => setState(() {
    _ware = ware;
    _world = null;
    _asked = false;
    if (ware == Ware.ad && p.commerce!.canWatch(AdOffer.supplyBox)) {
      Ops.instance.event('ad_offer', label: AdOffer.supplyBox.name);
    }
  });

  // ---------------------------------------------------------------- actions
  Future<void> _open(int times) async {
    final found = <KitPiece>[
      for (var i = 0; i < times; i++) ...p.openPartBox(),
    ];
    if (found.isEmpty) {
      AudioDirector.current?.play('error');
      return;
    }
    _please();
    await showPartBox(context, found, still: p.reducedEffects);
  }

  void _trade(DayPart part) {
    final before = RewardSnapshot(p);
    if (!p.buyDayPart(part)) {
      AudioDirector.current?.play('error');
      return;
    }
    HapticFeedback.lightImpact();
    AudioDirector.current?.play('purchase');
    RewardFlights.show(context, before.earned(p));
    _please();
  }

  Future<void> _buy(ShopItem item) async {
    _before = RewardSnapshot(p);
    setState(() => _asked = true);
    await p.commerce?.buy(item);
  }

  Future<void> _watch() async {
    final before = RewardSnapshot(p);
    setState(() => _asked = true);
    final ok = await p.commerce!.watch(AdOffer.supplyBox);
    if (!ok || !mounted) return;
    showTransactionFeedback(context, p, before);
    _please();
  }

  void _take(bool Function() claim) {
    _please();
    claimWithRewardPopup(context, p, claim);
  }

  bool _fund() {
    var any = false;
    for (var w = 0; w < 10; w++) {
      if (p.claimFund(w)) any = true;
    }
    return any;
  }

  // ------------------------------------------------------------- what it is
  /// The things for money lie here only while the store sells them (or still
  /// owes something); the web shows them all as a preview.
  List<Ware> get _stall => [
    for (final w in const [
      Ware.starter,
      Ware.fund,
      Ware.monthly,
      Ware.adPass,
      Ware.supporter,
    ])
      if (kIsWeb || (p.commerce?.onCounter(w.item!) ?? true)) w,
    if (p.commerce?.offerVisible(AdOffer.supplyBox) ?? false) Ware.ad,
  ];

  bool _calls(Ware w) => switch (w) {
    Ware.box => p.gearKeys > 0,
    Ware.fund => p.fundAttention > 0,
    Ware.monthly => p.monthlyReady,
    _ => false,
  };

  FleetReward? get _gift => switch (_ware) {
    Ware.fine ||
    Ware.rare => FleetReward(parts: {_ware.part!.on(p.dayKey).id: 1}),
    Ware.starter => starterReward,
    Ware.monthly =>
      p.shop.monthlyActive(DateTime.now())
          ? monthlyDailyReward
          : monthlyFirstReward,
    Ware.ad => supplyBoxReward,
    _ => null,
  };

  String get _line {
    final now = DateTime.now(), store = p.commerce;
    if (_asked && store != null && store.status.isNotEmpty) return store.status;
    return switch (_ware) {
      Ware.box => '',
      Ware.fine ||
      Ware.rare => message('오늘 {0}개 남았다냥!', [p.dayPartsLeft(_ware.part!)]),
      Ware.starter => '한 번만 파는 꾸러미다냥!',
      Ware.fund => _promise(_shown),
      Ware.monthly =>
        p.shop.monthlyActive(now)
            ? message('{0}일 남았다냥!', [p.shop.daysLeft(p.shop.monthlyUntil, now)])
            : message('사면 바로 준다냥!\n30일 동안 날마다 츄르 {0}도!', [
                monthlyDailyReward.credits,
              ]),
      Ware.adPass =>
        p.shop.adPassActive(now)
            ? message('{0}일 남았다냥!', [p.shop.daysLeft(p.shop.adPassUntil, now)])
            : '출격 보상이랑 목숨은\n광고 없이 바로 준다냥!',
      Ware.supporter => '기체에 별빛이 감돈다냥!\n세지지는 않는다냥.',
      Ware.ad => message('오늘 {0}번 볼 수 있다냥!', [p.shop.left(AdOffer.supplyBox)]),
    };
  }

  /// The world picked in the fund, or the next one it will pay for.
  int get _shown =>
      _world ??
      List.generate(
        10,
        (w) => w,
      ).firstWhere((w) => !p.shop.fundClaims.contains(w), orElse: () => 9);

  String _promise(int world) {
    final (piece, n) = fundRewards[world].pieces.single;
    return message('{0}번 동네를 지키면 {1} {2}개!', [
      world + 1,
      PartChip.nameOf(piece),
      n,
    ]);
  }

  /// What the cheese button says and does, with a price in churu if any.
  (String, int, VoidCallback?) get _deal {
    final store = p.commerce;
    switch (_ware) {
      case Ware.fine || Ware.rare:
        final part = _ware.part!;
        if (!p.developerMode && p.dayPartsLeft(part) <= 0) {
          return ('내일 또 오라냥', 0, null);
        }
        final can = p.developerMode || p.credits >= part.price;
        return ('바꾸기', part.price, can ? () => _trade(part) : null);
      case Ware.fund when p.shop.fundOwned:
        return p.fundAttention > 0
            ? ('챙기기', 0, () => _take(_fund))
            : ('동네를 지켜라냥', 0, null);
      case Ware.monthly when p.monthlyReady:
        return ('챙기기', 0, () => _take(p.claimMonthly));
      case Ware.starter when p.shop.starterGranted:
        return ('다 팔렸다냥', 0, null);
      case Ware.supporter:
        return (
          '구경하기',
          0,
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SupporterScreen(profile: p),
            ),
          ),
        );
      case Ware.ad:
        return ('광고 보기', 0, store!.canWatch(AdOffer.supplyBox) ? _watch : null);
      default:
        final item = _ware.item!;
        if (store?.platform.supported != true) {
          return ('앱에서 판다냥', 0, null);
        }
        final price = store!.product(item)?.price;
        return (
          price ?? '값 묻는 중이다냥',
          0,
          price != null && store.canBuy(item) ? () => _buy(item) : null,
        );
    }
  }

  // ------------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return AnimatedBuilder(
      animation: Listenable.merge([p, ?p.commerce]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final sheet = SnackTruck.sheetOf(box.maxHeight);
          final scene = Size(box.maxWidth, box.maxHeight - sheet);
          final stall = _stall;
          final at = TruckLayout(scene, stall.length);
          return Stack(
            key: const Key('snack-truck'),
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: 0,
                top: 0,
                width: scene.width,
                height: scene.height + 4 * Dots.cell,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _TruckPainter(
                      beat: _beat,
                      at: at,
                      night: p.nightSortie,
                      ware: _ware,
                      day: p.dayKey,
                      stall: stall,
                      calls: {
                        for (final w in Ware.values)
                          if (_calls(w)) w,
                      },
                      glad: () => _glad > _beat.value,
                    ),
                  ),
                ),
              ),
              for (final w in [...Ware.values.take(3), ...stall])
                Positioned.fromRect(
                  rect: at.touch(w, stall),
                  child: Semantics(
                    button: true,
                    selected: w == _ware,
                    label: w.part == null
                        ? tr(w.title)
                        : PartChip.nameOf(w.part!.on(p.dayKey)),
                    excludeSemantics: true,
                    onTap: audible(() => _pick(w)),
                    child: GestureDetector(
                      key: ValueKey('ware-${w.name}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: audible(() => _pick(w), cue: 'select'),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: sheet,
                child: SceneSheet(
                  child: _ware == Ware.box
                      ? _box()
                      : _goods(roomy: sheet >= SnackTruck.roomy),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The ten compartments of the growth fund, all open before it is bought.
  Widget _fundBox() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final row in const [0, 5])
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var w = row; w < row + 5; w++)
              if (fundRewards[w].pieces.single case (final piece, final n))
                Semantics(
                  button: true,
                  selected: w == _shown,
                  label: _promise(w),
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('fund-$w'),
                    behavior: HitTestBehavior.opaque,
                    onTap: audible(
                      () => setState(() {
                        _world = w;
                        _asked = false;
                      }),
                      cue: 'select',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Dots.cell / 2,
                      ),
                      child: PartChip(
                        piece,
                        n,
                        picked: w == _shown,
                        taken: p.shop.fundClaims.contains(w),
                      ),
                    ),
                  ),
                ),
          ],
        ),
    ],
  );

  Widget _goods({required bool roomy}) {
    final (label, price, onPressed) = _deal;
    final gift = _gift, line = _line, fund = _ware == Ware.fund;
    return Column(
      children: [
        if (roomy || !fund) _word(tr(_ware.title), size: GameType.body),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (fund) _fundBox(),
              if (gift != null) ...[GiftRow(gift), const SizedBox(height: 4)],
              if (line.isNotEmpty)
                Text(
                  tr(line),
                  maxLines: fund ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: GameType.style(GameType.body, color: Kraft.soft),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 62,
          child: CheeseButton(
            key: const Key('truck-deal'),
            label: label,
            price: [
              if (price > 0)
                (
                  GameIcons.churu,
                  '츄르',
                  p.developerMode ? 0 : price,
                  onPressed != null,
                ),
            ],
            onPressed: audible(onPressed),
          ),
        ),
      ],
    );
  }

  /// The box of parts: the chances of every grade, how far away the promised
  /// hero is, and one or ten at a time.
  Widget _box() {
    final kit = p.kit, key = p.gearKeys > 0;
    final left = math.max(1, PartKit.sure - kit.dry);
    final many = math.min(10, p.gearKeys + p.blueprints ~/ PartKit.boxStardust);
    return Column(
      children: [
        _word(tr(Ware.box.title)),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final (g, odds) in PartKit.odds.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: SizedBox(
                    height: 48,
                    child: CustomPaint(
                      painter: PartTilePainter(face: Kraft.rarity[g]),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _word(tr(kitGradeNames[g])),
                          _word(
                            '${odds == odds.roundToDouble() ? odds.round() : odds}%',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: Center(
            child: _word(
              left == 1
                  ? tr('이번 상자에 영웅이 꼭 있다냥!')
                  : message('상자 {0}개 안에 영웅이 꼭 있다냥!', [left]),
              color: Kraft.soft,
            ),
          ),
        ),
        SizedBox(
          height: 62,
          child: Row(
            children: [
              Expanded(
                child: CheeseButton(
                  key: const Key('open-part-box'),
                  label: '열기',
                  price: [
                    if (key)
                      (GameIcons.gearTicket, '상자 열쇠', 1, true)
                    else
                      (
                        GameIcons.stardust,
                        '별가루',
                        PartKit.boxStardust,
                        p.canOpenBox,
                      ),
                  ],
                  onPressed: p.canOpenBox
                      ? audible(() => _open(1), cue: 'chest')
                      : null,
                ),
              ),
              if (many > 1) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 112,
                  child: KraftButton(
                    key: const Key('open-part-boxes'),
                    height: 62,
                    label: message('{0}개 열기', [many]),
                    onPressed: audible(() => _open(many), cue: 'chest'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

Text _word(
  String text, {
  Color color = Kraft.ink,
  double size = GameType.body,
}) => Text(
  text,
  maxLines: 1,
  softWrap: false,
  textAlign: TextAlign.center,
  style: GameType.style(size, color: color),
);

/// A scene of the lobby opened from elsewhere, with a way back.
class ScenePage extends StatelessWidget {
  const ScenePage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GameAppBar(title: Text(tr(title), textAlign: TextAlign.center)),
    body: SafeArea(top: false, child: child),
  );
}

/// The cardboard under a scene.
class SceneSheet extends StatelessWidget {
  const SceneSheet({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => KraftBox(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
    child: SizedBox(width: double.infinity, child: child),
  );
}

/// Where everything stands, in picture dots from the scene's foot.
class TruckLayout {
  TruckLayout(Size scene, this.count)
    : w = scene.width / Dots.cell,
      h = (scene.height / Dots.cell).floorToDouble();
  final double w, h;
  final int count;

  /// The truck is [truck] wide; one thing on the stall has [step].
  static const truck = 131.0, counterAt = 78.0, step = 21.0;
  double get left => ((w - truck) / 2).roundToDouble();
  double get top => h - 120;
  double get counter => top + counterAt;
  double get table => h - 15;

  /// Middle of the foot of [ware].
  Offset foot(Ware ware, List<Ware> stall) => switch (ware) {
    Ware.box => Offset(left + 31, counter + 1),
    Ware.fine => Offset(left + 86, counter + 1),
    Ware.rare => Offset(left + 107, counter + 1),
    _ => Offset(
      left + (truck - count * step) / 2 + (stall.indexOf(ware) + .5) * step,
      table + 1,
    ),
  };

  Rect touch(Ware ware, List<Ware> stall) {
    final at = foot(ware, stall);
    final wide = ware == Ware.box ? 40.0 : step;
    return Rect.fromLTRB(
      (at.dx - wide / 2) * Dots.cell,
      (ware.counter ? at.dy - 40 : at.dy - 23) * Dots.cell,
      (at.dx + wide / 2) * Dots.cell,
      (ware.counter ? at.dy + 6 : h) * Dots.cell,
    );
  }
}

class _TruckPainter extends CustomPainter {
  _TruckPainter({
    required this.beat,
    required this.at,
    required this.night,
    required this.ware,
    required this.day,
    required this.stall,
    required this.calls,
    required this.glad,
  }) : super(repaint: Listenable.merge([beat, TownArt.revision]));
  final ValueNotifier<int> beat;
  final TruckLayout at;
  final bool night;
  final Ware ware;
  final String day;
  final List<Ware> stall;
  final Set<Ware> calls;
  final bool Function() glad;

  @override
  void paint(Canvas c, Size size) {
    final t = beat.value;
    c.drawRect(
      Offset.zero & size,
      Paint()..color = night ? GameTown.nightSky : GameTown.daySky,
    );
    c.save();
    c.scale(Dots.cell);
    final foot = at.h + 4;
    AlleyArt.back(c, AlleyArt.alley(night), at.w, foot);
    AlleyArt.picture(c, AlleyArt.truck(night), at.left, at.top);
    // the merchant behind the counter: greets now and then, and every sale
    final wave = glad() || t % 60 > 48;
    c.save();
    c.clipRect(
      Rect.fromLTRB(at.left + 12, at.top + 36, at.left + 119, at.counter),
    );
    AlleyArt.prop(
      c,
      'merchant-${wave ? 1 : 0}',
      at.left + 44,
      at.counter - 34 + (wave && t.isOdd ? -1 : 0),
    );
    c.restore();
    AlleyArt.prop(c, 'stall', at.left, at.table);
    for (final w in [...Ware.values.take(3), ...stall]) {
      _thing(c, w, t);
    }
    c.restore();
  }

  void _thing(Canvas c, Ware w, int t) {
    final foot = at.foot(w, stall), picked = w == ware;
    // what can be taken hops, the picked one is held a little higher
    final hop = calls.contains(w) && !picked && t % 14 < 4
        ? const [1.0, 3.0, 3.0, 1.0][t % 14]
        : 0.0;
    final up = picked ? 2.0 : hop;
    double tall = 20;
    if (w == Ware.box) {
      tall = 32;
      AlleyArt.stand(c, 'box', foot.dx - 19, foot.dy - up);
    } else if (w.part case final part?) {
      tall = 17;
      PartPictures.piece(
        c,
        part.on(day),
        Offset(foot.dx, foot.dy - 9 - up),
        small: true,
      );
    } else {
      final image = TownArt.picture(w.picture);
      if (image != null) {
        tall = image.height.toDouble();
        c.drawImage(
          image,
          Offset(
            (foot.dx - image.width / 2).roundToDouble(),
            foot.dy - tall - up,
          ),
          AlleyArt.sharp,
        );
      }
    }
    if (!picked) return;
    // a cheese arrow over the picked one
    final x = foot.dx.roundToDouble();
    final y = foot.dy - up - tall - 7 + (t % 6 < 3 ? 0 : 1);
    final paint = Paint()..isAntiAlias = false;
    for (final (grow, color) in [(1.0, Kraft.dark), (0.0, Kraft.cheese)]) {
      for (var j = 0; j < 4; j++) {
        c.drawRect(
          Rect.fromLTRB(
            x - 4 + j - grow,
            y + j - grow,
            x + 4 - j + grow,
            y + j + 1 + grow,
          ),
          paint..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TruckPainter old) =>
      old.ware != ware ||
      old.day != day ||
      old.night != night ||
      old.at.w != at.w ||
      old.at.h != at.h ||
      old.stall.length != stall.length ||
      old.calls.length != calls.length ||
      !old.calls.containsAll(calls);
}
