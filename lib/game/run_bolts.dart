part of 'engine.dart';

/// The parts of a flight at work. Every shot carries its [RunPart]: how it
/// moves comes from the part's travel, what it does to a foe from the part's
/// effect, and its changes bend both. Fused parts need no code of their own.
extension RunBolts on GameEngine {
  double _runEvery(RunKind k) => switch (k) {
    RunKind.vulcan => .5,
    RunKind.fish => 1.5,
    RunKind.mortar => 2.0,
    RunKind.paw => 5.0,
    RunKind.yarn => 2.2,
    RunKind.laser => 3.8,
    RunKind.crescent => 2.1,
    RunKind.ball => 4.2,
    RunKind.zap => 1.7,
  };

  /// Damage of one hit before the changes. A part from the hangar is as good
  /// as it is there; the rest grow with the craft.
  double _runDamage(RunKind k) {
    final base = switch (k) {
      RunKind.vulcan => 5.0,
      RunKind.fish => 17.0,
      RunKind.mortar => 24.0,
      RunKind.paw => 8.0,
      RunKind.yarn => 15.0,
      RunKind.laser => 8.5,
      RunKind.crescent => 12.0,
      RunKind.ball => 10.0,
      RunKind.zap => 14.0,
    };
    var v = base * damageFactor;
    final part = k.bay == null ? null : moduleLoadout?.parts[k.bay];
    if (part != null) {
      // what its level and rank in the hangar add to a plain one
      final now = resolvePartStats(part, mountProfile(k.bay!));
      final plain = resolvePartStats(
        OwnedModulePart('plain', part.partId, 1),
        mountProfile(k.bay!),
      );
      if (plain.damage > 0 && plain.fireRate > 0) {
        v *= now.damage * now.fireRate / (plain.damage * plain.fireRate);
      }
    }
    return v;
  }

  double _runPower(RunPart p, {bool strong = false}) =>
      _runDamage(p.travel) *
      (p.merged ? 1.9 : 1) *
      math.pow(1.3, p.count(RunMod.big)) *
      (strong ? 3 : 1);

  double _runSize(RunPart p) =>
      areaFactor * math.pow(1.35, p.count(RunMod.big)).toDouble();

  void _stepRunParts(double dt) {
    final d = deck!;
    _stepHabits(dt);
    d.tied.updateAll((_, v) => v - dt);
    d.tied.removeWhere((e, v) => v <= 0 || e.hp <= 0 || e.retired);
    d.soreClock -= dt;
    if (d.soreClock <= 0) {
      d.soreClock = .4;
      for (final e in d.sore.keys.toList()) {
        final s = d.sore[e]!;
        if (s.time <= 0 || e.hp <= 0 || e.retired) {
          d.sore.remove(e);
          continue;
        }
        d.sore[e] = (time: s.time - .4, dps: s.dps, source: s.source);
        _hit(e, s.dps * .4, s.source);
      }
    }
    for (final p in d.parts) {
      p.wait -= dt;
      if (p.wait <= 0) {
        final fired = _fireRun(p);
        p.wait = fired
            ? _runEvery(p.travel) *
                  cooldownFactor /
                  math.pow(1.4, p.count(RunMod.fast))
            : .25;
      }
      if (p.legend != null) _stepLegend(p, dt);
    }
  }

  PawFx _bolt(
    RunPart p,
    String kind,
    Offset at,
    Offset velocity, {
    required double radius,
    required double life,
    required double damage,
  }) {
    final fx = PawFx(kind, at, velocity: velocity)
      ..part = p
      ..source = p.travel.source
      ..radius = radius
      ..life = life
      ..damage = damage
      ..pierce = 3 * p.count(RunMod.pierce)
      ..bounce = 2 * p.count(RunMod.bounce);
    if (pawFx.length < 220) pawFx.add(fx);
    return fx;
  }

  Foe? _nearestFoe(Offset at, double reach, {bool Function(Foe)? but}) {
    Foe? best;
    var near = reach;
    for (final e in enemies) {
      if (!_pawCanHit(e) || (but?.call(e) ?? false)) continue;
      final d = (e.position - at).distance - e.radius;
      if (d < near) {
        near = d;
        best = e;
      }
    }
    return best;
  }

