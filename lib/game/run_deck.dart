part of 'engine.dart';

/// The cards of one flight (docs/REBUILD_DESIGN.md, chapter 6). A hand is
/// dealt when a wave has been cleared, never in the middle of one. A card
/// joins a part to the craft, changes how one part behaves, or changes how
/// the cat moves. Two parts with both of their changes fuse into one: the
/// first gives the way it travels, the second what it does where it lands.
enum RunKind {
  vulcan('발칸', '알알이 쏟아진다', '쏟아져', '조각난다', 'part:W1:gun_vulcan'),
  fish('고등어', '따라가서 터진다', '따라가', '터진다', 'part:W2:missile_hawk'),
  mortar('자주포', '멀리 던져 붙인다', '날아가', '붙인다', 'part:W3:mortar_cat'),
  paw('냥펀치', '돌면서 밀쳐 낸다', '빙빙 돌며', '밀쳐 낸다', 'paw:orbit'),
  yarn('털실', '튕기며 묶는다', '적 사이를 튕기며', '묶는다', 'paw:yarn'),
  laser('레이저', '비춰서 표시한다', '계속 비추며', '표시한다', 'paw:laser'),
  crescent('반달 발톱', '돌아오며 할퀸다', '갔다 돌아오며', '할퀸다', 'paw:crescent'),
  ball('통통공', '벽에 튀며 얼린다', '벽에 튀며', '멍하게 한다', 'paw:bounce'),
  zap('번개', '옮겨 가며 번진다', '옮겨 가며', '번진다', 'paw:zap');

  const RunKind(this.title, this.line, this.travel, this.effect, this.source);
  final String title, line, travel, effect, source;
}

/// One change to a part.
enum RunMod {
  more('하나 더', '한 번에 하나 더'),
  big('커지기', '크고 세진다'),
  fast('빨라지기', '더 자주 나간다'),
  pierce('꿰뚫기', '맞고도 나아간다'),
  bounce('튕기기', '맞고 또 튄다'),
  home('따라가기', '알아서 쫓아간다'),
  split('갈라지기', '맞으면 둘이 된다'),
  back('되돌아오기', '갔다가 돌아온다'),
  hot('뜨끈하게', '맞으면 불붙는다'),
  cold('차갑게', '맞으면 느려진다'),
  fifth('다섯 번째', '다섯 번째는 세게'),
  fetch('물어 오기', '잡으면 사료 더');

  const RunMod(this.title, this.line);
  final String title, line;

  /// What makes no difference to a way of travelling is never dealt to it.
  static const _never = <RunKind, Set<RunMod>>{
    RunKind.vulcan: {},
    RunKind.fish: {home},
    RunKind.mortar: {pierce, bounce, home, back},
    RunKind.paw: {pierce, bounce, home, back, split},
    RunKind.yarn: {pierce, home},
    RunKind.laser: {pierce, bounce, home, back, split},
    RunKind.crescent: {pierce, bounce, back},
    RunKind.ball: {pierce, bounce, back},
    RunKind.zap: {pierce, home, back, split},
  };
  static List<RunMod> fits(RunKind kind) => [
    for (final m in values)
      if (!_never[kind]!.contains(m)) m,
  ];
}

/// How the cat itself changes.
enum CatHabit {
  wiggle('엉덩이 씰룩', '웅크리고 덮치면 두 배'),
  hunt('사냥 본능', '덮쳐 잡으면 또 덮친다'),
  liquid('액체 고양이', '덮친 뒤 몸이 줄어든다'),
  groom('그루밍', '안 다치면 하트가 찬다'),
  high('높은 곳이 좋아', '위쪽일수록 세진다'),
  push('물건 밀기', '덮친 자리가 쾅'),
  loaf('식빵 굽기', '웅크리면 안 다친다'),
  thanks('은혜 갚기', '살림 받으면 세진다'),
  scratch('발톱 갈기', '모든 무기가 세진다'),
  belly('넉넉한 뱃살', '하트가 늘어난다');

  const CatHabit(this.title, this.line);
  final String title, line;
}

