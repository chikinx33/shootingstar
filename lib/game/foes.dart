part of 'engine.dart';

/// What a night elite is up to besides its errand.
enum NightHabit { shadow, dimmer, split, revenge, quilt }

/// The errands of the twelve foes and the chief (docs/REBUILD_DESIGN.md,
/// chapter 9). Difficulty comes from what is mixed, never from the number of
/// shots: at most [shotLimit] are in the air.
extension FoeWork on GameEngine {
  static const shotLimit = 60, foeLimit = 20;

  /// Written into the stage: later waves are sturdier. It never looks at how
  /// strong the craft has become.
  double get waveToughness =>
      threat *
      (sortie != Sortie.house
          ? 1
          : (1 + .03 * math.min(9, stageIndex)) *
                (1 + .11 * math.max(0, _waveId)) *
                (challenge ? 1.2 : 1));

  /// 0 on 1-1, rising to 1 by 1-9: early houses shoot slower and less often.
  double get earlyEase => sortie != Sortie.house
      ? 1
      : ((stage.sector + worldIndex * 2) / 8).clamp(0.0, 1.0);
  double get earlySpeed => .78 + .22 * earlyEase;
  double _wait(double seconds) => seconds * (1.3 - .3 * earlyEase);

  /// A foe is hidden in the dark of the night beyond this distance.
  double get nightSight => squad.flash > 0
      ? 9999
      : (enemies.any((e) => e.habit == NightHabit.dimmer && e.hp > 0)
                ? 105
                : 170) *
            _lighting *
            (1 + .15 * growth.perk(KitPerk.eyes));

  Foe hire(FoeJob job, double x, {Drift drift = Drift.straight}) {
    final hp = job.health * waveToughness;
    return Foe(
        screenOrigin + Offset(x, -44),
        hp,
        0,
        job.radius,
        job.heavy ? 2 : 0,
        role: job.heavy ? content.EnemyRole.bulwark : content.EnemyRole.scout,
      )
      ..job = job
      ..drift = drift
      ..homeX = x
      ..elite = job == FoeJob.chief
      ..act = _wait(1.6)
      ..waveId = _waveId;
  }

  /// A red shot; the sky never holds more than [shotLimit].
  void danger(
    Offset at,
    double angle,
    double speed, {
    double damage = 12,
    bool big = false,
  }) {
    if (shots.where((s) => s.hostile).length >=
        (giantHunt ? GiantFight.shotLimit : shotLimit)) {
      return;
    }
    shots.add(
      Shot(
        at,
        _direction(angle) * (speed * earlySpeed * math.sqrt(hurry)),
        damage,
        4,
        weapon: big ? 'enemy-big' : 'enemy-orb',
        life: 7,
        radius: big ? 9 : 5,
      ),
    );
  }

  void _fan(Offset at, int ways, double step, double speed, {double turn = 0}) {
    final a = _toCat(at) + turn;
    for (var i = 0; i < ways; i++) {
      danger(at, a + (i - (ways - 1) / 2) * step, speed);
    }
    onEvent?.call('enemy-fire');
  }

  /// A closed ring with one way out [gap] radians wide around [open].
  void _ring(Offset at, int ways, double speed, double open, double gap) {
    for (var i = 0; i < ways; i++) {
      final a = open + math.pi * 2 * i / ways;
      final off = math.atan2(math.sin(a - open), math.cos(a - open)).abs();
      if (off < gap / 2) continue;
      danger(at, a, speed);
    }
    onEvent?.call('enemy-fire');
  }

  double _toCat(Offset at) => math.atan2(lure.dy - at.dy, lure.dx - at.dx);

  void _roll(Foe from, Offset at, double speed, {double turn = 0}) {
    if (yarns.where((y) => !y.back && !y.toy).length >= 6) return;
    final a = _toCat(at).clamp(.45, math.pi - .45) + turn;
    yarns.add(YarnBall(at, _direction(a) * (speed * earlySpeed), from: from));
    onEvent?.call('enemy-fire');
  }

  void _beam(Offset at, double angle, {double seconds = .5}) {
    shots.add(
      Shot(
        at,
        _direction(angle) * 1000,
        16,
        23,
        weapon: 'enemy-laser',
        life: seconds,
        radius: 11,
      ),
    );
    onEvent?.call('enemy-fire');
  }

