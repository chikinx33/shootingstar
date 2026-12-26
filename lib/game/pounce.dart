part of 'engine.dart';

/// A mark a pounce leaves for a moment: where the cat was, bit or landed.
enum PounceMark { ghost, claw, land, puff, burst }

/// The cat's own way of moving (docs/REBUILD_DESIGN.md, chapter 4): lift the
/// finger and it crouches while the world slows for a moment, touch another
/// spot and it pounces there. Nothing can hurt it on the way; yarn on the way
/// is batted back, small foes are bitten, big ones knocked silly. What each
/// cat makes of it on top of that is in [CatWays].
extension CatPounce on GameEngine {
  static const reach = 274.0, speed = 1900.0, least = 50.0, refill = 4.0;

  /// Half the width of the lane a pounce clears, and its aim by finger.
  static const width = 26.0, aim = 58.0;

  static const crouchPace = .16, waitPace = .05;
  static const crouchSeconds = .8, longCrouch = 2.0, crouchRest = 3.6;

  /// Cats are stronger at night.
  int get pounceMax =>
      (nightStage ? 3 : 2) + growth.paws + growth.print(PawPrint.more);
  double get pounces => pounceMax - _pounceSpent;
  bool get pouncing => _pounceGoal != null || longPaw != null;

  /// Crouching, and not merely waiting for the finger to come back.
  bool get crouching => crouch > 0 && _crouched;

  /// How fast the field's clock runs for the next [real] seconds. A finger or
  /// key that is [held] runs it in full. While [waiting] — the flight has
  /// just begun, or a card, a pause or a scene took the finger away — it
  /// stands almost still for as long as it takes. Otherwise the cat crouches
  /// until its patience runs out.
  double catClock(
    double real, {
    required bool held,
    bool waiting = false,
    bool long = false,
  }) {
    _crouched = false;
    if (waiting) {
      crouch = 1;
      return held ? 1 : waitPace;
    }
    if (held || pouncing) {
      crouch = math.min(1, crouch + real / crouchRest);
      return 1;
    }
    if (crouch <= 0) return 1;
    _crouched = true;
    crouch = math.max(
      0,
      crouch -
          real /
              ((long ? longCrouch : crouchSeconds) *
                  _drowsing *
                  (1 + .3 * growth.perk(KitPerk.hush))),
    );
    return crouchPace;
  }

  /// Off towards [goal]. A foe, a yarn ball or a falling thing right under
  /// the finger ([touched]) is what the cat goes for instead.
  bool pounceTo(Offset goal, {Offset? touched}) {
    if (!screenMode ||
        paused ||
        finished ||
        resolvingBoss ||
        choices.isNotEmpty ||
        pouncing ||
        pounces < 1) {
      return false;
    }
    final prey = touched == null ? null : _pounceAim(touched);
    if (prey != null) goal = prey + _unit(prey - position) * 14;
    goal = clampToField(goal);
    final way = goal - position;
    if (way.distance < least) return false;
    final fetch =
        !titanActive &&
        catWay == CatWay.fetch &&
        prey != null &&
        way.distance <= pawFar + 14;
    _pounceSpent += 1;
    if (_crouched && (deck?.has(CatHabit.wiggle) ?? false)) deck!.wound = 1.5;
    _bitten.clear();
    mouthful.clear();
    if (fetch) {
      _sendPaw(goal);
    } else {
      if (catWay == CatWay.shade && !titanActive) _leaveShade(position);
      _pounceGoal = position + _unit(way) * math.min(reach, way.distance);
    }
    pouncesMade++;
    onEvent?.call(fetch ? 'paw' : 'pounce');
    return true;
  }

  Offset? _pounceAim(Offset at) {
    Offset? best;
    var near = aim;
    void look(Offset p, double radius) {
      final d = (p - at).distance - radius * .5;
      if (d >= near) return;
      near = d;
      best = p;
    }

    for (final y in yarns) {
      if (!y.back) look(y.position, 14);
    }
    for (final k in keeps) {
      if (k.state == KeepState.falling) look(k.position, 14);
    }
    for (final e in enemies) {
      if (e.hp > 0 && !e.retired) look(e.position, e.radius);
    }
    return best;
  }

  void _restPounce(double dt) {
    final light =
        1 +
        .15 *
            (growth.perk(KitPerk.light) +
                growth.print(PawPrint.quick) +
                growth.print(PawPrint.quicker));
    if (zoomies > 0) zoomies = math.max(0, zoomies - dt);
    _pounceSpent = math.max(
      0,
      _pounceSpent -
          dt / refill * _copying * light * (zoomies > 0 ? SmallHours.rush : 1),
    );
    _dashTime = math.max(0, _dashTime - dt);
    pounceGrace = math.max(0, pounceGrace - dt);
    for (final m in pounceMarks) {
      m.age += dt;
    }
    pounceMarks.removeWhere((m) => m.age >= PounceTrace.life);
    _updateFlung(dt);
    _updateShade(dt);
    _pawStep(dt);
  }

