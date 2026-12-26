part of 'engine.dart';

/// Five bodies, each its own way to fight, and whatever it took from the
/// house bolted on (docs/REBUILD_DESIGN.md, chapter 9). A house that kept all
/// of its things meets only the body.
///  * spray — aimed fans, then a jet down one lane.
///  * charge — lines up with the cat and drops on it.
///  * fortress — two nozzles and two shield generators around the core.
///  * ring — closed rings with one way out.
///  * duelist — sidesteps the cat's shots and answers with quick bursts.
enum HouseBossKind { spray, charge, fortress, ring, duelist }

/// The body that comes to a house as its [wave]th boss (0 = first).
HouseBossKind houseBossKindAt(int stageIndex, [int wave = 0]) =>
    HouseBossKind.values[(stageIndex % 10 + stageIndex ~/ 10 + wave) % 5];

extension HouseBosses on GameEngine {
  HouseBossKind get houseBossKind =>
      houseBossKindAt(stageIndex, math.max(0, _bossWave - 1));

  Iterable<Foe> get bossParts =>
      enemies.where((e) => e.anchor != null && e.hp > 0 && !e.retired);
  Iterable<Foe> get wornKeeps => bossParts.where((p) => p.worn != null);
  bool get houseBossShielded =>
      boss != null && bossParts.any((p) => p.partKind == 2);

  /// The quilt it stole hangs in front of it.
  bool get _quilted => wornKeeps.any((p) => p.worn == Keep.quilt);

  String get houseBossCue => giantHunt
      ? _giantCue
      : houseBossShielded
      ? '보호막 발생기부터 부숴라냥!'
      : wornKeeps.isNotEmpty
      ? '붙은 살림을 떼어 내라냥!'
      : switch (houseBossKind) {
          HouseBossKind.spray => '물줄기 줄에서 비켜라냥!',
          HouseBossKind.charge => '덮쳐 온다냥! 옆으로!',
          HouseBossKind.fortress => '이제 몸통이다냥!',
          HouseBossKind.ring => '고리의 틈으로 나가라냥!',
          HouseBossKind.duelist => '피하는 놈이다냥! 앞질러 쏴!',
        };

  /// Damage scale on the boss core in house stages.
  double houseBossDamage(Foe target) => giantHunt
      ? (giantOpen
            ? 1.6
            : giantDone
            ? 0
            : 1)
      : houseBossShielded
      ? .08
      : _quilted
      ? .6
      : 1;

  Offset get houseBossHome =>
      giantHunt ? _giantHome : screenOrigin + Offset(210, viewportHeight * .24);

  void spawnHouseBoss(Foe b) {
    b.position = screenOrigin + const Offset(210, -90);
    b.hp = b.maxHp =
        b.maxHp *
        switch (houseBossKind) {
          HouseBossKind.fortress => 3.8,
          HouseBossKind.charge => 2.4,
          HouseBossKind.duelist => 3.0,
          _ => 4.2,
        } *
        (1 + stage.sector * .05);
    _hbDodge = 0;
    _hbAct = 1.4;
    _hbBig = 2.4;
    _hbTurn = 0;
    _hbStep = 0;
    _armsSent = 0;
    yarns.clear();
    zones.clear();
    _pending.clear();
    _wearKeeps(b);
    b.radius = houseBossKind == HouseBossKind.fortress ? 58 : 44;
    if (houseBossKind != HouseBossKind.fortress) return;
    for (final (kind, mount, hp) in [
      (1, const Offset(-112, -8), 170.0),
      (1, const Offset(112, -8), 170.0),
      (2, const Offset(-62, -70), 240.0),
      (2, const Offset(62, -70), 240.0),
    ]) {
      enemies.add(
        Foe(
            b.position + mount,
            hp * threat * (challenge ? 1.4 : 1),
            0,
            kind == 1 ? 20 : 22,
            2,
            role: kind == 1
                ? content.EnemyRole.spitter
                : content.EnemyRole.bulwark,
          )
          ..anchor = b
          ..mount = mount
          ..partKind = kind
          ..attackClock = 1.4 + mount.dx.abs() / 200,
      );
    }
  }