/// Six pairs do more than the rule says.
enum RunLegend {
  tuna('참치 대이동', RunKind.fish, RunKind.mortar),
  storm('털실 대폭풍', RunKind.yarn, RunKind.ball),
  dot('레드닷 위성', RunKind.laser, RunKind.vulcan),
  typhoon('태풍 반달', RunKind.crescent, RunKind.paw),
  cloud('천둥 구름 수염', RunKind.zap, RunKind.yarn),
  pinball('왕 털공 핀볼', RunKind.ball, RunKind.paw);

  const RunLegend(this.title, this.one, this.two);
  final String title;
  final RunKind one, two;

  static RunLegend? of(RunKind a, RunKind b) {
    for (final l in values) {
      if ((l.one == a && l.two == b) || (l.one == b && l.two == a)) return l;
    }
    return null;
  }
}

/// A part on the craft.
class RunPart {
  RunPart(this._own, {this.gifts = const [], this.myth = false})
    : effect = _own,
      merged = false,
      twin = false,
      legend = null;
  RunPart.fuse(RunPart a, RunPart b)
    : _own = a.travel,
      effect = b.travel,
      merged = true,
      gifts = [...a.gifts, ...b.gifts],
      myth = a.myth || b.myth,
      twin = a.myth || b.myth,
      legend = RunLegend.of(a.travel, b.travel) {
    mods
      ..addAll(a.mods)
      ..addAll(b.mods);
  }

  static const slots = 2;
  final RunKind _own, effect;
  final bool merged;

  /// From the grade it has in the hangar: changes that take no place, and
  /// whether it still flies its own way once it is fused ([twin]).
  final List<RunMod> gifts;
  final bool myth, twin;
  bool _other = false;
  RunKind get travel => _other ? effect : _own;

  /// Runs [go] with the way of travelling the part would have lost.
  void other(void Function() go) {
    _other = true;
    go();
    _other = false;
  }

  final RunLegend? legend;
  final mods = <RunMod>[];
  double wait = .4, show = 1.5;
  int volley = 0;

  int count(RunMod m) =>
      mods.where((e) => e == m).length + gifts.where((e) => e == m).length;
  bool has(RunMod m) => mods.contains(m) || gifts.contains(m);
  bool get full => merged || mods.length >= slots;
  bool get ready => !merged && mods.length >= slots;
  String get title =>
      legend?.title ??
      (merged ? '${travel.title} × ${effect.title}' : travel.title);
}

class RunDeck {
  static const seats = 5, habitLimit = 3;

  /// The first new hand costs this much; each one after it costs more.
  static const redraw = 25, redrawStep = 15;

  final parts = <RunPart>[];
  final habits = <CatHabit>[];
  int kibble = 0, redraws = 0, hands = 0, fused = 0;

  /// Hands that cost nothing, and habits the cat already had at the start.
  int free = 0, brought = 0;
  double kibbleRest = 0;

  /// The wave whose cards have been dealt, and boxes still to be opened.
  int servedWave = -1, boxes = 0;
  double hush = 0;

  /// For the habits: seconds since the last hurt, after a pounce, and with
  /// the double blow; and how many household things came back.
  double unhurt = 0, slim = 0, wound = 0;
  int thanked = 0;

  /// Foes tied together with yarn, and those still smarting.
  final tied = <Foe, double>{};
  final sore = <Foe, ({double time, double dps, String source})>{};
  double soreClock = 0;

  /// What is left of a price once the tinker chick has haggled.
  double thrift = 1;
  int priced(int price) => (price * thrift).round();

  int get redrawPrice => free > 0 ? 0 : priced(redraw + redraws * redrawStep);
  bool get canRedraw => kibble >= redrawPrice;
  bool has(CatHabit h) => habits.contains(h);
  bool uses(RunKind k) => parts.any((p) => p.travel == k || p.effect == k);

  /// The two parts that would fuse next, the first giving the travel.
  (RunPart, RunPart)? get pair {
    final ready = parts.where((p) => p.ready).toList();
    if (ready.length < 2) return null;
    for (final a in ready) {
      for (final b in ready) {
        if (a != b && RunLegend.of(a.travel, b.travel)?.one == a.travel) {
          return (a, b);
        }
      }
    }
    return (ready[0], ready[1]);
  }
}