  /// How much of a hit gets through: a thief with its lid shut, a robot
  /// swallowing what comes at its mouth, a night elite under its quilt.
  double foeGuard(Foe e, String source) {
    // the boss's arm is all steel: paws, not guns, make it let go
    if (e.partKind == 4) {
      return const {'pounce', 'swat', 'common-ultimate'}.contains(source)
          ? 2
          : .2;
    }
    if (e.job == null) return 1;
    if (e.habit == NightHabit.quilt && e.habitHits > 0) {
      e.habitHits--;
      return .05;
    }
    if (source == 'swat' || source == 'pounce') return 1;
    if (source == 'common-ultimate') return 1;
    if (e.shut) return .3;
    if (robotGuards(e)) return .15;
    return 1;
  }

  /// The robot faces down and swallows while the cat is in front of it. It
  /// has to breathe out now and then.
  bool robotGuards(Foe e) {
    if (e.job != FoeJob.robot || e.stun > 0 || e.step != 1) return false;
    final to = lure - e.position;
    return to.dy > 0 && to.dx.abs() < to.dy * .75 + 14;
  }

  // -------------------------------------------------------------- one frame

  /// Everything on the field that is not a foe or a plain shot.
  void updateField(double dt) {
    alarmTime = math.max(0, alarmTime - dt);
    for (final l in dangerLines) {
      l.time -= dt;
    }
    dangerLines.removeWhere((l) => l.time <= 0);
    // wind: the finger's point itself is carried off by up to this much
    var wind = Offset.zero;
    for (final e in enemies) {
      if (e.hp > 0 && !e.retired && e.stun <= 0) wind += e.blow;
    }
    if (wind.distance > 105) wind = _unit(wind) * 105;
    gust += (wind - gust) * math.min(1, dt * 3.2);
    if (gust.distance < .3 && wind == Offset.zero) gust = Offset.zero;
    _updateKeeps(dt);
    _updateYarns(dt);
    _updateZones(dt);
  }

  void workFoe(Foe e, double dt) {
    final before = e.position;
    e.age += dt;
    if (e.stun > 0) {
      e.stun -= dt;
      e.blow = Offset.zero;
      e.velocity = Offset.zero;
      return;
    }
    final go =
        dt *
        (e.statusTime > 0 && e.status == 2 ? .55 : 1) *
        (alarmTime > 0 ? 1.5 : 1) *
        hurry;
    switch (e.job!) {
      case FoeJob.dust:
        _dust(e, go);
      case FoeJob.thief:
        _thief(e, go);
      case FoeJob.sprayer:
        _hold(e, .24, go, sway: 34, stay: 16);
        if (_due(e, go, .5)) {
          _fan(e.position + const Offset(0, 22), 3, .2, 215);
          e.act = _wait(2.5);
        }
      case FoeJob.spinner:
        _hold(e, .2, go, sway: 46, stay: 17);
        if (_due(e, go, .6)) {
          _roll(e, e.position + const Offset(0, 30), 165);
          e.act = _wait(2.3);
        }
      case FoeJob.robot:
        _robot(e, go);
      case FoeJob.clipper:
        _clipper(e, go);
      case FoeJob.alarm:
        _hold(e, .28, go, sway: 14, stay: 99);
        if (e.step == 1 && e.tell <= 0) {
          e.tell = 5;
          e.act = 5;
        } else if (e.step == 1) {
          e.act -= dt;
          e.tell = math.max(.01, e.act);
          if (e.act <= 0) {
            alarmTime = 7;
            pickupNotice = '시계가 울렸다! 모두 빨라졌다냥!';
            noticeTime = 1.8;
            shake = math.max(shake, .15);
            onEvent?.call('warning');
            e
              ..step = 9
              ..tell = 0;
          }
        }
      case FoeJob.dryer:
        _dryer(e, go);
      case FoeJob.laundry:
        _hold(e, .3, go, sway: 0, stay: 15);
      case FoeJob.iron:
        _iron(e, go);
      case FoeJob.fixer:
        _fixer(e, go);
      case FoeJob.washer:
        _hold(e, .19, go, sway: 60, stay: 24);
        if (_due(e, go, .7)) {
          e.act = _wait(2.7);
          if (enemies.length < foeLimit) {
            for (final way in const [Drift.left, Drift.right]) {
              enemies.add(
                hire(FoeJob.dust, 0, drift: way)
                  ..position =
                      e.position + Offset(way == Drift.left ? -20 : 20, 26)
                  ..waveId = -1,
              );
            }
            onEvent?.call('enemy-fire');
          }
        }
      case FoeJob.chief:
        _chief(e, go);
    }
    _nightHabit(e, dt);
    if (e.retired) return;
    if (dt > 0) e.velocity = (e.position - before) / dt;
  }