  /// One go of [p]; false when there is nothing to aim at yet.
  bool _fireRun(RunPart p) {
    if (!enemies.any(_pawCanHit)) return false;
    p.volley++;
    final strong = p.has(RunMod.fifth) && p.volley % 5 == 0;
    final damage = _runPower(p, strong: strong);
    final size = _runSize(p) * (strong ? 1.3 : 1);
    final more = p.count(RunMod.more);
    final nose = position + const Offset(0, -30);
    switch (p.travel) {
      case RunKind.vulcan:
        final target = _nearestFoe(nose, 420);
        var a = target == null
            ? 0.0
            : math.atan2(
                target.position.dx - nose.dx,
                nose.dy - target.position.dy,
              );
        a = a.clamp(-.5, .5);
        final n = 3 + 2 * more;
        for (var i = 0; i < n; i++) {
          final t = a + (i - (n - 1) / 2) * .13;
          _bolt(
            p,
            'pellet',
            nose + Offset((i - (n - 1) / 2) * 7, 0),
            Offset(math.sin(t), -math.cos(t)) * 620,
            radius: 6 * size,
            life: 1.0,
            damage: damage,
          );
        }
        onEvent?.call('shoot');
      case RunKind.fish:
        for (var i = 0; i < 2 + more; i++) {
          final side = i.isEven ? -1.0 : 1.0;
          _bolt(
            p,
            'fish',
            position + Offset(side * 22, -4),
            Offset(side * 150, -170),
            radius: 9 * size,
            life: 3,
            damage: damage,
          );
        }
        onEvent?.call('missile');
      case RunKind.mortar:
        final spots = enemies.where(_pawCanHit).toList()..shuffle(random);
        final first = _crowdCentre();
        if (first != null) spots.insert(0, first);
        for (var i = 0; i < 1 + more; i++) {
          final to = i < spots.length
              ? spots[i].position + spots[i].velocity * .5
              : spots.first.position + Offset(60.0 * (i.isEven ? 1 : -1), 0);
          _bolt(
              p,
              'shell',
              position,
              Offset.zero,
              radius: 46 * size,
              life: .75,
              damage: damage,
            )
            ..start = position
            ..origin = to
            ..age = -i * .12;
        }
        onEvent?.call('missile');
      case RunKind.paw:
        final n = 2 + more;
        for (var i = 0; i < n; i++) {
          _bolt(
            p,
            'orbit',
            position,
            Offset.zero,
            radius: 15 * size,
            life: 3.4,
            damage: damage,
          ).spin = i / n * math.pi * 2;
        }
      case RunKind.yarn:
        for (var i = 0; i < 1 + more; i++) {
          final target = _nearestFoe(nose, 600);
          final to = target == null
              ? const Offset(0, -1)
              : _unit(target.position - nose);
          _bolt(
              p,
              'yarn',
              nose,
              Offset(to.dx + i * .35 * (i.isEven ? 1 : -1), to.dy) * 360,
              radius: 14 * size,
              life: 3.2,
              damage: damage,
            )
            ..bounce = 3 + 2 * p.count(RunMod.bounce)
            ..pierce = 0;
        }
        onEvent?.call('missile');
      case RunKind.laser:
        final first = _strongest();
        if (first == null) return false;
        Foe? last;
        for (var i = 0; i < 1 + more; i++) {
          final target = i == 0 ? first : _strongest(except: last);
          if (target == null) break;
          last = target;
          _bolt(
            p,
            'laser',
            nose,
            Offset.zero,
            radius: 6 * size,
            life: 1.8,
            damage: damage,
          ).target = target;
        }
        onEvent?.call('laser');
      case RunKind.crescent:
        final n = 1 + more;
        for (var i = 0; i < n; i++) {
          // the first goes straight, the others left and right of it
          final a = ((i + 1) ~/ 2) * (i.isOdd ? .5 : -.5);
          _bolt(
            p,
            'crescent',
            position,
            Offset(math.sin(a), -math.cos(a)) * 640,
            radius: 19 * size,
            life: 3,
            damage: damage,
          );
        }
      case RunKind.ball:
        for (var i = 0; i < 1 + more; i++) {
          final a = -math.pi / 2 + (random.nextDouble() - .5) * 1.6;
          _bolt(
            p,
            'ball',
            nose,
            Offset(math.cos(a), math.sin(a)) * 340,
            radius: 16 * size,
            life: 5,
            damage: damage,
          );
        }
      case RunKind.zap:
        var fired = false;
        final hit = <Foe>{};
        for (var i = 0; i < 1 + more; i++) {
          fired =
              _runZap(
                p,
                nose,
                hit,
                3 + 2 * p.count(RunMod.bounce),
                damage,
                330,
              ) ||
              fired;
        }
        return fired;
    }
    return true;
  }

