part of 'engine.dart';

/// What makes one cat's pounce unlike another's (docs/REBUILD_DESIGN.md,
/// chapter 7). The finger does the same for all three.
enum CatWay {
  /// 치즈: snaps small foes up on the way and flings them at the next one.
  fling('먹보 던지기', '작은 적을 물어 던진다'),

  /// 구름: stays where it is; one long paw goes out and fetches.
  fetch('긴 앞발', '멀리 있는 살림을 끌어온다'),

  /// 까미: leaves a shadow behind that everyone aims at, until it bursts.
  shade('그림자 놀이', '그림자를 남겨 적을 속인다');

  const CatWay(this.title, this.line);
  final String title, line;
  static CatWay of(int ship) => values[ship.clamp(0, values.length - 1)];
}

/// A small foe on its way out of the cat's mouth.
class FlungFoe {
  FlungFoe(
    this.job,
    this.position,
    this.velocity,
    this.target, [
    this.left = 3,
  ]);
  final FoeJob job;
  Offset position, velocity;
  Foe? target;
  double age = 0;

  /// Foes it can still hit.
  int left;
  final struck = <Foe>{};
}

/// 구름's paw: out to [goal], a short hold, and back with what it caught.
class LongPaw {
  LongPaw(this.goal, this.tip);
  static const out = .1, hold = .05, back = .16;
  static const total = out + hold + back;
  final Offset goal;
  Offset tip;
  double age = 0;
  bool landed = false;
  final held = <HouseKeep>{};
}

/// 까미's shadow, left where the pounce began.
class ShadeCat {
  ShadeCat(this.position, [this.left = life]);
  static const life = 3.0, reach = 30.0, blast = 96.0, most = 12;
  final Offset position;
  double left;

  /// Shots it has swallowed: each makes the burst at the end stronger.
  int eaten = 0;
}

extension CatWays on GameEngine {
  /// How far 구름's paw goes; a hop goes no farther than anybody's.
  static const pawReach = 400.0;
  double get pawFar => pawReach + 80 * growth.print(PawPrint.way);

  CatWay get catWay => CatWay.of(shipIndex);

  /// What the invaders take for the cat.
  Offset get lure => shade?.position ?? position;

  /// Worth fetching from here: a thing in the air or in a thief's claw.
  Iterable<Offset> get fetchable sync* {
    bool near(Offset p) => (p - position).distance <= pawFar;
    for (final k in keeps) {
      if (k.state == KeepState.falling && near(k.position)) yield k.position;
    }
    for (final e in enemies) {
      final arm = e.partKind == 4 && e.prey?.state == KeepState.carried;
      if (!arm && (e.job != FoeJob.thief || e.step == 0)) continue;
      if (e.hp > 0 && !e.retired && near(e.position)) yield e.position;
    }
  }

  // ----------------------------------------------------------------- 치즈

  void _fling() {
    if (mouthful.isEmpty) return;
    final taken = <Foe>{};
    for (final job in mouthful) {
      Foe? best;
      var least = double.infinity;
      for (final e in enemies) {
        if (e.hp <= 0 || e.retired || taken.contains(e)) continue;
        if (!screenRect.contains(e.position)) continue;
        final to = e.position - position;
        // ahead is up the screen; behind only when there is nobody else
        final far = to.distance + (to.dy > 40 ? 300 : 0);
        if (far >= least) continue;
        least = far;
        best = e;
      }
      if (best != null) taken.add(best);
      final way = best == null
          ? _direction(-math.pi / 2 + (taken.length - 1) * .3)
          : _unit(best.position - position);
      // straight out of the mouth
      flung.add(
        FlungFoe(
          job,
          position - const Offset(0, 54),
          way * 720,
          best,
          3 + growth.print(PawPrint.way),
        ),
      );
    }
    mouthful.clear();
    onEvent?.call('fling');
  }