  /// Comes down to its place, sways there and flies off after [stay].
  void _hold(
    Foe e,
    double at,
    double dt, {
    required double sway,
    required double stay,
  }) {
    if (e.step == 9 || e.age > stay) {
      e
        ..step = 9
        ..tell = 0
        ..blow = Offset.zero
        ..position += Offset(0, -190 * dt);
      if (e.position.dy < screenRect.top - 60) _slip(e);
      return;
    }
    final y = screenRect.top + viewportHeight * at;
    if (e.step == 0) {
      final left = y - e.position.dy;
      e.position += Offset(0, math.min(left, (left * 3 + 40) * dt));
      if (left < 3) {
        e
          ..step = 1
          ..phase = 0;
      }
      return;
    }
    if (sway > 0) {
      e.position = Offset(
        (screenOrigin.dx + e.homeX + math.sin(e.phase * .9) * sway).clamp(
          screenRect.left + 24,
          screenRect.right - 24,
        ),
        e.position.dy,
      );
    }
  }

  /// Counts down to the next act, showing it [windup] ahead.
  bool _due(Foe e, double dt, double windup) {
    if (e.step != 1) return false;
    e.act -= dt;
    e.tell = e.act < windup && e.act > 0 ? e.act : 0;
    return e.act <= 0;
  }

  /// Gone off the screen. A few bags of dust blowing past do not spoil a wave.
  void _slip(Foe e) {
    e.retired = true;
    _missedOne(e);
    final n = _slipped[e.waveId] =
        (_slipped[e.waveId] ?? 0) + (e.job == FoeJob.dust ? 1 : 4);
    if (n >= 4) _leakedWaves.add(e.waveId);
  }

  void _dust(Foe e, double dt) {
    var x = e.position.dx;
    switch (e.drift) {
      case Drift.straight:
        break;
      case Drift.snake:
        x = screenOrigin.dx + e.homeX + math.sin(e.age * 2.4) * 66;
      case Drift.right:
        x += 82 * dt;
      case Drift.left:
        x -= 82 * dt;
    }
    e.position = Offset(x, e.position.dy + 128 * dt);
    if (!fieldRect.inflate(50).contains(e.position)) _slip(e);
  }

  void _thief(Foe e, double dt) {
    final prey = e.prey;
    switch (e.step) {
      case 0:
        if (prey == null || prey.state != KeepState.home) {
          HouseKeep? best;
          for (final k in keeps) {
            if (k.state != KeepState.home ||
                enemies.any(
                  (o) =>
                      !identical(o, e) &&
                      o.hp > 0 &&
                      !o.retired &&
                      identical(o.prey, k),
                )) {
              continue;
            }
            final d = (k.position.dx - e.position.dx).abs();
            if (best == null || d < (best.position.dx - e.position.dx).abs()) {
              best = k;
            }
          }
          e.prey = best;
          if (best == null) {
            final y = screenRect.top + viewportHeight * .3;
            e.position += Offset(
              math.cos(e.age * 1.4) * 40 * dt,
              e.age > 8 ? -190 * dt : math.max(0, y - e.position.dy) * 2 * dt,
            );
            if (e.position.dy < screenRect.top - 60) _slip(e);
            return;
          }
        }
        final to = keepHome(e.prey!) - const Offset(0, 46) - e.position;
        final step = 205 * dt;
        if (to.distance <= step) {
          e
            ..position += to
            ..step = 1
            ..act = 1.5;
          onEvent?.call('warning');
        } else {
          e.position += _unit(to) * step;
        }
      case 1:
        if (prey == null || prey.state != KeepState.home) {
          e.step = 0;
          return;
        }
        e.act -= dt;
        e.tell = math.max(0, e.act);
        if (e.act > 0) return;
        prey.state = KeepState.carried;
        e
          ..step = 2
          ..tell = 0;
      case 2:
        e.position += Offset(
          math.sin(e.age * 3) * 40 * dt,
          -(viewportHeight - 60) / 6 * dt,
        );
        prey?.position = e.position + const Offset(0, 46);
        if (e.position.dy > screenRect.top - 50) return;
        prey?.state = KeepState.stolen;
        if (prey != null) {
          keepsLost++;
          pickupNotice = prey.keep.lost;
          noticeTime = 1.6;
          onEvent?.call('warning');
        }
        _slip(e);
      case 3:
        // home to the den with its loot; seen, it turns and runs
        e.position += Offset(math.sin(e.age * 3) * 40 * dt, 150 * dt);
        prey?.position = e.position + const Offset(0, 46);
        if (e.position.dy > screenRect.top + viewportHeight * .42) e.step = 2;
    }
  }