  bool _runZap(
    RunPart p,
    Offset from,
    Set<Foe> hit,
    int links,
    double damage,
    double reach,
  ) {
    var at = from;
    final points = <Offset>[from], struck = <Foe>[];
    for (var i = 0; i < links; i++) {
      final next = _nearestFoe(
        at,
        i == 0 ? reach : 170 * _runSize(p),
        but: hit.contains,
      );
      if (next == null) break;
      hit.add(next);
      struck.add(next);
      points.add(at = next.position);
    }
    if (struck.isEmpty) return false;
    pawFx.add(
      PawFx('zap', from)
        ..chain = points
        ..life = .22
        ..spin = random.nextDouble() * 1000,
    );
    for (final e in struck) {
      _runHit(p, e, damage, e.position);
    }
    onEvent?.call('lightning');
    return true;
  }

  /// A hit of [p]: the blow, then what the part does where it lands.
  void _runHit(
    RunPart p,
    Foe e,
    double damage,
    Offset at, {
    bool small = false,
  }) {
    final d = deck!, source = p.travel.source;
    if (e.hp <= 0) return;
    _hit(e, damage, source);
    if (d.tied.containsKey(e)) {
      for (final o in d.tied.keys.toList()) {
        if (o != e && _pawCanHit(o)) _hit(o, damage * .4, source);
      }
    }
    final boss = e.kind == 3;
    if (p.has(RunMod.hot)) {
      d.sore[e] = (time: 2.4, dps: damage * .35, source: source);
    }
    if (p.has(RunMod.cold) && !boss) {
      e.status = 2;
      e.statusTime = math.max(e.statusTime, 1.6);
    }
    if (p.has(RunMod.fetch) && e.hp <= 0) {
      _gainKibble(3);
      visuals.emit(CombatCueKind.pickup, e.position, radius: 18);
    }
    if (small) return;
    switch (p.effect) {
      case RunKind.vulcan:
        for (var i = 0; i < 2; i++) {
          final a = random.nextDouble() * math.pi * 2;
          _bolt(
              p,
              'pellet',
              at,
              Offset(math.cos(a), math.sin(a)) * 420,
              radius: 5,
              life: .45,
              damage: damage * .35,
            )
            ..small = true
            ..pierce = 0
            ..bounce = 0
            ..hitClock[e] = 9;
        }
      case RunKind.fish:
        growthBlast(at, damage * .55, 40 * _runSize(p), source);
      case RunKind.mortar:
        if (pawFx.where((f) => f.kind == 'goo').length < 6) {
          pawFx.add(
            PawFx('goo', at)
              ..radius = 42 * _runSize(p)
              ..life = 1.6,
          );
        }
        if (!boss) {
          e.status = 2;
          e.statusTime = math.max(e.statusTime, 1);
        }
      case RunKind.paw:
        if (!boss && !e.elite && e.anchor == null) {
          e.position += Offset((e.position.dx - position.dx).sign * 10, -26);
          e.stun = math.max(e.stun, .25);
        }
      case RunKind.yarn:
        if (!boss) d.tied[e] = 3;
      case RunKind.laser:
        e.vulnerable = math.max(e.vulnerable, 2.5);
      case RunKind.crescent:
        final was = d.sore[e];
        d.sore[e] = (
          time: 3,
          dps: math.max(was?.dps ?? 0, damage * .4),
          source: source,
        );
      case RunKind.ball:
        if (!boss && !e.elite) e.stun = math.max(e.stun, .5);
      case RunKind.zap:
        _runArc(p, e, damage * .45, at);
    }
  }

  void _runArc(RunPart p, Foe from, double damage, Offset at) {
    final hit = <Foe>{from};
    for (var i = 0; i < 2; i++) {
      final next = _nearestFoe(at, 130, but: hit.contains);
      if (next == null) return;
      hit.add(next);
      pawFx.add(
        PawFx('zap', at)
          ..chain = [at, next.position]
          ..life = .16
          ..spin = random.nextDouble() * 1000,
      );
      _runHit(p, next, damage, next.position, small: true);
    }
  }