/// What a card does, read back from its id.
sealed class RunCard {
  const RunCard();
  static RunCard? of(String id) {
    final bits = id.split(':');
    RunKind kind(int i) => RunKind.values.byName(bits[i]);
    return switch (bits.first) {
      'join' => JoinCard(kind(1)),
      'rare' => RareCard(kind(1), [
        for (final m in bits.skip(2)) RunMod.values.byName(m),
      ]),
      'mod' => ModCard(kind(1), RunMod.values.byName(bits[2])),
      'fuse' => FuseCard(kind(1), kind(2)),
      'habit' => HabitCard(CatHabit.values.byName(bits[1])),
      'snack' => const SnackCard(),
      _ => null,
    };
  }

  String get id;
  String get title;
  String get line;
  UpgradeChoice get choice => UpgradeChoice(id, title, line, 'run');
}

class JoinCard extends RunCard {
  const JoinCard(this.kind);
  final RunKind kind;
  @override
  String get id => 'join:${kind.name}';
  @override
  String get title => kind.title;
  @override
  String get line => kind.line;
}

/// A part that comes with its changes already on it, or all a part on the
/// craft still lacks.
class RareCard extends RunCard {
  const RareCard(this.kind, this.mods);
  final RunKind kind;
  final List<RunMod> mods;
  @override
  String get id => ['rare', kind.name, for (final m in mods) m.name].join(':');
  @override
  String get title => kind.title;
  @override
  String get line => [for (final m in mods) m.title].join(' + ');
}

class ModCard extends RunCard {
  const ModCard(this.kind, this.mod);
  final RunKind kind;
  final RunMod mod;
  @override
  String get id => 'mod:${kind.name}:${mod.name}';
  @override
  String get title => mod.title;
  @override
  String get line => mod.line;
}

class FuseCard extends RunCard {
  const FuseCard(this.one, this.two);
  final RunKind one, two;
  RunLegend? get legend => RunLegend.of(one, two);
  @override
  String get id => 'fuse:${one.name}:${two.name}';
  @override
  String get title => legend?.title ?? '융합!';
  @override
  String get line => '${one.travel} ${two.effect}';
}

class HabitCard extends RunCard {
  const HabitCard(this.habit);
  final CatHabit habit;
  @override
  String get id => 'habit:${habit.name}';
  @override
  String get title => habit.title;
  @override
  String get line => habit.line;
}

class SnackCard extends RunCard {
  const SnackCard();
  @override
  String get id => 'snack';
  @override
  String get title => '츄르 한 입';
  @override
  String get line => '하트가 찬다';
}

extension RunDealing on GameEngine {
  /// The parts that can still join this flight.
  List<RunKind> get joinable => [
    for (final k in RunKind.values)
      if (!deck!.uses(k)) k,
  ];