  void _robot(Foe e, double dt) {
    final top = screenRect.top;
    if (e.age > 19) {
      e.position += Offset(0, 150 * dt);
      if (e.position.dy > screenRect.bottom + 50) _slip(e);
      return;
    }
    if (e.position.dy < top + viewportHeight * .36) {
      e.position += Offset(0, 95 * dt);
    } else {
      e.position += Offset(
        (lure.dx - e.position.dx).clamp(-34.0, 34.0) * dt,
        9 * dt,
      );
    }
    // step 1 swallows, step 2 breathes out
    if (e.step == 0) {
      e
        ..step = 1
        ..act = 3.2;
    }
    e.act -= dt;
    if (e.act > 0) return;
    e
      ..step = e.step == 1 ? 2 : 1
      ..act = e.step == 1 ? 2.8 : 2.2;
  }

  void _clipper(Foe e, double dt) {
    final top = screenRect.top;
    switch (e.step) {
      case 0: // to its place above
        final left = top + 96 - e.position.dy;
        e.position += Offset(0, math.min(left, 260 * dt));
        if (left < 2) {
          e
            ..step = 1
            ..act = .5
            ..targetPoint = Offset(
              lure.dx.clamp(screenRect.left + 30, screenRect.right - 30),
              0,
            );
        }
      case 1: // lines up, then shows the line
        final dx = e.targetPoint!.dx - e.position.dx;
        e.position += Offset(dx.clamp(-520 * dt, 520 * dt), 0);
        e.act -= dt;
        if (e.act > 0 || dx.abs() > 2) return;
        e
          ..step = 2
          ..act = _wait(.75);
        dangerLines.add(DangerLine(e.position, math.pi / 2, e.act));
        onEvent?.call('enemy-charge');
      case 2:
        e.act -= dt;
        e.tell = math.max(0, e.act);
        if (e.act <= 0) e.step = 3;
      case 3:
        e.position += Offset(0, 860 * dt);
        if (e.position.dy < screenRect.bottom + 60) return;
        e.generation++;
        if (e.generation >= 3) return _slip(e);
        e
          ..step = 0
          ..position = Offset(e.position.dx, top - 44);
    }
  }

  void _dryer(Foe e, double dt) {
    final right = e.homeX > 210;
    final hold = Offset(right ? 384 : 36, viewportHeight * .42) + screenOrigin;
    if (e.age > 18 || e.step == 9) {
      e
        ..step = 9
        ..blow = Offset.zero
        ..tell = 0
        ..position += Offset((right ? 170 : -170) * dt, 0);
      if (!fieldRect.inflate(50).contains(e.position)) _slip(e);
      return;
    }
    if (e.step == 0) {
      final to = hold - e.position;
      final step = 240 * dt;
      e.position += to.distance <= step ? to : _unit(to) * step;
      if (to.distance <= step) {
        e
          ..step = 1
          ..act = .8;
      }
      return;
    }
    // step 1 winds up, step 2 blows
    e.act -= dt;
    e.tell = e.step == 1 && e.act < .8 ? math.max(0, e.act) : 0;
    if (e.act > 0) return;
    if (e.step == 1) {
      e
        ..step = 2
        ..act = 2.6
        ..blow = Offset(right ? -100 : 100, 0);
      onEvent?.call('enemy-fire');
    } else {
      e
        ..step = 1
        ..act = _wait(1.8)
        ..blow = Offset.zero;
    }
  }

  void _iron(Foe e, double dt) {
    final at = screenOrigin + Offset(e.homeX, viewportHeight * .72);
    switch (e.step) {
      case 0:
        zones.add(DangerZone(ZoneKind.lid, at, 44, 1.1, .25));
        e
          ..step = 1
          ..act = 1.0;
      case 1:
        e.act -= dt;
        if (e.act > 0) return;
        e.position += Offset(0, 1500 * dt);
        if (e.position.dy < at.dy) return;
        e
          ..position = at
          ..step = 2
          ..act = _wait(2.2);
        shake = math.max(shake, .15);
      case 2:
        e.act -= dt;
        if (e.act <= 0) {
          e.act = _wait(3.4);
          zones.add(DangerZone(ZoneKind.steam, e.position, 78, .9, .7));
        }
        if (e.age > 20) e.step = 9;
      default:
        e.position += Offset(0, -420 * dt);
        if (e.position.dy < screenRect.top - 60) _slip(e);
    }
  }