  /// One step along the way there.
  void _pounceStep(double dt) {
    final goal = _pounceGoal!, from = position;
    final way = goal - from, step = speed * dt;
    final there = way.distance <= step;
    position = there ? goal : from + _unit(way) * step;
    pounceMarks.add(PounceTrace(PounceMark.ghost, from));
    _steerVelocity = Offset.zero;
    // the landing is safe as well, long enough to look around
    pounceGrace = .3;
    _hurt = math.max(_hurt, .3);
    _swipe(from, position);
    if (!there) return;
    _pounceGoal = null;
    pounceMarks.add(PounceTrace(PounceMark.land, goal));
    _fling();
    _afterPounce(goal);
  }

  /// The habits that go with a pounce that has arrived [at].
  void _afterPounce(Offset at) {
    _chicksPounce(at);
    if (growth.perk(KitPerk.dash) > 0) _dashTime = 2;
    final sneak = growth.perk(KitPerk.sneak) * .35;
    if (sneak > 0) _hurt = math.max(_hurt, .3 + sneak);
    final d = deck;
    if (d == null) return;
    if (d.has(CatHabit.liquid)) d.slim = 1.5;
    if (d.has(CatHabit.push)) {
      growthBlast(at, 40 * damageFactor, 76, 'pounce');
    }
  }

  /// Everything along the last step, of the cat itself or of its long [paw].
  void _swipe(Offset from, Offset to, {LongPaw? paw}) {
    double off(Offset p) => _nearLine(p, from, to);
    final width = titanActive ? 60.0 : CatPounce.width;
    for (final y in yarns) {
      if (!y.back && off(y.position) < width + 14) _batYarn(y);
    }
    for (final k in keeps) {
      if (k.state == KeepState.falling && off(k.position) < 46) {
        k.position = to;
        paw?.held.add(k);
      }
    }
    for (var i = 0; i < crystals.length; i++) {
      if (off(crystals[i]) < 40) crystals[i] = position;
    }
    for (final e in enemies) {
      final sick = e.partner;
      if (e.job != FoeJob.fixer || sick == null || e.act > 0) continue;
      for (final part in const [0.0, .25, .5, .75]) {
        final at = Offset.lerp(from, to, part)!;
        if (_nearLine(at, e.position, sick.position) < 20) {
          _cutCable(e);
          break;
        }
      }
    }
    for (final e in [...enemies]) {
      if (e.hp <= 0 || e.retired || _bitten.contains(e)) continue;
      if (off(e.position) > width + e.radius) continue;
      if (_bitten.isEmpty) hitStop = math.max(hitStop, .05);
      _bitten.add(e);
      pounceMarks.add(PounceTrace(PounceMark.claw, e.position));
      shake = math.max(shake, .12);
      onEvent?.call('bite');
      final blow =
          110 *
          waveToughness *
          damageFactor *
          (1 + .25 * (growth.perk(KitPerk.fang) + growth.print(PawPrint.hard)));
      final small = switch (e.job) {
        FoeJob.dust || FoeJob.thief || FoeJob.laundry => true,
        _ => false,
      };
      if (e.kind != 3 && e.partKind == 0) {
        e.stun = e.job == FoeJob.robot ? 3 : .8;
      }
      if (e.prey?.state == KeepState.carried) {
        // snatched right out of its claw
        _dropKeep(e.prey, to);
        paw?.held.add(e.prey!);
        e.prey = null;
      }
      _hit(
        e,
        small
            ? math.max(blow, e.maxHp)
            : e.kind == 3
            ? blow * (giantOpen ? doorBite : .6)
            : blow,
        'pounce',
      );
      if (e.hp > 0) continue;
      _earnCharge(CommonUltimate.biteWorth, e.position);
      if (small && catWay == CatWay.fling && mouthful.length < 3) {
        mouthful.add(e.job!);
      }
      if (deck?.has(CatHabit.hunt) ?? false) {
        _pounceSpent = math.max(0, _pounceSpent - 1);
      }
    }
  }

  void _batYarn(YarnBall y) {
    y
      ..back = true
      ..age = 0;
    yarnsReturned++;
    _earnCharge(CommonUltimate.swatWorth, y.position);
    hitStop = math.max(hitStop, .05);
    pounceMarks.add(PounceTrace(PounceMark.claw, y.position));
    visuals.emit(CombatCueKind.pickup, y.position, radius: 30);
    onEvent?.call('swat');
  }
}

class PounceTrace {
  PounceTrace(this.mark, this.position);
  static const life = .2;
  final PounceMark mark;
  final Offset position;
  double age = 0;
}