  void dealHand({Set<String> exclude = const {}}) {
    final d = deck!;
    final joins = joinable..shuffle(random);
    final hand = <RunCard>[];
    void add(RunCard card, {bool again = false}) {
      if (hand.length >= 3 || (!again && exclude.contains(card.id))) return;
      // three different names, whatever part they are for
      if (hand.any((c) => c.title == card.title)) return;
      if (card is HabitCard && hand.any((c) => c is HabitCard)) return;
      hand.add(card);
    }

    // what hangs in the hangar comes back first
    if (d.parts.isEmpty) {
      int late(RunKind k) => bayOf(k) == null ? 1 : 0;
      joins.sort((a, b) => late(a) - late(b));
      for (final k in joins) {
        add(joinCard(k));
      }
      for (final k in joins) {
        add(joinCard(k), again: true);
      }
    } else {
      final pair = d.pair;
      // a ready pair always shows, even in a new hand
      if (pair != null) {
        add(FuseCard(pair.$1.travel, pair.$2.travel), again: true);
      }
      final room = d.parts.length < RunDeck.seats;
      final mods = <ModCard, double>{
        for (final p in d.parts)
          if (!p.full)
            for (final m in RunMod.fits(p.travel))
              // a part with one change is likelier to get its second
              if (!p.has(m))
                ModCard(p.travel, m): (p.mods.isEmpty ? 1.0 : 3.0) * .4,
      };
      final habits = [
        if (d.habits.length < RunDeck.habitLimit + d.brought && !firstFlight)
          for (final h in CatHabit.values)
            if (!d.has(h)) HabitCard(h),
      ];
      final wantsPart = d.parts.length < 2;
      if (wantsPart && joins.isNotEmpty) add(joinCard(joins.first));
      final open = d.parts.where((p) => !p.full).length;
      final pool = <RunCard, double>{
        if (room)
          for (final k in joins)
            joinCard(k): (open == 0 ? 6 : 3.2) / joins.length,
        for (final e in mods.entries) e.key: e.value * 9 / mods.length,
        for (final h in habits) h: 1.5 / habits.length,
      };
      RunCard? draw(bool Function(RunCard) fits) {
        final left = pool.entries.where((e) => fits(e.key)).toList();
        if (left.isEmpty) return null;
        var roll =
            random.nextDouble() * left.fold(0.0, (sum, e) => sum + e.value);
        for (final e in left) {
          roll -= e.value;
          if (roll <= 0) return e.key;
        }
        return left.last.key;
      }

      bool fresh(RunCard c) =>
          !exclude.contains(c.id) &&
          hand.every((h) => h.title != c.title) &&
          !(c is HabitCard && hand.any((h) => h is HabitCard));
      // one change is always among them while a part can still take one
      if (mods.isNotEmpty) {
        final c = draw((c) => c is ModCard && fresh(c));
        if (c != null) add(c);
      }
      while (hand.length < 3) {
        final c = draw(fresh);
        if (c == null) break;
        add(c);
      }
      for (final c in pool.keys.toList()..shuffle(random)) {
        add(c, again: true);
      }
    }
    if (hand.length < 3) add(const SnackCard(), again: true);
    choices = [for (final c in hand) c.choice];
    input = Offset.zero;
  }

  /// A quiet moment: the wave is over, nothing is in the air. Then a hand.
  void _dealAfterWave() {
    final d = deck!;
    d.servedWave = _waveId;
    d.hands++;
    d.hush = 0;
    level = d.hands;
    dealHand();
    _event('level');
  }

  /// Two errands make a wave; the first cards of a flight come after one.
  int get _handEvery => deck!.hands < 3 ? 1 : 2;
  bool get _handDue =>
      deck != null &&
      (_waveId == 0
          ? deck!.servedWave < 0
          : _waveId - deck!.servedWave >= _handEvery);

  /// True while the sky still has to calm down before the cards.
  bool _hushing(double dt) {
    final d = deck!;
    d.hush += dt;
    final busy =
        mergingPart != null ||
        pouncing ||
        shots.any((s) => s.hostile && screenRect.contains(s.position)) ||
        keeps.any((k) => k.state == KeepState.falling);
    return d.hush < .5 || (busy && d.hush < 2.5);
  }

  /// The same quiet before the street forks, and nobody left to leave behind.
  bool _clearing(double dt) {
    if (_hushing(dt)) return true;
    return deck!.hush < 5 && enemies.any((e) => e.hp > 0 && !e.retired);
  }

  /// A box: one more hand, opened as soon as nothing else is on show.
  void _openBoxes() {
    final d = deck;
    if (d == null || d.boxes <= 0 || fork != null) return;
    if (choices.isNotEmpty || mergingPart != null || resolvingBoss) return;
    d.boxes--;
    _dealHandNow();
  }

  void _dealHandNow() {
    deck!.hands++;
    level = deck!.hands;
    dealHand();
    _event('level');
  }

  bool _redrawHand() {
    final d = deck!;
    if (!d.canRedraw || choices.isEmpty || handKind != HandKind.plain) {
      return false;
    }
    final old = choices.map((c) => c.id).toSet();
    if (d.free > 0) {
      d.free--;
    } else {
      d.kibble -= d.redrawPrice;
      d.redraws++;
    }
    dealHand(exclude: old);
    return true;
  }

