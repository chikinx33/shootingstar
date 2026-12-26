part of 'engine.dart';

/// The grand merge while it is being shown. The field stands still for it:
/// the craft rises, its pieces fly in one after another, the eyes light up,
/// the robot leaps out of the picture and comes down where the cat was. The
/// first one of a flight takes its time; later ones snap together.
class TitanScene {
  TitanScene(this.whole);
  final bool whole;
  double age = 0;

  /// When the craft has become the chest of the robot.
  double get rise => whole ? .5 : .22;
  double get legs => whole ? .8 : .42;
  double get back => whole ? 1.05 : .42;
  double get left => whole ? 1.32 : .5;
  double get right => whole ? 1.52 : .5;
  double get head => whole ? 1.85 : .62;
  double get eyes => head + .12;
  double get leap => whole ? 2.75 : 1.15;
  double get fall => leap + .22;
  double get slam => fall + .2;
  double get length => slam;

  /// How long a piece is under way before it locks on.
  static const flight = .26;

  /// 0..1 of the way for the piece that locks on at [lock].
  double way(double lock) => ((age - lock + flight) / flight).clamp(0.0, 1.0);

  List<double> get locks => [legs, back, left, right];
}

/// One rocket paw: out, a thump, and home again.
class TitanPaw {
  TitanPaw(this.side, this.goal, this.target);
  static const out = .1, back = .18;

  /// -1 is the left paw, 1 the right one.
  final int side;
  Offset goal;
  final Foe? target;
  double age = 0;
  bool landed = false;
}

/// The robot everything on the craft folds into (docs/REBUILD_DESIGN.md,
/// 6.5). For a few seconds nothing can hurt it, its paws fly at whatever is
/// near, it pounces as often as it likes and every weapon fires at once.
/// It hits harder, reaches farther or strikes faster, after its cat.
extension TitanCat on GameEngine {
  static const daySeconds = 8.0, nightSeconds = 10.0;

  /// Cats are stronger at night.
  double get titanSeconds => nightStage ? nightSeconds : daySeconds;

  /// From the first beat of the scene until it falls apart again.
  bool get titanActive => titanScene != null || ultimateRemaining > 0;

  /// The robot is down on the field.
  bool get titanUp => titanScene == null && ultimateRemaining > 0;

  /// 1..0 of its time.
  double get titanLeft => (ultimateRemaining / titanSeconds).clamp(0.0, 1.0);

  /// How far around it nothing gets through.
  static const body = 86.0;
  double get titanReach => shipIndex == 1 ? 430 : 270;
  double get _titanBlast => shipIndex == 0 ? 96 : 64;
  double get _titanBeat => shipIndex == 2 ? .16 : .3;
  double get _titanMight =>
      (shipIndex == 0 ? 210 : 140) * waveToughness * damageFactor;

  /// Where a paw leaves from.
  Offset titanShoulder(int side) => position + Offset(side * 65.0, 26);

  bool activateCommonUltimate() {
    if (!ultimateReady) return false;
    _ultimateCharge = 0;
    chargeMotes.clear();
    titanScene = TitanScene(_ultimateUses == 0);
    _ultimateUses++;
    // the field's clock stands still until the robot is down
    _ultimateUntil = combatTime + titanSeconds;
    noticeTime = 0;
    onEvent?.call('titan-rise');
    return true;
  }

  void _advanceTitanScene(double dt) {
    final s = titanScene!, before = s.age;
    s.age += dt;
    bool passed(double t) => before < t && s.age >= t;
    for (final t in s.locks.toSet()) {
      if (!passed(t)) continue;
      shake = math.max(shake, .14);
      onEvent?.call('titan-lock');
    }
    if (passed(s.head)) {
      shake = math.max(shake, .32);
      onEvent?.call('titan-head');
    }
    if (passed(s.leap)) onEvent?.call('titan-leap');
    if (s.age >= s.slam) _titanLands();
  }

  void _titanLands() {
    titanScene = null;
    _titanOut = true;
    _titanPause = .25;
    titanPaws.clear();
    _pounceSpent = 0;
    _cancelHostileShots();
    for (final y in [...yarns]) {
      if (!y.back) _batYarn(y);
    }
    _titanBlow(position, 230, 1.2);
    // every weapon at once
    for (final p in deck?.parts ?? const <RunPart>[]) {
      p.wait = 0;
    }
    titanMarks.add(TitanMark(position, 230));
    hitStop = math.max(hitStop, .09);
    shake = math.max(shake, .5);
    onEvent?.call('titan-slam');
  }