  /// What was stolen comes back on the boss. At night it already wears one
  /// thing from somebody else's house.
  void _wearKeeps(Foe b) {
    const spots = [Offset(-104, 46), Offset(104, 46), Offset(0, 104)];
    final things = [
      for (final k in keeps)
        if (k.state == KeepState.stolen || k.state == KeepState.worn) k.keep,
    ];
    if (challenge && things.length < 3) {
      final own = {for (final k in keeps) k.keep};
      final other = Keep.values.where((k) => !own.contains(k)).toList();
      things.add(other[random.nextInt(other.length)]);
    }
    for (final k in keeps) {
      if (k.state == KeepState.stolen) k.state = KeepState.worn;
    }
    for (var i = 0; i < things.length && i < spots.length; i++) {
      _putOn(b, things[i], spots[i], 2.2 + i * 1.1);
    }
  }

  void _putOn(Foe b, Keep keep, Offset spot, double rest) {
    // the quilt always hangs in front
    final at = keep == Keep.quilt ? const Offset(0, 92) : spot;
    enemies.add(
      Foe(
          b.position + at,
          b.maxHp * .15,
          0,
          24,
          2,
          role: content.EnemyRole.scout,
        )
        ..anchor = b
        ..mount = at
        ..partKind = 3
        ..worn = keep
        ..act = rest,
    );
  }

  // ------------------------------------------------------------- its long arm

  /// How much life the boss has left when it reaches for the roof: a star is
  /// never safe before the boss is down.
  List<double> get _reaches => gentleOpening
      ? const [.45]
      : challenge
      ? const [.8, .5, .2]
      : const [.6, .22];

  void _sendArm(Foe b) {
    final plan = _reaches;
    if (_armsSent >= plan.length || b.hp > b.maxHp * plan[_armsSent]) return;
    if (bossParts.any((p) => p.partKind == 4)) return;
    _armsSent++;
    final left = keeps.where((k) => k.state == KeepState.home).toList();
    if (left.isEmpty) return;
    final prey = left[random.nextInt(left.length)];
    enemies.add(
      Foe(
          b.position,
          b.maxHp * (challenge ? .13 : .11),
          0,
          22,
          2,
          role: content.EnemyRole.scout,
        )
        ..anchor = b
        ..partKind = 4
        ..prey = prey
        ..act = 1.1,
    );
    pickupNotice = '살림을 노린다냥! 집게를 막아라!';
    noticeTime = 1.6;
    onEvent?.call('warning');
  }

  /// Out over the roof, one squeeze, and back up with the thing: what gets
  /// there is bolted on.
  void _workArm(Foe e, double dt) {
    final b = e.anchor!, prey = e.prey;
    // hit on the way: it lets go, or comes back with nothing
    if (prey == null ||
        (e.step < 2 && prey.state != KeepState.home) ||
        (e.step == 2 && prey.state != KeepState.carried)) {
      e
        ..prey = null
        ..step = 3
        ..tell = 0;
    }
    switch (e.step) {
      case 0:
        e
          ..position = b.position + Offset(0, b.radius)
          ..act -= dt
          ..tell = math.max(0, e.act);
        if (e.act <= 0) e.step = 1;
      case 1:
        final to = keepHome(prey!) - const Offset(0, 40) - e.position;
        final step = 430 * dt;
        if (to.distance > step) {
          e.position += _unit(to) * step;
          e.act = .7;
          return;
        }
        e
          ..position += to
          ..act -= dt
          ..tell = math.max(0, e.act);
        if (e.act > 0) return;
        prey.state = KeepState.carried;
        e
          ..step = 2
          ..tell = 0;
      case 2:
        final to = b.position + Offset(0, b.radius) - e.position;
        final step = (viewportHeight * .6 / 2.8) * dt;
        e.position += _unit(to) * math.min(step, to.distance);
        prey!.position = e.position + const Offset(0, 40);
        if (to.distance > step) return;
        prey.state = KeepState.worn;
        keepsLost++;
        pickupNotice = '붙은 살림을 떼어 내라냥!';
        noticeTime = 1.6;
        onEvent?.call('warning');
        final taken = {for (final p in wornKeeps) p.mount};
        const spots = [Offset(-104, 46), Offset(104, 46), Offset(0, 104)];
        _putOn(
          b,
          prey.keep,
          spots.firstWhere((s) => !taken.contains(s), orElse: () => spots[2]),
          1.6,
        );
        e.retired = true;
      default:
        final to = b.position - e.position;
        e.position += _unit(to) * math.min(520 * dt, to.distance);
        if (to.distance < 60) e.retired = true;
    }
  }

