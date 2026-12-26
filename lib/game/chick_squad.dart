part of 'engine.dart';

/// One deployed chick card: its kind and how far the player raised it.
class ChickLoadout {
  const ChickLoadout(
    this.kind, {
    this.level = 1,
    this.rank = 0,
    this.awakePower = 0,
    this.awakeCooldown = 0,
  });
  final int kind, level, rank;
  final double awakePower, awakeCooldown;
}

enum ChickState { waiting, tail }

/// Something a chick leaves the tail for.
class ChickTrip {
  /// Off to a falling thing and back to the cat with it.
  ChickTrip.fetch(HouseKeep this.keep) : goal = null;

  /// After the cat, to where it pounced.
  ChickTrip.follow(Offset this.goal) : keep = null;
  final HouseKeep? keep;
  final Offset? goal;
  bool loaded = false;
  final bitten = <Foe>{};
}

class Chick {
  Chick(this.spec, this.position);
  final ChickLoadout spec;
  Offset position;
  ChickState state = ChickState.waiting;

  /// Waiting chicks keep their spot on screen (offset from the camera).
  Offset anchor = Offset.zero;

  /// 0..1 rescue gauge (kept while the craft is away).
  double rescue = 0;
  bool inReach = false;

  /// Seconds until it is fit for its next job; its shout, its hop and its
  /// fright (the cat was hurt) fading out.
  double rest = 0, cry = 0, fright = 0;
  ChickTrip? trip;
  int get kind => spec.kind;
  ChickJob get job => ChickJob.of(spec.kind);
}

/// A look that turned a red shot into yarn.
class ChickGlare {
  ChickGlare(this.from, this.to);
  static const life = .22;
  final Offset from, to;
  double age = 0;
}

/// A spot where everything has grown drowsy.
class ChickNap {
  ChickNap(this.at, this.radius, this.life) : total = life;
  final Offset at;
  final double radius, total;
  double life;
}

/// The chicks (docs/REBUILD_DESIGN.md, chapter 8). The run starts without
/// them: each hangs from a cloud parachute waving an SOS flag, and flying
/// near one (reach 110) for 1.5 s frees it. Freed chicks trail the craft.
/// They never shoot and never stop a shot; each has one job it does by
/// itself and one it adds to every pounce ([ChickJob]).
class ChickSquad {
  ChickSquad(this.roster);
  final List<ChickLoadout> roster;
  final List<Chick> chicks = [];

  /// Tail order (rescued chicks, front first).
  final List<Chick> tail = [];

  /// The craft's recent path, newest first (spaced about 3 px).
  final List<Offset> trail = [];
  final glares = <ChickGlare>[];
  final naps = <ChickNap>[];
  int released = 0;

  /// How often this flight went by the nest: stronger, and sooner again.
  int trained = 0;
  double clock = 0;

  /// Seconds left of the cheering, of the bandage that takes one blow, and
  /// of the light over the whole field.
  double cheer = 0, bandage = 0, flash = 0;

  /// Jobs done this run, by kind (tests and the pace check).
  final done = <ChickJob, int>{};

  /// Seconds before the first chick appears, then between chicks.
  static const firstAt = 10.0, every = 25.0;
  static const reach = 110.0, rescueSeconds = 1.5;
  static const clear = 60.0, spacing = 34.0;
  static const cryTime = .8, frightTime = .6, warnAhead = 2.4;

  Chick? of(ChickJob job) {
    for (final c in tail) {
      if (c.job == job) return c;
    }
    return null;
  }
}

extension ChickSquadCombat on GameEngine {
  /// Raised chicks do a little more, and are fit again a little sooner.
  double _chickMight(Chick c) =>
      (1 +
          math.min(.4, (c.spec.level - 1) * .01) +
          c.spec.rank * .06 +
          c.spec.awakePower.clamp(0, .18)) *
      (1 + squad.trained * .3);
  double _chickPace(Chick c) =>
      (1 + math.min(.4, (c.spec.level - 1) * .01) + c.spec.rank * .06) *
      (1 + squad.trained * .5) /
      (1 - c.spec.awakeCooldown.clamp(0, .12));

