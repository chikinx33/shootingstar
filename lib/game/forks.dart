part of 'engine.dart';

/// Where a road of the fork leads (docs/REBUILD_DESIGN.md, chapter 3). The
/// sign shows what is won and, in red, what it costs before anyone flies in.
enum Road {
  tower('캣타워', '하트 두 칸 찬다', ''),
  box('수상한 상자', '꽉 찬 부품', '하트 한 칸 깎임'),
  shop('골목 상인', '사료로 산다', ''),
  nest('병아리 둥지', '병아리가 세진다', ''),
  den('도둑 소굴', '사료가 세 배', '도둑 떼가 온다'),
  scrap('고철 더미', '새 부품 하나', '큰 놈이 온다');

  const Road(this.title, this.gain, this.cost);
  final String title, gain, cost;
}

/// The cat dashes up to the fork, waits there for as long as it likes, goes
/// into one road, and dashes on.
enum ForkStage { dash, wait, enter, leave }

class RoadFork {
  RoadFork(this.roads, this.from, this.to);
  final List<Road> roads;
  ForkStage stage = ForkStage.dash;

  /// How far the street runs ahead, from the start to the end of a dash.
  double from, to;
  double time = 0;

  /// The road the cat is over, and how long it has been.
  int? over;
  double stay = 0;

  /// A cat that was already standing where a sign came down has not chosen.
  bool looked = false;
  int? taken;
  bool paid = false;
}

/// One thing on the trader's stall.
class ShopGood {
  const ShopGood(this.card, this.price);
  final RunCard card;
  final int price;
}

/// What the cards on show are: only a plain hand can be drawn again.
enum HandKind { plain, found, shop }

extension RoadForks on GameEngine {
  static const enterSeconds = .4, beat = .45;

  /// In dots: the row of the picture the places stand on, and how far each
  /// road is from the middle (tools/pixel_art/roads.py).
  static const placeRow = 136, aside = 39;

  /// How far into the flight the street forks, by the number of bosses.
  List<double> get forkPlan => firstFlight
      ? const [.55]
      : switch (requiredBosses) {
          1 => const [.3, .64],
          2 => const [.26, .7],
          _ => const [.2, .53],
        };

  /// Where the place of road [i] stands, in field coordinates.
  Offset forkSpot(int i) =>
      screenOrigin +
      Offset(
        210 + (i == 0 ? -1 : 1) * aside * PixelStage.cell,
        viewportHeight * .4,
      );

  /// The same place while the street runs under the cat.
  Offset forkPlace(int i) => Offset(
    forkSpot(i).dx,
    screenOrigin.dy +
        ((mapScroll / PixelStage.cell).round() -
                PixelStage.streetRows * forkTile +
                placeRow) *
            PixelStage.cell,
  );

  bool get _forkDue =>
      deck != null &&
      (smallHours
          ? _waveId >= 6 + 8 * forksMet
          : forksMet < forkPlan.length &&
                elapsed >= duration * forkPlan[forksMet]) &&
      deck!.hands >= 3 &&
      nextBossAt - elapsed > 8 &&
      _denLeft == 0;

  /// The roads worth offering right now, each with its weight.
  Map<Road, double> get _openRoads {
    final d = deck!, hurt = 1 - hp / maxHp;
    final room = d.parts.length < RunDeck.seats;
    double seldom(Road r, double w) => roadsMet.contains(r) ? w * .3 : w;
    return {
      // the day heals, the night has the better boxes
      if (hurt > .05)
        Road.tower: seldom(
          Road.tower,
          (nightStage ? 1.2 : 2.4) * (hurt > .4 ? 2 : 1),
        ),
      if (!firstFlight && hp > maxHp * .3 && _rareCards().length >= 2)
        Road.box: seldom(Road.box, nightStage ? 3 : 1.6),
      if (d.kibble >= 30) Road.shop: seldom(Road.shop, 1.8),
      if (squad.roster.isNotEmpty) Road.nest: seldom(Road.nest, 1.4),
      // no house, no things: nothing for a thief to take
      if (!firstFlight && !smallHours) Road.den: seldom(Road.den, 1.5),
      if (room && joinable.length >= 2) Road.scrap: seldom(Road.scrap, 1.8),
    };
  }

  /// Two different roads, or none if there are not two worth taking.
  List<Road> _drawRoads() {
    final open = _openRoads, two = <Road>[];
    while (two.length < 2 && open.isNotEmpty) {
      var roll = random.nextDouble() * open.values.fold(0.0, (a, b) => a + b);
      var pick = open.keys.last;
      for (final e in open.entries) {
        roll -= e.value;
        if (roll <= 0) {
          pick = e.key;
          break;
        }
      }
      open.remove(pick);
      two.add(pick);
    }
    return two.length < 2 ? const [] : two;
  }