  void _wornFell(Foe e) {
    for (final k in keeps) {
      if (k.state == KeepState.worn && k.keep == e.worn) {
        _dropKeep(k, e.position);
      }
    }
  }

  void _wornGone(Foe e) {
    for (final k in keeps) {
      if (k.state == KeepState.worn && k.keep == e.worn) {
        k.state = KeepState.stolen;
      }
    }
  }

  /// Parts ride on the hull and work on their own clocks.
  void followAnchor(Foe e, double dt) {
    final b = e.anchor!;
    if (b.hp <= 0 || b.retired) {
      // beaten with the thing still on it: the next boss gets it, or nobody
      if (e.partKind == 3) _wornGone(e);
      if (e.prey?.state == KeepState.carried) _dropKeep(e.prey, e.position);
      e.retired = true;
      return;
    }
    if (e.partKind == 4) return _workArm(e, dt);
    e.position = b.position + e.mount;
    if (!_bossArrived(b)) return;
    if (e.partKind == 3) return _workWorn(e, dt);
    if (e.partKind != 1) return;
    e.attackClock -= dt;
    if (e.attackClock <= .5 && e.attackClock > 0) {
      e.tell = e.attackClock;
    } else if (e.attackClock <= 0) {
      e.tell = 0;
      _fan(e.position, 3, .22, 200);
      e.attackClock = _wait(bossPhase >= 2 ? 1.6 : 2.3);
    }
  }

  bool _bossArrived(Foe b) =>
      b.position.dy > houseBossHome.dy - 24 || b.phase > 2.5;

  void _workWorn(Foe e, double dt) {
    e.act -= dt;
    e.tell = e.act < .6 ? math.max(0, e.act) : 0;
    if (e.worn == Keep.quilt || e.act > 0) return;
    final at = e.position;
    switch (e.worn!) {
      case Keep.fan:
        // blows, rests, blows the other way
        if (e.blow == Offset.zero) {
          e
            ..step = e.step == 1 ? -1 : 1
            ..blow = Offset(e.step * 95.0, 0)
            ..act = 2.6;
        } else {
          e
            ..blow = Offset.zero
            ..act = _wait(1.7);
        }
      case Keep.lamp:
        if (e.step == 0) {
          e
            ..step = 1
            ..aim = _direction(_toCat(at))
            ..act = .9;
          dangerLines.add(
            DangerLine(at, math.atan2(e.aim.dy, e.aim.dx), .9, beam: true),
          );
          onEvent?.call('enemy-charge');
        } else {
          _beam(at, math.atan2(e.aim.dy, e.aim.dx), seconds: .45);
          e
            ..step = 0
            ..act = _wait(3.2);
        }
      case Keep.ball:
        e.act = _wait(4.6);
        if (yarns.where((y) => y.football && !y.back).length < 2) {
          yarns.add(
            YarnBall(
              at,
              _direction(_toCat(at)) * (250 * earlySpeed),
              from: e.anchor,
              football: true,
            ),
          );
        }
      case Keep.plant:
        e.act = _wait(4.2);
        zones.add(DangerZone(ZoneKind.vine, clampToField(lure), 54, 1.1, 2.6));
      case Keep.radio:
        e.act = _wait(2.8);
        _ring(at, 16, 165, _toCat(at) + (e.step.isEven ? .5 : -.5), 1.1);
        e.step++;
      case Keep.pot:
        e.act = _wait(2.6);
        for (var i = 0; i < 2; i++) {
          zones.add(
            DangerZone(
              ZoneKind.lid,
              clampToField(
                lure +
                    (i == 0
                        ? Offset.zero
                        : Offset(random.nextBool() ? 95 : -95, 20)),
              ),
              42,
              1.0 + i * .35,
              .25,
            ),
          );
        }
      case Keep.teddy:
        // the double: it copies the boss's fan from its own side
        e.act = _wait(2.5);
        _fan(at, 5, .3, 190);
      case Keep.quilt:
        break;
    }
  }