  /// One step of a shot. True when it is a shot of the run deck.
  bool _stepRunBolt(PawFx fx, double step) {
    final p = fx.part;
    if (p == null) return false;
    switch (fx.kind) {
      case 'pellet' || 'fish' || 'yarn':
        _flyRun(fx, p, step);
      case 'shell':
        final t = (fx.age / fx.life).clamp(0.0, 1.0);
        fx.position =
            Offset.lerp(fx.start, fx.origin, t)! -
            Offset(0, math.sin(t * math.pi) * 80);
        if (fx.age >= fx.life - .001) {
          _runLand(fx, p, fx.origin);
          fx.age = fx.life;
        }
      case 'orbit':
        fx.spin += step * 4;
        final out = math.sin(math.pi * (fx.age / fx.life).clamp(0, 1));
        fx.position =
            position +
            Offset(math.cos(fx.spin), math.sin(fx.spin)) *
                (50 + 70 * out) *
                areaFactor;
        _touchRun(fx, p, .45);
        for (final s in shots) {
          if (s.kind == 4 &&
              (s.position - fx.position).distance < fx.radius + s.radius + 2) {
            s.life = 0;
          }
        }
      case 'laser':
        fx.position = position + const Offset(0, -34);
        var target = fx.target;
        if (target == null || !_pawCanHit(target)) {
          target = fx.target = _strongest();
          if (target == null) {
            fx.age = fx.life;
            return true;
          }
        }
        fx.origin = target.position;
        fx.clock -= step;
        if (fx.clock <= 0) {
          fx.clock = .24;
          _runHit(p, target, fx.damage, target.position);
        }
      case 'crescent':
        fx.spin += step * 14;
        _steerRun(fx, p, step);
        if (fx.returning) {
          final home = position - fx.position;
          fx.position += _unit(home) * math.min(home.distance, 520 * step);
          if (home.distance < 20) fx.age = fx.life;
        } else {
          fx.position += fx.velocity * step;
          fx.velocity *= math.pow(.2, step).toDouble();
          if (fx.velocity.distance < 70) {
            fx.returning = true;
            fx.hitClock.clear();
          }
        }
        _touchRun(fx, p, .3);
      case 'ball':
        fx.spin += step * 6;
        _steerRun(fx, p, step);
        _bounceInView(fx, step);
        _touchRun(fx, p, .5);
    }
    return true;
  }

  void _steerRun(PawFx fx, RunPart p, double step) {
    if (!p.has(RunMod.home) || fx.returning || fx.velocity.distance < 1) return;
    final to = _nearestFoe(fx.position, 260, but: fx.hitClock.containsKey);
    if (to == null) return;
    final v = fx.velocity.distance;
    final want = _unit(to.position - fx.position) * v;
    final next = Offset.lerp(fx.velocity, want, math.min(1, step * 5))!;
    if (next.distance > 1) fx.velocity = _unit(next) * v;
  }

  void _touchRun(PawFx fx, RunPart p, double cooldown) {
    for (final e in enemies.toList()) {
      if (!_pawCanHit(e) || (fx.hitClock[e] ?? 0) > 0) continue;
      if ((e.position - fx.position).distance > fx.radius + e.radius) continue;
      fx.hitClock[e] = cooldown;
      _runHit(p, e, fx.damage, e.position, small: fx.small);
      if (p.has(RunMod.split) && !fx.small && fx.pierce-- >= 0) {
        _splitRun(fx, p, e);
      }
    }
  }

  void _splitRun(PawFx fx, RunPart p, Foe? from) {
    final kind = switch (fx.kind) {
      'shell' => 'pellet',
      _ => fx.kind,
    };
    final base = fx.velocity.distance < 1
        ? random.nextDouble() * math.pi * 2
        : math.atan2(fx.velocity.dy, fx.velocity.dx);
    for (final turn in const [-.7, .7]) {
      final v = Offset(math.cos(base + turn), math.sin(base + turn)) * 380;
      final bit =
          _bolt(
              p,
              kind == 'crescent' || kind == 'ball' ? 'pellet' : kind,
              fx.position,
              v,
              radius: math.max(5, fx.radius * (fx.kind == 'shell' ? .15 : .6)),
              life: .8,
              damage: fx.damage * .45,
            )
            ..small = true
            ..pierce = 0
            ..bounce = 0;
      if (from != null) bit.hitClock[from] = 9;
    }
  }