  /// The street forks: whatever still lies about comes along.
  void openFork([List<Road>? roads]) {
    final two = roads ?? _drawRoads();
    forksMet++;
    deck!.hush = 0;
    if (two.isEmpty) return;
    roadsMet.addAll(two);
    for (final e in enemies) {
      if (e.prey?.state == KeepState.carried) _dropKeep(e.prey, e.position);
      if (e.hp > 0 && !e.retired) {
        pounceMarks.add(PounceTrace(PounceMark.puff, e.position));
      }
      e.retired = true;
    }
    _missed.clear();
    yarns.clear();
    zones.clear();
    shots.removeWhere((s) => s.hostile);
    for (var i = 0; i < crystals.length; i++) {
      crystals[i] = position;
    }
    for (final s in supplies) {
      s.position = position;
    }
    // the picture of the fork is one street tall and goes in between two
    const tall = PixelStage.streetRows;
    final now = mapScroll / PixelStage.cell;
    final rest = (viewportHeight * .4 / PixelStage.cell).round() - placeRow;
    final tile = (now / tall).ceil() + 1;
    forkTile = tile;
    fork = RoadFork(
      two,
      roadAhead,
      roadAhead + (rest + tall * tile - now) * PixelStage.cell,
    );
    onEvent?.call('fork-dash');
  }

  /// One step of the fork; true while it holds the waves back.
  bool _stepFork(double dt) {
    final f = fork;
    if (f == null) return false;
    f.time += dt;
    switch (f.stage) {
      case ForkStage.dash:
        final t = (f.time / (1.1 + (f.to - f.from) / 2600)).clamp(0.0, 1.0);
        _runAhead(f, t);
        if (t < 1) return true;
        f
          ..stage = ForkStage.wait
          ..time = 0;
        shake = math.max(shake, .1);
        onEvent?.call('fork-sign');
      case ForkStage.wait:
        _lookAtRoads(f, dt);
      case ForkStage.enter:
        // in it goes, whatever the finger does
        position = Offset.lerp(
          position,
          forkSpot(f.taken!) + const Offset(0, 10),
          1 - math.exp(-dt * 16),
        )!;
        if (f.time < beat) return true;
        if (!f.paid) {
          f.paid = true;
          _payRoad(f.roads[f.taken!]);
          return true;
        }
        if (stall != null) {
          _openStall();
          return true;
        }
        if (mergingPart != null || ultimateShow > 0) return true;
        final rows = viewportHeight / PixelStage.cell;
        f
          ..stage = ForkStage.leave
          ..time = 0
          ..from = roadAhead
          ..to = roadAhead + (rows * .6 + placeRow + 10) * PixelStage.cell;
        onEvent?.call('fork-dash');
      case ForkStage.leave:
        final t = (f.time / 1.15).clamp(0.0, 1.0);
        _runAhead(f, t);
        if (t >= 1) {
          fork = null;
          _waveGap = .3;
        }
    }
    return true;
  }

  void _runAhead(RoadFork f, double t) {
    roadAhead = f.from + (f.to - f.from) * _smooth(t);
    // the flames say how fast
    thrust = math.max(thrust, math.sin(t * math.pi).clamp(0.0, 1.0));
  }

  /// Flying over a place for a moment is choosing it. There is no hurry.
  void _lookAtRoads(RoadFork f, double dt) {
    int? over;
    for (var i = 0; i < 2; i++) {
      final d = position - forkSpot(i);
      if (d.dx.abs() < 66 && d.dy < 60 && d.dy > -150) over = i;
    }
    if (over == null) f.looked = true;
    if (over != f.over) {
      f
        ..over = over
        ..stay = 0;
    }
    if (over == null) return;
    f.stay += dt * (f.looked ? 1 : .25);
    if (f.stay >= enterSeconds) takeRoad(over);
  }

  void takeRoad(int i) {
    final f = fork;
    if (f == null || f.stage != ForkStage.wait) return;
    f
      ..stage = ForkStage.enter
      ..time = 0
      ..taken = i;
    hitStop = math.max(hitStop, .06);
    shake = math.max(shake, .14);
    pounceMarks.add(PounceTrace(PounceMark.burst, forkSpot(i)));
    onEvent?.call('fork-in');
  }