  void moveHouseBoss(Foe b, double dt) {
    if (giantHunt) return _moveGiant(b, dt);
    final home = houseBossHome;
    final arrived = _bossArrived(b);
    var goal = home;
    var pace = 100.0;
    switch (houseBossKind) {
      case _ when !arrived:
        break;
      case HouseBossKind.spray:
        goal = _hbStep > 0
            ? b.targetPoint ?? home
            : home + Offset(math.sin(b.phase * .55) * 84, 0);
      case HouseBossKind.fortress:
        goal = home + Offset(math.sin(b.phase * .35) * 60, 0);
        pace = 60;
      case HouseBossKind.ring:
        goal =
            home +
            Offset(math.sin(b.phase * .5) * 100, math.sin(b.phase * .9) * 26);
      case HouseBossKind.charge:
        switch (_hbStep) {
          case 1: // over the cat
            goal = Offset(lure.dx, home.dy - 20);
            pace = 330;
          case 2: // holds still while the line shows
            goal = b.position;
          case 3:
            goal = b.targetPoint!;
            pace = 980;
          default:
            goal = home + Offset(math.sin(b.phase * .6) * 90, 0);
            pace = 210;
        }
      case HouseBossKind.duelist:
        _hbDodge = math.max(0, _hbDodge - dt);
        if (_hbDodge <= 0) {
          for (final s in shots) {
            if (s.hostile) continue;
            final rel = s.position - b.position;
            if (rel.dy > 0 &&
                rel.dy < 190 &&
                rel.dx.abs() < b.radius + 10 &&
                s.velocity.dy < 0) {
              final side = rel.dx > 0 ? -1.0 : 1.0;
              final room = screenRect.deflate(b.radius + 10);
              final to = b.position.dx + side * 90;
              b.velocity = Offset(
                (to > room.left && to < room.right ? side : -side) * 520,
                0,
              );
              _hbDodge = bossPhase >= 1 ? .8 : 1.15;
              break;
            }
          }
        }
        goal = Offset(
          (lure.dx + math.sin(b.phase * 1.3) * 60).clamp(
            screenRect.left + 60,
            screenRect.right - 60,
          ),
          home.dy + math.sin(b.phase * .8) * 30,
        );
        b.position += b.velocity * dt;
        b.velocity *= math.pow(.02, dt).toDouble();
    }
    final d = goal - b.position;
    b.position += _unit(d) * math.min(d.distance, pace * dt);
  }