  void _updateChicks(double dt) {
    final s = squad;
    if (s.roster.isEmpty) return;
    s
      ..clock += dt
      ..cheer = math.max(0, s.cheer - dt)
      ..bandage = math.max(0, s.bandage - dt)
      ..flash = math.max(0, s.flash - dt);
    _recordTrail();
    // a deployed card appears to be rescued
    while (s.released < s.roster.length &&
        s.clock >= ChickSquad.firstAt + s.released * ChickSquad.every) {
      final c = Chick(s.roster[s.released++], position)
        ..anchor = Offset(
          70 + random.nextDouble() * 280,
          viewportHeight * (.28 + random.nextDouble() * .3),
        );
      c.position = camera + c.anchor;
      s.chicks.add(c);
    }
    for (final c in s.chicks) {
      c
        ..cry = math.max(0, c.cry - dt)
        ..fright = math.max(0, c.fright - dt)
        ..rest = math.max(0, c.rest - dt);
      if (c.state == ChickState.waiting) _waitForRescue(c, dt);
    }
    _placeTail(dt);
    for (final c in s.tail) {
      if (c.trip == null && c.rest <= 0) _chickLooksAround(c);
    }
    deck?.thrift = 1 - _tinkering;
    _updateNaps(dt);
    for (final g in s.glares) {
      g.age += dt;
    }
    s.glares.removeWhere((g) => g.age >= ChickGlare.life);
  }

  /// Tests and developer battles: every deployed card joins the tail at once
  /// (at [at], default the craft), skipping the rescue.
  void seatChicks({Offset? at}) {
    final s = squad;
    while (s.released < s.roster.length) {
      final c = Chick(s.roster[s.released++], at ?? position)
        ..state = ChickState.tail;
      s.chicks.add(c);
      s.tail.add(c);
    }
    s.clock = math.max(
      s.clock,
      ChickSquad.firstAt + s.roster.length * ChickSquad.every,
    );
  }

  void _recordTrail() {
    final t = squad.trail;
    if (t.isEmpty || (t.first - position).distance >= 3) {
      t.insert(0, position);
      final need = (squad.tail.length + 3) * ChickSquad.spacing / 3 + 20;
      while (t.length > math.max(40, need)) {
        t.removeLast();
      }
    }
  }

  /// Tail chick i sits i spacings behind the first, which keeps clear of the
  /// craft, along the recorded path. One left behind flutters after it.
  void _placeTail(double dt) {
    final t = squad.trail;
    for (var i = 0; i < squad.tail.length; i++) {
      final c = squad.tail[i];
      if (c.trip != null) {
        _chickTravels(c, dt);
        continue;
      }
      final want = ChickSquad.clear + i * ChickSquad.spacing;
      var walked = 0.0;
      var at = t.isEmpty ? position : t.last;
      var prev = position;
      for (final p in t) {
        final step = (p - prev).distance;
        if (walked + step >= want && step > 0) {
          at = Offset.lerp(prev, p, (want - walked) / step)!;
          break;
        }
        walked += step;
        prev = p;
        at = p;
      }
      // where the path doubles back under the craft it steps out to its side
      final off = at - position, side = Offset(i.isEven ? -.66 : .66, .75);
      if (off.distance < ChickSquad.clear * .85) {
        at =
            position +
            (off.distance < 20 ? side : _unit(off + side * 20)) *
                (ChickSquad.clear + i * 6);
      }
      final to = at - c.position, step = 900 * dt;
      c.position += to.distance > 60 && step < to.distance * .6
          ? _unit(to) * step
          : to * .6;
    }
  }

  void _waitForRescue(Chick c, double dt) {
    // house stages: it hangs at its spot on screen (the camera only pans)
    if (screenMode) c.position = camera + c.anchor;
    c.inReach = (c.position - position).distance <= ChickSquad.reach;
    if (!c.inReach) return;
    c.rescue = math.min(1, c.rescue + dt / ChickSquad.rescueSeconds);
    if (c.rescue < 1) return;
    _chickJoins(c);
    visuals.emit(CombatCueKind.heal, c.position, source: 'chick', radius: 34);
    pickupNotice = c.job.hello;
    noticeTime = 2;
    onEvent?.call('pet');
  }

  void _chickJoins(Chick c) {
    c
      ..state = ChickState.tail
      ..rescue = 0
      ..inReach = false
      ..rest = .5;
    squad.tail.add(c);
  }

  /// The chick shouts, hops and counts one job done.
  void _chickHelps(Chick c) {
    c.cry = ChickSquad.cryTime;
    squad.done[c.job] = (squad.done[c.job] ?? 0) + 1;
    onEvent?.call('pet');
  }

  void _chickTires(Chick c) => c.rest = c.job.rest / _chickPace(c);

  // -------------------------------------------------- what it does by itself