  void _runLand(PawFx fx, RunPart p, Offset at) {
    for (final e in enemies.toList()) {
      if (!_pawCanHit(e)) continue;
      if ((e.position - at).distance < fx.radius + e.radius) {
        _runHit(p, e, fx.damage, e.position, small: p.effect == RunKind.fish);
      }
    }
    if (p.effect == RunKind.fish) {
      growthBlast(at, fx.damage * .55, fx.radius * 1.3, p.travel.source);
    }
    pawFx.add(
      PawFx('blast', at)
        ..returning = true
        ..radius = fx.radius
        ..life = .42,
    );
    onEvent?.call('explosion');
    if (p.has(RunMod.split)) _splitRun(fx..position = at, p, null);
  }

  /// Pellets, mackerels and yarn: fly, hit, and go on or not.
  void _flyRun(PawFx fx, RunPart p, double step) {
    if (fx.returning) {
      final home = position - fx.position;
      fx.velocity = _unit(home) * 520;
      if (home.distance < 24) {
        fx.age = fx.life;
        return;
      }
    } else if (fx.kind == 'fish') {
      final to = _nearestFoe(fx.position, 700, but: fx.hitClock.containsKey);
      final want =
          (to == null
              ? const Offset(0, -1)
              : _unit(to.position - fx.position)) *
          400;
      fx.velocity = Offset.lerp(fx.velocity, want, math.min(1, step * 6))!;
    } else {
      _steerRun(fx, p, step);
    }
    fx.position += fx.velocity * step;
    fx.spin += step * 7;
    if (!viewRect.inflate(20).contains(fx.position) ||
        fx.age >= fx.life - step) {
      // out of sight: gone, unless it comes back
      if (p.has(RunMod.back) && !fx.returning && !fx.small) {
        fx
          ..returning = true
          ..age = 0
          ..life = 2.5
          ..pierce = 9;
        fx.hitClock.clear();
      } else {
        fx.age = fx.life;
      }
      return;
    }
    for (final e in enemies.toList()) {
      if (!_pawCanHit(e) || fx.hitClock.containsKey(e)) continue;
      if ((e.position - fx.position).distance > fx.radius + e.radius) continue;
      fx.hitClock[e] = 9;
      _runHit(p, e, fx.damage, fx.position, small: fx.small);
      if (p.has(RunMod.split) && !fx.small && !fx.returning) {
        _splitRun(fx, p, e);
      }
      if (fx.returning) continue;
      if (fx.bounce > 0) {
        final next = _nearestFoe(
          fx.position,
          300,
          but: fx.hitClock.containsKey,
        );
        if (next != null) {
          fx.bounce--;
          fx.velocity =
              _unit(next.position - fx.position) * fx.velocity.distance;
          fx.age = 0;
          return;
        }
      }
      if (fx.pierce > 0) {
        fx.pierce--;
        continue;
      }
      if (p.has(RunMod.back) && !fx.small) {
        fx
          ..returning = true
          ..age = 0
          ..life = 2.5;
        fx.hitClock.clear();
        fx.hitClock[e] = .4;
        return;
      }
      fx.age = fx.life;
      return;
    }
  }

  // ── 전설 합체 ─────────────────────────────────────────────────────────
  void _stepLegend(RunPart p, double dt) {
    p.show -= dt;
    void every(double seconds, void Function() go) {
      if (p.show > 0) return;
      p.show = seconds * cooldownFactor;
      go();
    }

    PawFx once(String kind, Offset at, {Offset velocity = Offset.zero}) =>
        PawFx(kind, at, velocity: velocity)..life = double.infinity;

    switch (p.legend!) {
      case RunLegend.tuna:
        every(3.4, () {
          final part = moduleLoadout?.parts['W2'];
          if (part != null) {
            fireTuna(mountProfile('W2'), part, partStats('W2'));
          }
        });
      case RunLegend.storm:
        every(6, _yarnStorm);
      case RunLegend.dot:
        if (!_hasFx('satellite')) {
          pawFx.add(
            once('satellite', viewRect.topCenter + const Offset(0, 60)),
          );
        }
      case RunLegend.typhoon:
        if (!_hasFx('typhoon')) {
          for (var i = 0; i < 3; i++) {
            pawFx.add(
              once('typhoon', viewRect.center)
                ..spin = i * math.pi * 2 / 3
                ..radius = 34 * areaFactor,
            );
          }
        }
      case RunLegend.cloud:
        if (!_hasFx('cloud')) pawFx.add(once('cloud', position));
      case RunLegend.pinball:
        if (!_hasFx('pinball')) {
          pawFx.add(
            once(
              'pinball',
              position + const Offset(0, -60),
              velocity: const Offset(250, -260),
            )..radius = 34 * areaFactor,
          );
        }
    }
  }
}