  void updateHouseBoss(double dt) {
    if (giantHunt) return _workGiant(dt);
    final b = boss;
    if (b == null || b.hp <= 0 || !_bossArrived(b)) return;
    _sendArm(b);
    final angry = bossPhase >= 1, furious = bossPhase >= 2;
    final mouth = b.position + Offset(0, b.radius * .8);
    _hbAct -= dt;
    if (angry) _hbBig -= dt;
    b.tell = _hbAct < .5 ? math.max(0, _hbAct) : 0;
    switch (houseBossKind) {
      case HouseBossKind.spray:
        if (_hbStep > 0) {
          if (_hbAct > 0) return;
          if (_hbStep == 1) {
            _beam(mouth, math.pi / 2, seconds: .55);
            _hbStep = 2;
            _hbAct = .6;
          } else {
            _hbStep = 0;
            _hbBig = _wait(furious ? 3.4 : 4.6);
            _hbAct = .7;
          }
          return;
        }
        if (_hbBig <= 0) {
          // the jet: one lane, shown well ahead
          b.targetPoint = b.position;
          _hbStep = 1;
          _hbAct = 1.05;
          dangerLines.add(DangerLine(mouth, math.pi / 2, 1.05, beam: true));
          onEvent?.call('enemy-charge');
          return;
        }
        if (_hbAct > 0) return;
        _hbTurn++;
        if (_hbTurn % 3 == 0) {
          _roll(b, mouth, 180, turn: furious ? .4 : 0);
          if (furious) _roll(b, mouth, 180, turn: -.4);
          _hbAct = _wait(1.7);
        } else {
          _fan(mouth, angry ? 9 : 7, .24, 195, turn: _hbTurn.isOdd ? .12 : 0);
          _hbAct = _wait(angry ? 1.6 : 2.0);
        }
      case HouseBossKind.charge:
        switch (_hbStep) {
          case 0:
            if (_hbAct > 0) return;
            _hbTurn++;
            if (_hbTurn % 3 != 0) {
              _fan(mouth, 5, .26, 205);
              _hbAct = _wait(1.5);
            } else {
              _hbStep = 1;
              _hbAct = 1;
            }
          case 1:
            if (_hbAct > 0 && (b.position.dx - position.dx).abs() > 12) return;
            _hbStep = 2;
            _hbAct = .85;
            b.targetPoint = Offset(
              b.position.dx,
              screenRect.top + viewportHeight * .52,
            );
            dangerLines.add(DangerLine(b.position, math.pi / 2, .85));
            onEvent?.call('enemy-charge');
          case 2:
            if (_hbAct > 0) return;
            _hbStep = 3;
            _hbAct = .6;
          case 3:
            if (_hbAct > 0) return;
            shake = math.max(shake, .2);
            // it lands: a ring that leaves the sides open
            _ring(b.position, 18, 185, 0, .8);
            if (furious && _hbBig <= 0) {
              // up and down once more
              _hbBig = 5;
              _hbStep = 1;
              _hbAct = 1;
            } else {
              _hbStep = 0;
              _hbAct = _wait(angry ? 1.6 : 2.2);
            }
        }
      case HouseBossKind.fortress:
        if (_hbAct > 0) return;
        _hbTurn++;
        if (_hbTurn.isEven) {
          _roll(b, mouth, 170);
        } else {
          _ring(
            mouth,
            18,
            160,
            _toCat(mouth) + (_hbTurn % 4 == 1 ? .5 : -.5),
            1,
          );
        }
        _hbAct = _wait(angry ? 2.1 : 2.8);
        if (_hbBig <= 0) {
          // two lanes at once: the middle or the edges are safe
          _hbBig = _wait(5);
          for (final x
              in _hbTurn % 4 < 2 ? const [90.0, 330.0] : const [170.0, 250.0]) {
            final at = screenOrigin + Offset(x, viewportHeight * .3);
            zones.add(
              DangerZone(ZoneKind.lid, at + const Offset(0, 130), 58, 1.1, .3),
            );
            zones.add(
              DangerZone(ZoneKind.lid, at + const Offset(0, 260), 58, 1.35, .3),
            );
          }
        }
      case HouseBossKind.ring:
        if (_hbAct > 0) return;
        _hbTurn++;
        final open = _toCat(mouth) + (_hbTurn.isOdd ? .55 : -.55);
        if (_hbBig <= 0 && _hbStep == 0) {
          // two rings close together, their openings on opposite sides
          _hbStep = 1;
          _ring(mouth, 20, 175, open, 1.05);
          _hbAct = .75;
          return;
        }
        if (_hbStep == 1) {
          _hbStep = 0;
          _hbBig = _wait(4.6);
          _ring(mouth, 20, 175, open, 1.05);
          _hbAct = _wait(1.9);
          return;
        }
        if (_hbTurn % 3 == 0) {
          _roll(b, mouth, 175, turn: .35);
          if (angry) _roll(b, mouth, 175, turn: -.35);
          _hbAct = _wait(1.5);
        } else {
          _ring(mouth, 18, 165, open, 1.05);
          _hbAct = _wait(angry ? 1.8 : 2.3);
        }
      case HouseBossKind.duelist:
        if (_hbAct > 0) return;
        _hbTurn++;
        final n = _hbTurn % 4;
        if (n == 0) {
          _roll(b, mouth, 190);
          _hbAct = _wait(1.4);
        } else {
          // three quick answers, then a breath
          _fan(mouth, 3, .16, 240);
          _hbAct = n == 3 ? _wait(angry ? 1.0 : 1.5) : .32;
        }
        if (_hbBig <= 0) {
          _hbBig = _wait(5);
          _fan(mouth, 11, .3, 170);
        }
    }
  }
}