  void _chickLooksAround(Chick c) {
    if (fork != null) return;
    switch (c.job) {
      case ChickJob.deliver:
        // only what the cat is not about to catch itself
        for (final k in keeps) {
          if (k.state != KeepState.falling || _held(k)) continue;
          if ((k.position - position).distance < 90) continue;
          c.trip = ChickTrip.fetch(k);
          _chickTires(c);
          return _chickHelps(c);
        }
      case ChickJob.grumpy:
        if (_glare(c, position, 210, 1) > 0) {
          _chickTires(c);
          _chickHelps(c);
        }
      default:
        break;
    }
  }

  bool _held(HouseKeep k) =>
      (longPaw?.held.contains(k) ?? false) ||
      squad.tail.any((c) => identical(c.trip?.keep, k));

  void _chickTravels(Chick c, double dt) {
    final trip = c.trip!;
    final keep = trip.keep;
    if (keep != null) {
      if (keep.state != KeepState.falling) {
        c.trip = null;
        return;
      }
      final to = (trip.loaded ? position : keep.position) - c.position;
      final step = (trip.loaded ? 420 : 640) * dt;
      c.position += to.distance <= step ? to : _unit(to) * step;
      if (!trip.loaded && to.distance <= step + 8) trip.loaded = true;
      // its feet hold on to it until the cat has it
      if (trip.loaded) keep.position = c.position + const Offset(0, 22);
      return;
    }
    final to = trip.goal! - c.position, step = 1300 * dt;
    final from = c.position;
    c.position += to.distance <= step ? to : _unit(to) * step;
    for (final y in yarns) {
      if (!y.back && _nearLine(y.position, from, c.position) < 34) _batYarn(y);
    }
    for (final e in [...enemies]) {
      if (e.hp <= 0 || e.retired || trip.bitten.contains(e)) continue;
      if (_nearLine(e.position, from, c.position) > e.radius + 22) continue;
      trip.bitten.add(e);
      if (e.kind != 3 && e.partKind == 0) e.stun = math.max(e.stun, .6);
      pounceMarks.add(PounceTrace(PounceMark.claw, e.position));
      _hit(e, 60 * waveToughness * damageFactor * _chickMight(c), 'pounce');
    }
    if (to.distance <= step) c.trip = null;
  }

  /// Turns up to [most] red shots within [reach] of [at] into toy yarn.
  int _glare(Chick c, Offset at, double reach, int most) {
    final near =
        [
          for (final s in shots)
            if (s.hostile &&
                s.kind == 4 &&
                s.life > 0 &&
                (s.position - at).distance < reach &&
                // one that has flown past is nobody's worry
                (s.position - at).dx * s.velocity.dx +
                        (s.position - at).dy * s.velocity.dy <
                    0)
              s,
        ]..sort(
          (a, b) =>
              (a.position - at).distance.compareTo((b.position - at).distance),
        );
    for (final s in near.take(most)) {
      s.life = 0;
      yarns.add(YarnBall(s.position, s.velocity * .3, toy: true));
      squad.glares.add(ChickGlare(c.position, s.position));
    }
    return math.min(near.length, most);
  }

  /// Every foe of the wave is gone and none got away.
  void _chicksSawItClean() {
    final c = squad.of(ChickJob.nurse);
    if (c == null || c.rest > 0 || hp >= maxHp) return;
    hp = math.min(maxHp, hp + maxHp * .1 * _chickMight(c));
    visuals.emit(CombatCueKind.heal, position, source: 'chick', radius: 40);
    _chickTires(c);
    _chickHelps(c);
  }

  /// A new wave sets out.
  void _chicksSeeThemCome() {
    final c = squad.of(ChickJob.cheer);
    if (c == null) return;
    squad.cheer = 5 * _chickMight(c);
    _chickHelps(c);
  }

  /// The errand waits a moment so that even its first ones are pointed out.
  double _sentryLead(List<Entry> line) {
    if (squad.of(ChickJob.scout) == null) return 0;
    final first = line.where(
      (e) => e.job != FoeJob.dust && e.job != FoeJob.laundry,
    );
    return first.isEmpty ? 0 : math.max(0, 1.3 - first.first.at);
  }

  /// Where the next intruders will come in, and how soon (0..1, 1 = now).
  Iterable<({FoeJob job, double x, double near})> get sentryMarks sync* {
    final c = squad.of(ChickJob.scout);
    if (c == null || fork != null || boss != null) return;
    final ahead = ChickSquad.warnAhead * _chickMight(c);
    for (final e in _pending) {
      final left = e.at - _waveTimer;
      if (left > ahead) break;
      if (e.job == FoeJob.dust || e.job == FoeJob.laundry) continue;
      yield (
        job: e.job,
        x: e.x.clamp(24.0, 396.0),
        near: (1 - left / ahead).clamp(0.0, 1.0),
      );
    }
  }