  /// Plays a card of the run deck; false for any other choice.
  bool _playCard(String id) {
    final d = deck;
    final card = d == null ? null : RunCard.of(id);
    if (d == null || card == null) return false;
    switch (card) {
      case JoinCard(:final kind):
        d.parts.add(newPart(kind));
        _beginMerge(bayOf(kind) ?? 'seat', name: kind.title);
      case RareCard(:final kind, :final mods):
        var part = d.parts
            .where((p) => !p.merged && p.travel == kind)
            .firstOrNull;
        final fresh = part == null;
        if (part == null) d.parts.add(part = newPart(kind));
        part.mods.addAll(mods.take(RunPart.slots - part.mods.length));
        _beginMerge(
          fresh ? bayOf(kind) ?? 'seat' : 'seat',
          name: fresh ? kind.title : '',
        );
      case ModCard(:final kind, :final mod):
        d.parts.firstWhere((p) => !p.merged && p.travel == kind).mods.add(mod);
        if (hullPieces.isNotEmpty) _beginMerge('seat', name: '');
      case FuseCard(:final one, :final two):
        final a = d.parts.firstWhere((p) => !p.merged && p.travel == one);
        final b = d.parts.firstWhere((p) => !p.merged && p.travel == two);
        final part = RunPart.fuse(a, b);
        d.parts[d.parts.indexOf(a)] = part;
        d.parts.remove(b);
        d.fused++;
        firstEvolutionAt ??= combatTime;
        _beginMerge('seat', name: '');
        ultimateBanner = part.title;
        ultimateShow = 1.4;
        onEvent?.call('transform');
        visuals.emit(CombatCueKind.evolution, position, radius: 120);
      case HabitCard(:final habit):
        d.habits.add(habit);
        if (habit == CatHabit.belly) {
          final more = ship.health * .2;
          maxHp += more;
          hp = math.min(maxHp, hp + more * 2);
        }
        if (hullPieces.isNotEmpty) _beginMerge('seat', name: '');
      case SnackCard():
        hp = math.min(maxHp, hp + maxHp * .3);
    }
    return true;
  }

  /// How far the wave has come, for the bar at the top of the screen.
  double get cardGauge {
    if (deck == null) return (xp / xpNeeded).clamp(0.0, 1.0);
    if (choices.isNotEmpty || boss != null) return 1;
    if (_waveId <= 0) return 0;
    final left = enemies.where((e) => e.hp > 0 && !e.retired).length;
    final now = _pending.isEmpty
        ? math.max(_waveShare, 1 - left * .05)
        : _waveShare;
    return ((_waveId - deck!.servedWave - 1 + now) / _handEvery).clamp(0, 1);
  }

  double get _waveShare =>
      _waveSize == 0 ? 0 : (1 - _pending.length / _waveSize) * .7;

  double get habitPower {
    final d = deck;
    if (d == null || d.habits.isEmpty) return 1;
    var v = 1.0;
    if (d.has(CatHabit.scratch)) v *= 1.2;
    if (d.has(CatHabit.thanks)) v *= 1 + .08 * math.min(8, d.thanked);
    if (d.wound > 0) v *= 2;
    if (d.has(CatHabit.high)) {
      final up = 1 - (position.dy - screenRect.top) / viewportHeight;
      v *= 1 + .5 * ((up - .25) / .5).clamp(0.0, 1.0);
    }
    return v;
  }

  void _gainKibble(double worth) {
    final d = deck;
    if (d == null) return;
    d.kibbleRest +=
        worth * (denPays ? 3 : 1) * (1 + .2 * growth.perk(KitPerk.sniff));
    final whole = d.kibbleRest.floor();
    d.kibble += whole;
    d.kibbleRest -= whole;
  }

  void _stepHabits(double dt) {
    if (fork != null) return;
    final d = deck!;
    d.slim = math.max(0, d.slim - dt);
    d.wound = math.max(0, d.wound - dt);
    d.unhurt += dt;
    if (d.has(CatHabit.groom) && d.unhurt >= 10 && hp < maxHp) {
      d.unhurt = 0;
      hp = math.min(maxHp, hp + maxHp * .1);
      visuals.emit(CombatCueKind.heal, position, radius: 40);
    }
  }
}