  void _payRoad(Road road) {
    final d = deck!;
    switch (road) {
      case Road.tower:
        hp = math.min(maxHp, hp + maxHp * .4);
        pickupNotice = '푹 쉬었다냥!';
        noticeTime = 1.6;
        visuals.emit(CombatCueKind.heal, position, source: 'road', radius: 60);
        onEvent?.call('heal');
      case Road.box:
        hp = math.max(1, hp - maxHp * .2);
        _damageFlash = .3;
        _show(_rareCards()..shuffle(random));
      case Road.shop:
        stall = _stock();
        _openStall();
      case Road.nest:
        squad.trained++;
        _hatch();
        pickupNotice = '병아리가 씩씩해졌다냥!';
        noticeTime = 1.6;
        onEvent?.call('pet');
      case Road.den:
        _denLeft = 2;
        denPays = true;
        pickupNotice = '도둑 소굴이다냥!';
        noticeTime = 1.8;
        onEvent?.call('warning');
      case Road.scrap:
        _chiefDue = true;
        _show([for (final k in joinable..shuffle(random)) joinCard(k)]);
    }
    d.unhurt = 0;
  }

  void _show(List<RunCard> cards) {
    handKind = HandKind.found;
    choices = [for (final c in cards.take(3)) c.choice];
    input = Offset.zero;
    if (choices.isNotEmpty) _event('level');
  }

  /// Parts with both of their changes: new ones, or what is missing on those
  /// already on the craft.
  List<RareCard> _rareCards() {
    final d = deck!;
    RareCard full(RunKind k, List<RunMod> has, [int on = 0]) {
      final fits = [
        for (final m in RunMod.fits(k))
          if (!has.contains(m)) m,
      ]..shuffle(random);
      return RareCard(k, fits.take(RunPart.slots - on).toList());
    }

    return [
      if (d.parts.length < RunDeck.seats)
        for (final k in joinable) full(k, growth.gifts(k)),
      for (final p in d.parts)
        if (!p.full) full(p.travel, [...p.gifts, ...p.mods], p.mods.length),
    ];
  }

  /// The trader: a part, a change and something for the hearts.
  List<ShopGood> _stock() {
    final d = deck!;
    final joins = d.parts.length < RunDeck.seats
        ? (joinable..shuffle(random))
        : const <RunKind>[];
    final mods = [
      for (final p in d.parts)
        if (!p.full)
          for (final m in RunMod.fits(p.travel))
            if (!p.has(m)) ModCard(p.travel, m),
    ]..shuffle(random);
    return [
      if (joins.isNotEmpty) ShopGood(joinCard(joins.first), d.priced(40)),
      for (final m in mods.take(joins.isEmpty ? 2 : 1))
        ShopGood(m, d.priced(30)),
      ShopGood(const SnackCard(), d.priced(20)),
    ];
  }

  /// The stall is open until the cat leaves or can buy nothing more.
  void _openStall() {
    if (choices.isNotEmpty || mergingPart != null) return;
    final goods = stall!;
    if (!goods.any((g) => g.price <= deck!.kibble)) return leaveStall();
    handKind = HandKind.shop;
    choices = [for (final g in goods) g.card.choice];
    input = Offset.zero;
    _event('level');
  }

  int? priceOf(String id) {
    for (final g in stall ?? const <ShopGood>[]) {
      if (g.card.id == id) return g.price;
    }
    return null;
  }

  /// Pays for [id]; false if the kibble does not reach.
  bool _payFor(String id) {
    final price = priceOf(id);
    if (price == null) return true;
    if (price > deck!.kibble) return false;
    deck!.kibble -= price;
    stall!.removeWhere((g) => g.card.id == id);
    return true;
  }

  void leaveStall() {
    stall = null;
    handKind = HandKind.plain;
    choices = [];
    input = Offset.zero;
  }

  /// The next chick comes along at once.
  void _hatch() {
    final s = squad;
    for (final c in s.chicks) {
      if (c.state != ChickState.tail) {
        _chickJoins(c);
        return;
      }
    }
    if (s.released >= s.roster.length) return;
    final c = Chick(s.roster[s.released++], position);
    s.chicks.add(c);
    _chickJoins(c);
  }

  /// Nothing but thieves; the first one still has what was stolen before.
  WaveCard _denWave() {
    final first = _denLeft == 2;
    _denLeft--;
    return WaveCard(first ? '도둑 소굴' : '도둑 소굴의 남은 도둑', 2, [
      if (first) ...const [
        Entry(.3, FoeJob.thief, 90),
        Entry(1.4, FoeJob.thief, 330),
        Entry(3.6, FoeJob.thief, 210),
      ] else ...const [
        Entry(.3, FoeJob.thief, 210),
        Entry(1.8, FoeJob.thief, 90),
        Entry(2.6, FoeJob.thief, 330),
        Entry(5, FoeJob.thief, 150),
      ],
      ...escort(1, first ? 210 : 120),
      ...escort(4, first ? 330 : 290),
    ]);
  }

  /// A thief of the den that comes home with its loot in its claws.
  void _bringLoot(Foe e) {
    for (final k in keeps) {
      if (k.state != KeepState.stolen) continue;
      k.state = KeepState.carried;
      e
        ..prey = k
        ..step = 3;
      return;
    }
  }
}