  /// How much longer the cat can crouch, and how much sooner it can pounce.
  double get _drowsing {
    final c = squad.of(ChickJob.sleepy);
    return c == null ? 1 : 1 + .7 * _chickMight(c);
  }

  double get _copying {
    final c = squad.of(ChickJob.copycat);
    return c == null ? 1 : 1 + .3 * _chickMight(c);
  }

  /// The part of a price the tinker talks away.
  double get _tinkering {
    final c = squad.of(ChickJob.tinker);
    return c == null ? 0 : math.min(.5, .3 * _chickMight(c));
  }

  double get _lighting {
    final c = squad.of(ChickJob.glow);
    return c == null ? 1 : 1 + .6 * _chickMight(c);
  }

  double get cheerPower {
    final c = squad.cheer > 0 ? squad.of(ChickJob.cheer) : null;
    return c == null ? 1 : 1 + .2 * _chickMight(c);
  }

  // ------------------------------------------------- what it adds to a pounce

  /// The cat (or its long paw) has just landed [at].
  void _chicksPounce(Offset at) {
    for (final c in squad.tail) {
      if (c.trip != null) continue;
      final might = _chickMight(c);
      var did = true;
      switch (c.job) {
        case ChickJob.deliver:
          did = false;
          for (var i = 0; i < crystals.length; i++) {
            final p = crystals[i];
            if (screenRect.contains(p)) {
              crystals[i] = p + (position - p) * .82;
              did = true;
            }
          }
        case ChickJob.nurse:
          squad.bandage = 1.4 * might;
        case ChickJob.scout:
          final e = _whistledAt(at);
          did = e != null;
          if (e != null) {
            e.stun = math.max(e.stun, 2 * might);
            squad.glares.add(ChickGlare(c.position, e.position));
          }
        case ChickJob.grumpy:
          did = _glare(c, at, 190, 3) > 0;
        case ChickJob.sleepy:
          squad.naps.add(ChickNap(at, 120, 1.8 * might));
        case ChickJob.cheer:
          squad.cheer = math.max(squad.cheer, 2 * might);
        case ChickJob.tinker:
          var left = 3;
          for (final e in _bitten) {
            if (left-- <= 0) break;
            crystals.add(ExperienceCrystal.at(e.position, 28 * might));
          }
          did = _bitten.isNotEmpty;
        case ChickJob.glow:
          squad.flash = 1.2 * might;
          for (final e in enemies) {
            if (e.hp <= 0 || e.kind == 3 || e.partKind != 0) continue;
            if (screenRect.contains(e.position)) {
              e.stun = math.max(e.stun, .5 * might);
            }
          }
        case ChickJob.copycat:
          c.trip = ChickTrip.follow(at);
      }
      if (did) _chickHelps(c);
    }
  }

  /// The thief that has got the farthest, or whoever is nearest.
  Foe? _whistledAt(Offset at) {
    Foe? best;
    var worth = double.negativeInfinity;
    for (final e in enemies) {
      if (e.hp <= 0 || e.retired || e.kind == 3 || e.partKind != 0) continue;
      if (e.job == FoeJob.dust || !screenRect.contains(e.position)) continue;
      final v =
          (e.job == FoeJob.thief ? 2000 + e.step * 1000 : 0) -
          (e.position - at).distance;
      if (v <= worth) continue;
      worth = v;
      best = e;
    }
    return best;
  }

  void _updateNaps(double dt) {
    final s = squad;
    for (final n in s.naps) {
      n.life -= dt;
      for (final e in enemies) {
        if (e.hp <= 0 || e.retired) continue;
        if ((e.position - n.at).distance > n.radius + e.radius) continue;
        e
          ..status = 2
          ..statusTime = math.max(e.statusTime, .3);
      }
      for (final b in shots) {
        if (!b.hostile || b.kind != 4 || b.velocity.distance < 60) continue;
        if ((b.position - n.at).distance < n.radius) {
          b.velocity *= math.pow(.12, dt).toDouble();
        }
      }
    }
    s.naps.removeWhere((n) => n.life <= 0);
  }

  /// The nurse's bandage takes this blow instead of the cat.
  bool _bandaged() {
    if (squad.bandage <= 0) return false;
    squad.bandage = 0;
    _hurt = hurtGuardSeconds;
    visuals.emit(CombatCueKind.shield, position, radius: 48);
    onEvent?.call('shield');
    return true;
  }

  void _chicksTakeFright() {
    for (final c in squad.tail) {
      c.fright = ChickSquad.frightTime;
    }
  }
}