  /// Everything within [radius] of [at] takes [might] blows.
  void _titanBlow(Offset at, double radius, double might) {
    final blow = _titanMight * might;
    for (final e in [...enemies]) {
      if (!_pawCanHit(e)) continue;
      if ((e.position - at).distance > radius + e.radius) continue;
      final small = switch (e.job) {
        FoeJob.dust || FoeJob.thief || FoeJob.laundry => true,
        _ => false,
      };
      if (e.kind != 3 && e.partKind == 0) e.stun = math.max(e.stun, .8);
      if (e.prey?.state == KeepState.carried) {
        _dropKeep(e.prey, e.position);
        e.prey = null;
      }
      _hit(
        e,
        small
            ? math.max(blow, e.maxHp)
            : e.kind == 3
            ? blow * .3
            : blow,
        'common-ultimate',
      );
    }
  }

  void _titanStep(double dt) {
    _pounceSpent = 0;
    for (final p in titanPaws) {
      p.age += dt;
      final e = p.target;
      if (!p.landed && e != null && e.hp > 0 && !e.retired) p.goal = e.position;
      if (p.landed || p.age < TitanPaw.out) continue;
      p.landed = true;
      _titanBlow(p.goal, _titanBlast, 1);
      pounceMarks.add(PounceTrace(PounceMark.claw, p.goal));
      visuals.emit(
        CombatCueKind.impact,
        p.goal,
        radius: _titanBlast * .6,
        amount: 0,
      );
      hitStop = math.max(hitStop, shipIndex == 2 ? .015 : .03);
      shake = math.max(shake, .12);
      onEvent?.call('titan-punch');
    }
    titanPaws.removeWhere((p) => p.age >= TitanPaw.out + TitanPaw.back);
    shots.removeWhere(
      (s) => s.interceptable && (s.position - position).distance < body,
    );
    for (final y in [...yarns]) {
      if (!y.back && (y.position - position).distance < body) _batYarn(y);
    }
    final arms = shipIndex == 1 ? titanReach : 120.0;
    for (final k in keeps) {
      if (k.state == KeepState.falling &&
          (k.position - position).distance < arms) {
        k.position += (position - k.position) * math.min(1, dt * 12);
      }
    }
    _ramNext -= dt;
    if (_ramNext <= 0) {
      _ramNext = .25;
      _titanBlow(position, 62, .3);
    }
    if (fork != null || resolvingBoss) return;
    _titanPause -= dt;
    if (_titanPause > 0) return;
    final side = _titanSide;
    if (titanPaws.any((p) => p.side == side)) return;
    final prey = _titanPrey();
    if (prey == null) return;
    titanPaws.add(TitanPaw(side, prey.position, prey));
    _titanSide = -side;
    _titanPause = _titanBeat;
    onEvent?.call('titan-paw');
  }

  /// The nearest foe no other paw is on its way to; thieves first, and
  /// those still seeing stars last.
  Foe? _titanPrey() {
    Foe? best;
    var near = double.infinity;
    for (final e in enemies) {
      if (!_pawCanHit(e) || !screenRect.contains(e.position)) continue;
      if (e.kind != 3 && titanPaws.any((p) => p.target == e)) continue;
      final d =
          (e.position - position).distance -
          e.radius -
          (e.job == FoeJob.thief ? 80 : 0) +
          (e.stun > 0 ? 260 : 0);
      if ((e.position - position).distance > titanReach + e.radius) continue;
      if (d >= near) continue;
      near = d;
      best = e;
    }
    return best;
  }

  /// Its time is up: one last stomp, and the pieces fly off again.
  void _titanEnds() {
    _titanOut = false;
    titanPaws.clear();
    _titanBlow(position, 200, 1.5);
    titanMarks.add(TitanMark(position, 200));
    titanLeave = titanLeaveSeconds;
    _hurt = math.max(_hurt, 1.5);
    shake = math.max(shake, .35);
    onEvent?.call('titan-end');
  }

  static const titanLeaveSeconds = .5;

  void _stepTitanMarks(double dt) {
    for (final m in titanMarks) {
      m.age += dt;
    }
    titanMarks.removeWhere((m) => m.age >= TitanMark.life);
  }
}

/// The ring of dust a stomp sends out.
class TitanMark {
  TitanMark(this.position, this.radius);
  static const life = .5;
  final Offset position;
  final double radius;
  double age = 0;
}