  void _updateFlung(double dt) {
    for (final f in flung) {
      f.age += dt;
      final to = f.target;
      if (to != null && to.hp > 0 && !to.retired && !f.struck.contains(to)) {
        f.velocity = _unit(to.position - f.position) * 720;
      }
      final from = f.position;
      f.position += f.velocity * dt;
      for (final e in [...enemies]) {
        if (e.hp <= 0 || e.retired || f.struck.contains(e)) continue;
        if (_nearLine(e.position, from, f.position) > e.radius + 22) continue;
        f
          ..struck.add(e)
          ..left -= 1;
        if (e.kind != 3 && e.partKind == 0) e.stun = math.max(e.stun, 1.2);
        _hit(e, 120 * waveToughness * damageFactor, 'pounce');
        visuals.emit(CombatCueKind.impact, f.position, radius: 34, amount: 0);
        hitStop = math.max(hitStop, .04);
        shake = math.max(shake, .14);
        onEvent?.call('explosion');
        if (f.left <= 0) break;
      }
    }
    flung.removeWhere(
      (f) =>
          f.left <= 0 ||
          f.age > 1.6 ||
          !fieldRect.inflate(60).contains(f.position),
    );
  }

  // ----------------------------------------------------------------- 구름

  void _sendPaw(Offset goal) {
    longPaw = LongPaw(goal, position);
    pounceGrace = LongPaw.total + .15;
    _hurt = math.max(_hurt, pounceGrace);
    // the finger is far off now: the cat stays, and drifts back under the
    // finger only as the finger itself moves
    final finger = steerTarget;
    _fingerAt = finger;
    _fingerGap = finger == null ? Offset.zero : position - finger;
  }

  /// Where the finger leads, [_fingerGap] taken into account.
  Offset? get _led {
    final finger = steerTarget;
    if (finger == null || _fingerGap == Offset.zero) {
      _fingerGap = Offset.zero;
      return finger;
    }
    final moved = (finger - (_fingerAt ?? finger)).distance;
    _fingerAt = finger;
    final gap = _fingerGap.distance;
    _fingerGap = gap <= moved + 1
        ? Offset.zero
        : _fingerGap * ((gap - moved) / gap);
    return clampToField(finger + _fingerGap);
  }

  void _pawStep(double dt) {
    final p = longPaw;
    if (p == null) return;
    p.age += dt;
    final before = p.tip;
    if (!p.landed) {
      final t = math.min(1.0, p.age / LongPaw.out);
      p.tip = Offset.lerp(position, p.goal, 1 - (1 - t) * (1 - t))!;
      _swipe(before, p.tip, paw: p);
      if (t < 1) return;
      p.landed = true;
      pounceMarks.add(PounceTrace(PounceMark.land, p.goal));
      _afterPounce(p.goal);
      return;
    }
    final t = ((p.age - LongPaw.out - LongPaw.hold) / LongPaw.back).clamp(
      0.0,
      1.0,
    );
    p.tip = Offset.lerp(p.goal, position, t * t)!;
    for (final k in p.held) {
      if (k.state == KeepState.falling) k.position = p.tip;
    }
    if (t >= 1) longPaw = null;
  }

  // ----------------------------------------------------------------- 까미

  void _leaveShade(Offset at) {
    _burstShade();
    // the later the night, the sooner they see through it
    shade = ShadeCat(
      at,
      (ShadeCat.life + growth.print(PawPrint.way)) / (hurry * hurry),
    );
    onEvent?.call('shade');
  }

  void _updateShade(double dt) {
    final s = shade;
    if (s == null) return;
    for (final o in shots) {
      if (!o.hostile || o.kind != 4 || o.life <= 0) continue;
      if ((o.position - s.position).distance > ShadeCat.reach + o.radius) {
        continue;
      }
      o.life = 0;
      s.eaten++;
      pounceMarks.add(PounceTrace(PounceMark.puff, o.position));
    }
    for (final y in yarns) {
      if (!y.back && (y.position - s.position).distance < ShadeCat.reach + 8) {
        _batYarn(y);
      }
    }
    s.left -= dt;
    if (s.left <= 0) _burstShade();
  }

  void _burstShade() {
    final s = shade;
    if (s == null) return;
    shade = null;
    final power = 60 + 14.0 * math.min(ShadeCat.most, s.eaten);
    growthBlast(
      s.position,
      power * waveToughness * damageFactor,
      ShadeCat.blast,
      'pounce',
    );
    pounceMarks.add(PounceTrace(PounceMark.burst, s.position));
    shake = math.max(shake, .14);
    onEvent?.call('shade-burst');
  }
}