  void _fixer(Foe e, double dt) {
    if (e.age > 18) {
      e
        ..step = 9
        ..partner = null
        ..position += Offset(0, -190 * dt);
      if (e.position.dy < screenRect.top - 60) _slip(e);
      return;
    }
    e.act -= dt;
    final old = e.partner;
    if (old == null || old.hp <= 0 || old.retired) {
      Foe? best;
      for (final o in enemies) {
        if (o.job == null ||
            o.job == FoeJob.dust ||
            o.job == FoeJob.fixer ||
            o.hp <= 0 ||
            o.retired) {
          continue;
        }
        if (best == null || o.maxHp > best.maxHp) best = o;
      }
      e.partner = best;
    }
    final to = e.partner;
    final goal = to == null
        ? screenOrigin + Offset(e.homeX, viewportHeight * .16)
        : Offset(
            (to.position.dx +
                    (to.position.dx > screenRect.center.dx ? -130 : 130))
                .clamp(screenRect.left + 24, screenRect.right - 24),
            (to.position.dy - 40).clamp(
              screenRect.top + 90,
              screenRect.top + viewportHeight * .6,
            ),
          );
    final d = goal - e.position;
    e.position += _unit(d) * math.min(d.distance, 130 * dt);
    e.step = 1;
    if (to == null || e.act > 0) return;
    // flying through the cable cuts it for a while
    if (_nearLine(position, e.position, to.position) < 20) {
      return _cutCable(e);
    }
    to.hp = math.min(to.maxHp, to.hp + to.maxHp * .07 * dt);
  }

  void _cutCable(Foe e) {
    e.act = 3.5;
    visuals.emit(CombatCueKind.impact, position, radius: 24, amount: 0);
    onEvent?.call('swat');
  }

  double _nearLine(Offset p, Offset a, Offset b) {
    final ab = b - a, l = ab.distanceSquared;
    if (l < 1) return (p - a).distance;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / l).clamp(
      0.0,
      1.0,
    );
    return (a + ab * t - p).distance;
  }

  /// The big canister: two aimed bursts, then it draws a deep breath that
  /// pulls the cat in and blows everything out again.
  void _chief(Foe e, double dt) {
    _hold(e, .2, dt, sway: 100, stay: 26);
    if (e.step != 1) return;
    e.act -= dt;
    e.tell = e.act < .5 ? math.max(0, e.act) : 0;
    final mouth = e.position + const Offset(0, 40);
    if (e.elitePattern == 2) {
      final to = e.position - position;
      e.blow = _unit(to) * 105;
    }
    if (e.act > 0) return;
    switch (e.elitePattern) {
      case 0 || 1:
        _fan(mouth, 5, .22, 220, turn: e.elitePattern == 0 ? 0 : .11);
        e
          ..elitePattern = e.elitePattern + 1
          ..act = e.elitePattern == 1 ? _wait(1.3) : 2.0;
        if (e.elitePattern == 2) onEvent?.call('enemy-charge');
      default:
        e
          ..elitePattern = 0
          ..blow = Offset.zero
          ..act = _wait(2);
        _fan(mouth, 9, .27, 190);
        _roll(e, mouth, 175);
    }
  }

  void _nightHabit(Foe e, double dt) {
    if (e.habit != NightHabit.shadow || e.step != 1) return;
    e.habitClock += dt;
    if (e.habitClock < 3) return;
    e.habitClock = 0;
    visuals.emit(CombatCueKind.pickup, e.position, radius: 40);
    e.homeX = 420 - e.homeX + (e.homeX > 180 && e.homeX < 240 ? 110 : 0);
    e.homeX = e.homeX.clamp(50, 370);
    e.position = Offset(screenOrigin.dx + e.homeX, e.position.dy);
  }

  /// What a fallen foe leaves behind.
  void foeFell(Foe e) {
    if (e.prey != null && e.prey!.state == KeepState.carried) {
      _dropKeep(e.prey, e.prey!.position);
    }
    if (e.partKind == 3) _wornFell(e);
    switch (e.habit) {
      case NightHabit.split:
        for (final side in const [-34.0, 34.0]) {
          final half = hire(e.job == FoeJob.chief ? FoeJob.robot : e.job!, 0)
            ..homeX = (e.position.dx - screenOrigin.dx + side).clamp(30, 390)
            ..position = e.position + Offset(side, 0)
            ..waveId = e.waveId
            ..step = 1
            ..age = 6;
          half.hp = half.maxHp = e.maxHp * (e.elite ? .12 : .35);
          enemies.add(half);
        }
      case NightHabit.revenge:
        for (final turn in const [-.6, 0.0, .6]) {
          _roll(e, e.position, 170, turn: turn);
        }
      default:
        break;
    }
  }
}
