/// The rules of the rebuild trial: one house, eight waves and a boss. Pure
/// Dart, no drawing; the screen reads this state and [Trial.takeCues].
library;

import 'dart:math' as math;

import 'rules.dart';

class V {
  V(this.x, this.y);
  double x, y;
}

double _d(double ax, double ay, double bx, double by) {
  final x = ax - bx, y = ay - by;
  return math.sqrt(x * x + y * y);
}

enum Phase { intro, fight, picking, merging, bossIntro, won, lost }

/// Something the screen and the speaker should show; never read by the rules.
class Cue {
  Cue(this.kind, this.x, this.y, [this.size = 0, this.text = '']);
  final String kind, text;
  final double x, y, size;
}

class Foe {
  Foe(this.kind, this.x, this.y, {this.path = 0, double tough = 1})
    : health = kind.health * tough,
      full = kind.health * tough,
      homeX = x;
  final FoeKind kind;
  final int path;
  final double full;
  double x, y, health, homeX;
  double age = 0, act = 0, flash = 0, stun = 0, bound = 0, tell = 0;
  double pushX = 0, pushY = 0;

  /// Thief: 0 coming, 1 grabbing, 2 escaping.
  int state = 0;
  Thing? prey;

  /// Robot: knocked over, its mouth no longer guards it.
  double tipped = 0;
  bool dead = false, gone = false;
  bool get guarding => kind == FoeKind.robot && tipped <= 0 && stun <= 0;
  /// Thief on the way in: shots mostly glance off, a pounce does not.
  bool get shut => kind == FoeKind.thief && state == 0 && prey != null;
  double get radius => kind.radius;
}

/// One household thing of the yard.
class Thing {
  Thing(this.keep, this.homeX, this.homeY) : x = homeX, y = homeY;
  final Keep keep;
  final double homeX, homeY;
  double x, y;

  /// home, carried (by a thief), falling, stolen (off the screen), worn (by
  /// the boss, with [health] left).
  String at = 'home';
  double health = 0, flash = 0, sway = 0;
}

class Danger {
  Danger(this.x, this.y, this.vx, this.vy);
  double x, y, vx, vy, age = 0;
  bool dead = false;
}

/// A yarn ball: rolls at the cat until it is batted back.
class YarnBall {
  YarnBall(this.x, this.y, this.vx, this.vy, {this.football = false});
  double x, y, vx, vy, age = 0;
  bool back = false, dead = false;
  final bool football;
  double get radius => football ? 7 : 5;
}

class Shot {
  Shot(this.x, this.y, this.vx, this.vy, this.damage, {this.part, this.life = 2});
  double x, y, vx, vy, damage, life;

  /// Null for the cat's own shot.
  final Part? part;
  Foe? target;
  int bounces = 0;
  double radius = 2;
  bool shard = false, dead = false;
  final hit = <Object>{};
}

/// A spreading sound or a swinging line; both sweep over their targets.
class Sweep {
  Sweep(this.part, this.x, this.y, this.reach, this.seconds, this.from, this.to);
  final Part part;
  final double reach, seconds, from, to;
  double x, y, age = 0;
  bool turned = false;
  final hit = <Object>{};
  double get t => (age / seconds).clamp(0, 1);
}

enum CardKind { attach, change, merge }

class Card {
  Card.attach(this.partKind, this.mount) : kind = CardKind.attach;
  Card.change(this.part, this.mod) : kind = CardKind.change;
  Card.merge(this.part, this.other) : kind = CardKind.merge;
  final CardKind kind;
  PartKind? partKind;
  Mount? mount;
  Part? part, other;
  Mod? mod;

  String get title => switch (kind) {
    CardKind.attach => partKind!.title,
    CardKind.change => mod!.title,
    CardKind.merge => '융합!',
  };
  String get line => switch (kind) {
    CardKind.attach => '${partKind!.travel}\n맞으면 ${partKind!.effect}',
    CardKind.change => '${part!.title}\n${mod!.line}',
    CardKind.merge =>
      '${part!.travel.travel}\n맞으면 ${other!.travel.effect}',
  };
}

/// What the trial is judged by (docs/REBUILD_DESIGN.md 14, stage 1).
class Record {
  double seconds = 0, bossSeconds = 0, mergedAt = -1;
  int pounces = 0, bats = 0, caught = 0, grabbed = 0, stolen = 0, hits = 0;
  int kills = 0;
}

class Trial {
  Trial({int seed = 1, this.height = 292, List<Mount>? mounts})
    : random = math.Random(seed) {
    final yard = height - 42;
    for (final (i, k) in Keep.values.indexed) {
      things.add(Thing(k, 30 + i * 37.5, yard));
    }
    _cards();
  }

  final math.Random random;
  final double height;

  /// The parts the player set out with and where they sat.
  static const plan = <PartKind, Mount>{
    PartKind.rod: Mount.nose,
    PartKind.yarn: Mount.left,
    PartKind.fish: Mount.right,
    PartKind.bell: Mount.tail,
  };

  Phase phase = Phase.intro;
  double phaseTime = 0, time = 0;

  // The cat.
  double x = Rules.width / 2, y = 0;
  double goalX = Rules.width / 2, goalY = 0, vx = 0;
  bool holding = false, pouncing = false;
  int life = Rules.life;
  double pounce = Rules.pounces.toDouble(), crouch = Rules.crouchSeconds;
  double grace = 0, wind = 0;
  double _pounceX = 0, _pounceY = 0, _shotWait = 0;
  final _bitten = <Object>{};

  final parts = <Part>[];
  final things = <Thing>[];
  final foes = <Foe>[];
  final dangers = <Danger>[];
  final yarns = <YarnBall>[];
  final shots = <Shot>[];
  final sweeps = <Sweep>[];
  final record = Record();

  int wave = 0;
  double waveTime = 0, _calm = 0;
  int _next = 0;
  int kibble = 0;

  /// Picks still to make before the next wave.
  int picks = Rules.firstPicks;
  List<Card> cards = [];
  Card? chosen;
  Foe? boss;
  bool _beaten = false;

  final _cues = <Cue>[];
  List<Cue> takeCues() {
    final out = [..._cues];
    _cues.clear();
    return out;
  }

  void _cue(String kind, double x, double y, [double size = 0, String t = '']) =>
      _cues.add(Cue(kind, x, y, size, t));

  bool get crouching =>
      phase == Phase.fight && !holding && !pouncing && crouch > 0;
  bool get playing => phase == Phase.fight;

  // ------------------------------------------------------------ the finger

  /// The finger went down asking for the cat to be at ([gx], [gy]).
  void press(double gx, double gy) {
    if (phase != Phase.fight) return;
    holding = true;
    _aim(gx, gy);
    if (pounce >= 1 && _d(x, y, goalX, goalY) > Rules.pounceMinimum) {
      pounce -= 1;
      pouncing = true;
      _bitten.clear();
      final d = _d(x, y, goalX, goalY), k = math.min(1, Rules.pounceReach / d);
      _pounceX = x + (goalX - x) * k;
      _pounceY = y + (goalY - y) * k;
      record.pounces++;
      _cue('pounce', x, y);
    }
  }

  void drag(double gx, double gy) {
    if (holding) _aim(gx, gy);
  }

  void release() => holding = false;

  void _aim(double gx, double gy) {
    goalX = gx.clamp(9, Rules.width - 9);
    goalY = gy.clamp(26, height - 16);
  }

  // ------------------------------------------------------------- the clock

  void step(double real) {
    final dt = math.min(real, 1 / 30);
    phaseTime += dt;
    switch (phase) {
      case Phase.intro:
        y = height * .72;
        goalX = x;
        goalY = y;
        if (phaseTime >= 2.6) _go(Phase.picking);
      case Phase.picking:
        break;
      case Phase.merging:
        if (phaseTime >= (chosen?.kind == CardKind.merge ? 1.9 : 1.15)) {
          _settle();
        }
      case Phase.bossIntro:
        if (phaseTime >= 1.6) {
          _go(Phase.fight);
          _cue('music-boss', 0, 0);
        }
      case Phase.fight:
        _fight(dt);
      case Phase.won || Phase.lost:
        break;
    }
  }

  void _go(Phase p) {
    phase = p;
    phaseTime = 0;
    holding = false;
    pouncing = false;
  }

  void _fight(double real) {
    // Slow while the cat crouches; the crouch itself runs on real seconds.
    var dt = real;
    if (crouching) {
      crouch -= real;
      dt = real * Rules.crouchPace;
      if (crouch <= 0) crouch = -.0001;
    } else if (holding) {
      crouch = math.min(Rules.crouchSeconds, crouch + Rules.crouchRefill * real);
    }
    time += dt;
    record.seconds += real;
    grace = math.max(0, grace - dt);
    pounce = math.min(
      Rules.pounces.toDouble(),
      pounce + real / Rules.pounceRefill,
    );
    _fly(real);
    _spawn(dt);
    _fire(dt);
    for (final f in foes) {
      _foe(f, dt);
    }
    _things(dt);
    _flying(dt);
    foes.removeWhere((f) => f.dead || f.gone);
    dangers.removeWhere((b) => b.dead);
    yarns.removeWhere((b) => b.dead);
    shots.removeWhere((s) => s.dead);
    sweeps.removeWhere((s) => s.age >= s.seconds && s.turned);
    if (phase != Phase.fight) return;
    if (_beaten) {
      _win();
    } else {
      _progress(dt);
    }
  }

  void _fly(double dt) {
    final before = x;
    if (pouncing) {
      final d = _d(x, y, _pounceX, _pounceY), go = Rules.pounceSpeed * dt;
      final k = d <= go ? 1.0 : go / d;
      final ax = x, ay = y;
      x += (_pounceX - x) * k;
      y += (_pounceY - y) * k;
      _bite(ax, ay);
      grace = math.max(grace, Rules.pounceGrace);
      if (k == 1) {
        pouncing = false;
        _cue('land', x, y);
      }
    } else if (holding) {
      final d = _d(x, y, goalX, goalY);
      if (d > .01) {
        // Nearly on the finger; only the last dots ease in.
        final go = math.min(d, math.min(Rules.flySpeed, d * 24 + 20) * dt);
        x += (goalX - x) / d * go;
        y += (goalY - y) / d * go;
      }
      if (wind != 0) x = (x + wind * dt).clamp(9, Rules.width - 9);
    }
    vx = dt > 0 ? (x - before) / dt : 0;
  }

  /// Everything along the pounce from ([ax], [ay]) to where the cat is now.
  void _bite(double ax, double ay) {
    double off(double px, double py) {
      final dx = x - ax, dy = y - ay, l = dx * dx + dy * dy;
      final t = l == 0
          ? 0.0
          : (((px - ax) * dx + (py - ay) * dy) / l).clamp(0.0, 1.0);
      return _d(px, py, ax + dx * t, ay + dy * t);
    }

    for (final b in yarns) {
      if (b.back || b.dead) continue;
      if (off(b.x, b.y) < Rules.pounceWidth + b.radius) {
        b.back = true;
        record.bats++;
        _aimBack(b);
        _cue('bat', b.x, b.y);
      }
    }
    for (final f in foes) {
      if (f.dead || _bitten.contains(f)) continue;
      if (off(f.x, f.y) < Rules.pounceWidth + f.radius) {
        _bitten.add(f);
        if (f.kind == FoeKind.robot) {
          f.tipped = 3;
          _cue('tip', f.x, f.y);
        }
        _hurt(f, Rules.pounceDamage, bite: true);
        _cue('bite', f.x, f.y);
      }
    }
    for (final t in things) {
      if (t.at == 'worn' && !_bitten.contains(t) && off(t.x, t.y) < 20) {
        _bitten.add(t);
        _hurtWorn(t, Rules.pounceDamage);
      }
    }
  }

  void _aimBack(YarnBall b) {
    final to = _nearest(b.x, b.y);
    final a = to == null
        ? -math.pi / 2
        : math.atan2(to.y - b.y, to.x - b.x);
    b.vx = math.cos(a) * 190;
    b.vy = math.sin(a) * 190;
    b.age = 0;
  }

  Foe? _nearest(double px, double py, {Set<Object>? but, double reach = 999}) {
    Foe? best;
    var far = reach;
    for (final f in foes) {
      if (f.dead || f.y < -6 || (but?.contains(f) ?? false)) continue;
      final d = _d(px, py, f.x, f.y) - (f.kind == FoeKind.thief && f.state == 2 ? 30 : 0);
      if (d < far) {
        far = d;
        best = f;
      }
    }
    return best;
  }

  // ------------------------------------------------------------- our side

  /// Where a part sits, from the middle of the craft.
  static V seat(Mount m) => switch (m) {
    Mount.nose => V(0, -20),
    Mount.left => V(-17, 3),
    Mount.right => V(17, 3),
    Mount.back => V(0, -4),
    Mount.tail => V(0, 17),
  };

  void _fire(double dt) {
    if (!holding) return;
    _shotWait -= dt;
    while (_shotWait <= 0) {
      _shotWait += Rules.shotEvery;
      for (final k in const [-3.0, 3.0]) {
        shots.add(Shot(x + k, y - 14, 0, -330, Rules.shotDamage / 2));
      }
    }
    for (final p in parts) {
      p.wait -= dt;
      if (p.wait > 0) continue;
      if (foes.isEmpty) {
        p.wait = .1;
        continue;
      }
      p.wait += p.every;
      _shoot(p);
      for (var i = 0; i < p.count(Mod.more); i++) {
        _later.add((time + .16 * (i + 1), p));
      }
    }
    _later.removeWhere((e) {
      if (e.$1 > time) return false;
      if (parts.contains(e.$2)) _shoot(e.$2);
      return true;
    });
  }

  final _later = <(double, Part)>[];

  /// Pieces born while shots are being looked through; they join after.
  final _pieces = <Shot>[];

  double _angle(Mount m) => switch (m) {
    Mount.nose || Mount.back => -math.pi / 2,
    Mount.left => -math.pi * .72,
    Mount.right => -math.pi * .28,
    Mount.tail => math.pi / 2,
  };

  void _shoot(Part p) {
    final s = seat(p.mount), px = x + s.x, py = y + s.y, a = _angle(p.mount);
    switch (p.travel) {
      case PartKind.fish:
        for (final k in const [-.35, .35]) {
          shots.add(
            Shot(px, py, math.cos(a + k) * 90, math.sin(a + k) * 90, 3.6 * p.power,
                part: p, life: 3.2)
              ..radius = 3 * p.size
              ..bounces = p.count(Mod.bounce),
          );
        }
        _cue('fish', px, py);
      case PartKind.yarn:
        final to = _nearest(px, py);
        final b = to == null ? a : math.atan2(to.y - py, to.x - px);
        shots.add(
          Shot(px, py, math.cos(b) * 150, math.sin(b) * 150, 3.4 * p.power,
              part: p, life: 4)
            ..radius = 5 * p.size
            ..bounces = 3 + 3 * p.count(Mod.bounce),
        );
        _cue('yarn', px, py);
      case PartKind.rod:
        final side = random.nextBool() ? 1 : -1, w = math.pi * .52;
        sweeps.add(
          Sweep(p, px, py, 52 * p.size, .26, a - w * side, a + w * side)
            ..turned = p.count(Mod.bounce) == 0,
        );
        _cue('rod', px, py);
      case PartKind.bell:
        sweeps.add(
          Sweep(p, px, py, 58 * p.size, .55, 0, 0)
            ..turned = p.count(Mod.bounce) == 0,
        );
        _cue('bell', px, py);
    }
  }

  /// [part] landed on [f]: damage, its effect, and its pieces.
  void _land(Part part, Foe f, double damage, double hx, double hy) {
    if (part.travel == PartKind.fish) _cue('pop', hx, hy, 5);
    switch (part.effect) {
      case PartKind.fish:
        final r = 15 * part.size;
        _cue('boom', hx, hy, r);
        for (final o in foes) {
          if (!o.dead && o != f && _d(o.x, o.y, hx, hy) < r + o.radius) {
            _hurt(o, damage * .6);
          }
        }
        for (final t in things) {
          if (t.at == 'worn' && _d(t.x, t.y, hx, hy) < r + 8) {
            _hurtWorn(t, damage * .5);
          }
        }
      case PartKind.yarn:
        if (f.kind != FoeKind.boss) f.bound = 2.6;
        _cue('bind', f.x, f.y);
      case PartKind.rod:
        if (f.kind != FoeKind.boss) {
          final d = math.max(1, _d(x, y, f.x, f.y));
          f.pushX += (x - f.x) / d * 60;
          f.pushY += (y - f.y) / d * 60;
        }
      case PartKind.bell:
        f.stun = math.max(f.stun, f.kind == FoeKind.boss ? .25 : 1.0);
        _cue('dizzy', f.x, f.y - f.radius);
    }
    _hurt(f, damage);
    for (var i = 0; i < part.count(Mod.split); i++) {
      final a = random.nextDouble() * 6.28;
      for (var k = 0; k < 3; k++) {
        _pieces.add(
          Shot(hx, hy, math.cos(a + k * 2.09) * 130, math.sin(a + k * 2.09) * 130,
              damage * .3, part: part, life: .45)
            ..shard = true
            ..radius = 2
            ..hit.add(f),
        );
      }
    }
  }

  void _hurt(Foe f, double damage, {bool bite = false, bool shared = false}) {
    if (f.dead) return;
    // An empty-handed thief keeps its lid shut; with its hands full it cannot.
    if (f.shut && !bite) damage *= Rules.shutTakes;
    f.health -= damage;
    // One blink, then a rest, so the face stays readable under steady fire.
    if (f.flash <= -.22) f.flash = .05;
    if (f.bound > 0 && !shared) {
      for (final o in foes) {
        if (o != f && !o.dead && o.bound > 0 && _d(o.x, o.y, f.x, f.y) < 60) {
          _hurt(o, damage * .4, shared: true);
        }
      }
    }
    if (f.health > 0) return;
    f.dead = true;
    record.kills++;
    kibble += f.kind == FoeKind.dust ? 1 : 3;
    _cue(f.kind == FoeKind.boss ? 'boss-down' : 'down', f.x, f.y, f.radius);
    final t = f.prey;
    if (t != null && t.at == 'carried') {
      t.at = 'falling';
      t.sway = 0;
      _cue('drop', t.x, t.y);
    }
    if (f.kind == FoeKind.boss) _beaten = true;
  }

  void _hurtWorn(Thing t, double damage) {
    t.health -= damage;
    if (t.flash <= -.22) t.flash = .05;
    if (t.health > 0) return;
    t.at = 'falling';
    t.sway = 0;
    if (t.keep == Keep.fan) wind = 0;
    _cue('drop', t.x, t.y);
    _cue('down', t.x, t.y, 9);
  }

  void _flying(double dt) {
    for (final s in shots) {
      s.life -= dt;
      final p = s.part;
      if (p != null && !s.shard && p.travel == PartKind.fish) {
        if (s.target == null || s.target!.dead || s.hit.contains(s.target)) {
          s.target = _nearest(s.x, s.y, but: s.hit);
        }
        final t = s.target;
        if (t != null) {
          final want = math.atan2(t.y - s.y, t.x - s.x);
          var a = math.atan2(s.vy, s.vx);
          final turn = math.atan2(math.sin(want - a), math.cos(want - a));
          a += turn.clamp(-6.5 * dt, 6.5 * dt);
          final v = math.min(210.0, _d(0, 0, s.vx, s.vy) + 190 * dt);
          s.vx = math.cos(a) * v;
          s.vy = math.sin(a) * v;
        }
      }
      final ax = s.x, ay = s.y;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      if (s.life <= 0 || s.y < -20 || s.y > height + 20 || s.x < -20 || s.x > 155) {
        s.dead = true;
        continue;
      }
      _strike(s, ax, ay);
    }
    for (final w in sweeps) {
      _sweep(w, dt);
    }
    shots.addAll(_pieces);
    _pieces.clear();
    for (final b in dangers) {
      b.age += dt;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      if (b.y > height + 6 || b.y < -20 || b.x < -6 || b.x > 141) b.dead = true;
      if (!b.dead && _d(b.x, b.y, x, y - 2) < 3.6) {
        if (_hit()) b.dead = true;
      }
    }
    for (final b in yarns) {
      b.age += dt;
      b.x += b.vx * dt + (b.back ? 0 : math.cos(b.age * 5) * 14 * dt);
      b.y += b.vy * dt;
      if (b.back) {
        for (final f in foes) {
          if (!f.dead && _d(f.x, f.y, b.x, b.y) < f.radius + b.radius) {
            _hurt(f, f.kind == FoeKind.boss ? 26 : 14);
            f.stun = math.max(f.stun, f.kind == FoeKind.boss ? 0 : .5);
            _cue('boom', b.x, b.y, 12);
            b.dead = true;
            break;
          }
        }
        if (!b.dead) {
          for (final t in things) {
            if (t.at == 'worn' && _d(t.x, t.y, b.x, b.y) < 13) {
              _hurtWorn(t, 22);
              _cue('boom', b.x, b.y, 12);
              b.dead = true;
              break;
            }
          }
        }
      } else {
        if (b.x < 6 || b.x > 129) b.vx = b.x < 6 ? b.vx.abs() : -b.vx.abs();
        if (_d(b.x, b.y, x, y - 2) < b.radius + 3 && _hit()) b.dead = true;
      }
      if (b.y > height + 10 || b.y < -16 || b.x < -16 || b.x > 151) b.dead = true;
    }
  }

  void _strike(Shot s, double ax, double ay) {
    double off(double px, double py) {
      final dx = s.x - ax, dy = s.y - ay, l = dx * dx + dy * dy;
      final t = l == 0
          ? 0.0
          : (((px - ax) * dx + (py - ay) * dy) / l).clamp(0.0, 1.0);
      return _d(px, py, ax + dx * t, ay + dy * t);
    }

    final p = s.part;
    for (final t in things) {
      if (t.at == 'worn' && !s.hit.contains(t) && off(t.x, t.y) < 8 + s.radius) {
        _hurtWorn(t, s.damage);
        _cue('spark', s.x, s.y);
        s.hit.add(t);
        if (p == null || s.bounces-- <= 0) {
          s.dead = true;
          return;
        }
      }
    }
    for (final f in foes) {
      if (f.dead || s.hit.contains(f)) continue;
      if (off(f.x, f.y) > f.radius + s.radius) continue;
      final through = p != null && p.count(Mod.pierce) > 0;
      // The robot swallows what comes at its mouth.
      if (f.guarding && !through && s.vy < 0 && s.vy.abs() > s.vx.abs() && ay > f.y) {
        _cue('guard', s.x, f.y + f.radius);
        s.dead = true;
        return;
      }
      s.hit.add(f);
      if (p == null) {
        _hurt(f, s.damage);
        _cue('spark', s.x, s.y);
        s.dead = true;
        return;
      }
      if (s.shard) {
        _hurt(f, s.damage);
        s.dead = true;
        return;
      }
      _land(p, f, s.damage, s.x, s.y);
      if (p.travel == PartKind.yarn && s.bounces > 0) {
        s.bounces--;
        final to = _nearest(s.x, s.y, but: s.hit, reach: 90);
        if (to != null) {
          final a = math.atan2(to.y - s.y, to.x - s.x);
          s.vx = math.cos(a) * 165;
          s.vy = math.sin(a) * 165;
          return;
        }
        if (s.hit.length < 12 && foes.where((o) => !o.dead).length > 1) {
          s.hit
            ..clear()
            ..add(f);
          s.vx = -s.vx;
          return;
        }
      } else if (p.travel == PartKind.fish && s.bounces > 0) {
        s.bounces--;
        s.life = 1.6;
        return;
      }
      if (through && s.hit.length <= 1 + 2 * p.count(Mod.pierce)) return;
      s.dead = true;
      return;
    }
  }

  void _sweep(Sweep w, double dt) {
    final before = w.t;
    w.age += dt;
    final s = seat(w.part.mount);
    w.x = x + s.x;
    w.y = y + s.y;
    final p = w.part;
    if (w.age >= w.seconds && !w.turned) {
      // Bounced: it comes back and hits again.
      w.turned = true;
      w.age = 0;
      w.hit.clear();
      return;
    }
    bool over(double px, double py, double r) {
      final d = _d(px, py, w.x, w.y);
      if (p.travel == PartKind.bell) return d < w.t * w.reach + r;
      if (d > w.reach + r) return false;
      final a = math.atan2(py - w.y, px - w.x), slack = (r + 4) / math.max(8, d);
      final from = w.from + (w.to - w.from) * before;
      final to = w.from + (w.to - w.from) * w.t;
      final lo = math.min(from, to) - slack, hi = math.max(from, to) + slack;
      for (final k in const [-2 * math.pi, 0.0, 2 * math.pi]) {
        if (a + k >= lo && a + k <= hi) return true;
      }
      return false;
    }

    final damage = (p.travel == PartKind.rod ? 6.5 : 4.2) * p.power;
    for (final f in foes.toList()) {
      if (f.dead || w.hit.contains(f) || !over(f.x, f.y, f.radius)) continue;
      w.hit.add(f);
      if (f.guarding && p.count(Mod.pierce) == 0 && w.y > f.y + 8 && (f.x - w.x).abs() < 12) {
        _cue('guard', f.x, f.y + f.radius);
        continue;
      }
      _land(p, f, damage, f.x, f.y);
    }
    for (final t in things) {
      if (w.hit.contains(t)) continue;
      if (t.at == 'worn' && over(t.x, t.y, 8)) {
        w.hit.add(t);
        _hurtWorn(t, damage);
      }
      // A line also reels in what is falling.
      if (t.at == 'falling' && p.effect == PartKind.rod && over(t.x, t.y, 8)) {
        w.hit.add(t);
        _caught(t);
      }
    }
  }

  bool _hit([int cost = Rules.hitCost]) {
    if (grace > 0 || phase != Phase.fight) return false;
    life -= cost;
    record.hits++;
    grace = Rules.hurtGrace;
    _cue('ouch', x, y);
    if (life <= 0) {
      life = 0;
      _go(Phase.lost);
      _cue('lost', x, y);
    }
    return true;
  }

  // ------------------------------------------------------------ the others

  void _spawn(double dt) {
    if (boss != null) return;
    waveTime += dt;
    final entries = waves[wave].entries;
    if (_order == null || _orderWave != wave) {
      _order = [...entries]..sort((a, b) => a.at.compareTo(b.at));
      _orderWave = wave;
    }
    while (_next < _order!.length && _order![_next].at <= waveTime) {
      final e = _order![_next++];
      foes.add(Foe(e.kind, e.x, e.y, path: e.path, tough: 1 + Rules.tougher * wave)
          ..act = 1.1);
    }
  }

  List<Entry>? _order;
  int _orderWave = -1;

  void _foe(Foe f, double dt) {
    f.flash = math.max(-1, f.flash - dt);
    if (f.dead) return;
    f.age += dt;
    f.tipped = math.max(0, f.tipped - dt);
    f.bound = math.max(0, f.bound - dt);
    f.x += f.pushX * dt * 4;
    f.y += f.pushY * dt * 4;
    f.pushX *= math.max(0, 1 - dt * 6);
    f.pushY *= math.max(0, 1 - dt * 6);
    if (f.stun > 0) {
      f.stun -= dt;
      if (f.kind != FoeKind.boss) return;
    }
    final go = dt * (f.bound > 0 ? .5 : 1);
    switch (f.kind) {
      case FoeKind.dust:
        f.y += 38 * go;
        switch (f.path) {
          case 1:
            f.x = f.homeX + math.sin(f.age * 2.4) * 24 + f.pushX;
          case 2:
            f.x += 26 * go;
          case 3:
            f.x -= 26 * go;
        }
        if (f.y > height + 12) f.gone = true;
      case FoeKind.thief:
        _thief(f, go);
      case FoeKind.sprayer:
        _hover(f, 52, go);
        f.act -= go;
        f.tell = f.act < .5 && f.act > 0 ? 1 : 0;
        if (f.act <= 0 && f.y > 20) {
          f.act = 2.7;
          for (final k in const [-.2, 0.0, .2]) {
            _danger(f.x, f.y + 6, math.atan2(y - f.y, x - f.x) + k, 72);
          }
          _cue('spray', f.x, f.y);
        }
      case FoeKind.spinner:
        _hover(f, 44, go);
        f.act -= go;
        f.tell = f.act < .6 && f.act > 0 ? 1 : 0;
        if (f.act <= 0 && f.y > 20) {
          f.act = 2.5;
          final a = math.atan2(y - f.y, x - f.x).clamp(.5, 2.64);
          yarns.add(YarnBall(f.x, f.y + 9, math.cos(a) * 46, math.sin(a) * 46));
          _cue('roll', f.x, f.y);
        }
      case FoeKind.robot:
        f.y += (f.tipped > 0 ? 4 : 16) * go;
        if (f.tipped <= 0) f.x += (x - f.x).clamp(-14.0, 14.0) * go;
        if (f.y > height + 14) f.gone = true;
      case FoeKind.boss:
        _boss(f, dt);
    }
    if (!f.dead &&
        !pouncing &&
        f.stun <= 0 &&
        _d(f.x, f.y, x, y - 2) < f.radius * .7 + 4) {
      _hit(f.kind == FoeKind.dust ? 1 : Rules.hitCost);
    }
  }

  void _hover(Foe f, double at, double dt) {
    if (f.y < at) {
      f.y += math.min(44, (at - f.y) * 3 + 6) * dt;
    } else {
      f.x = (f.x + math.cos(f.age * .9 + f.homeX) * 16 * dt).clamp(12, 123);
    }
  }

  void _thief(Foe f, double dt) {
    final t = f.prey;
    switch (f.state) {
      case 0:
        if (t == null || t.at != 'home') {
          // The thing nearest to this thief that nobody else is after.
          Thing? best;
          for (final o in things) {
            if (o.at != 'home' || foes.any((g) => g != f && !g.dead && g.prey == o)) continue;
            if (best == null || (o.x - f.x).abs() < (best.x - f.x).abs()) best = o;
          }
          f.prey = best;
          if (best == null) {
            _hover(f, 70, dt);
            // Nothing left to take: it leaves.
            if (f.age > 9) {
              f.y -= 60 * dt;
              if (f.y < -14) f.gone = true;
            }
            return;
          }
        }
        final to = f.prey!, tx = to.homeX, ty = to.homeY - 14;
        final d = _d(f.x, f.y, tx, ty);
        if (d < 1.5) {
          f.state = 1;
          f.act = Rules.grabSeconds;
          _cue('grab', to.x, to.y);
          return;
        }
        final v = math.min(d, Rules.thiefDive * dt);
        f.x += (tx - f.x) / d * v;
        f.y += (ty - f.y) / d * v;
      case 1:
        f.act -= dt;
        if (t!.at != 'home') {
          f.state = 0;
          f.prey = null;
        } else if (f.act <= 0) {
          f.state = 2;
          t.at = 'carried';
          record.grabbed++;
          _cue('taken', t.x, t.y);
        }
      case 2:
        f.y -= (height - 42) / Rules.escapeSeconds * dt;
        f.x = (f.x + math.sin(f.age * 3) * 12 * dt).clamp(12, 123);
        t!
          ..x = f.x
          ..y = f.y + 17;
        if (f.y < -14) {
          f.gone = true;
          t.at = 'stolen';
          record.stolen++;
          _cue('stolen', f.x, 8, 0, t.keep.title);
        }
    }
  }

  void _things(double dt) {
    for (final t in things) {
      t.flash = math.max(-1, t.flash - dt);
      if (t.at != 'falling') continue;
      t.sway += dt;
      t.y += Rules.fallSpeed * dt;
      t.x += (math.cos(t.sway * 3) * 10 + (t.homeX - t.x) * .25) * dt;
      if (_d(t.x, t.y, x, y) < Rules.catchReach + (pouncing ? 6 : 0)) {
        _caught(t);
      } else if (t.y >= t.homeY) {
        t
          ..at = 'home'
          ..x = t.homeX
          ..y = t.homeY;
        _cue('thud', t.x, t.y);
      }
    }
  }

  void _caught(Thing t) {
    record.caught++;
    kibble += 5;
    life = math.min(Rules.life, life + Rules.catchHeal);
    _cue('caught', t.x, t.y, 0, t.keep.name);
    t
      ..at = 'home'
      ..x = t.homeX
      ..y = t.homeY;
  }

  void _danger(double px, double py, double a, double v) {
    if (dangers.length >= Rules.maxDanger) return;
    dangers.add(Danger(px, py, math.cos(a) * v, math.sin(a) * v));
  }

  // -------------------------------------------------------------- the boss

  int _turn = 0;
  double laneX = 0, laneWarn = 0, laneOn = 0;

  /// Where the stolen things sit on the boss.
  static V worn(Keep k) => switch (k) {
    Keep.teddy => V(-31, 4),
    Keep.ball => V(0, -34),
    Keep.fan => V(31, 4),
  };

  void _boss(Foe f, double dt) {
    f.y += (58 - f.y) * math.min(1, dt * 2);
    // It lines itself up with the lane it is about to flood.
    final aim = laneWarn > 0 || laneOn > 0
        ? laneX
        : 67.5 + math.sin(f.age * .55) * 26;
    f.x += (aim - f.x) * math.min(1, dt * 6);
    final angry = f.health < f.kind.health / 2;
    for (final t in things) {
      if (t.at != 'worn') continue;
      final s = worn(t.keep);
      t
        ..x = f.x + s.x
        ..y = f.y + s.y;
      t.sway -= dt;
      if (t.sway > 0) continue;
      switch (t.keep) {
        // A second face that copies the boss: more of everything to dodge.
        case Keep.teddy:
          t.sway = 2.4;
          for (var i = 0; i < 6; i++) {
            _danger(t.x, t.y, i * math.pi / 3 + f.age, 46);
          }
          _cue('spray', t.x, t.y);
        case Keep.ball:
          t.sway = 3.4;
          final a = math.atan2(y - t.y, x - t.x);
          yarns.add(YarnBall(t.x, t.y, math.cos(a) * 82, math.sin(a) * 82, football: true));
          _cue('roll', t.x, t.y);
        case Keep.fan:
          t.sway = 3.2;
          wind = wind > 0 ? -34 : 34;
          _cue('wind', t.x, t.y, wind);
      }
    }
    f.act -= dt;
    f.tell = f.act < .5 && f.act > 0 ? 1 : 0;
    if (f.act <= 0) {
      _turn++;
      if (_turn % 3 == 0) {
        f.act = 2.4;
        final a = math.atan2(y - f.y, x - f.x).clamp(.5, 2.64);
        for (final k in angry ? const [-.45, .45] : const [0.0]) {
          yarns.add(YarnBall(f.x, f.y + 20, math.cos(a + k) * 52, math.sin(a + k) * 52));
        }
        _cue('roll', f.x, f.y + 20);
      } else {
        f.act = angry ? 1.5 : 1.9;
        final a = math.atan2(y - f.y, x - f.x), n = angry ? 4 : 3;
        for (var i = -n; i <= n; i++) {
          _danger(f.x, f.y + 18, a + i * .24 + (_turn.isOdd ? .12 : 0), 62);
        }
        _cue('spray', f.x, f.y + 18);
      }
    }
    if (angry) {
      // Its own big attack: a jet of water down one lane, warned well ahead.
      if (laneOn > 0) {
        laneOn -= dt;
        if ((x - laneX).abs() < 13 && y > f.y) _hit();
      } else if (laneWarn > 0) {
        laneWarn -= dt;
        if (laneWarn <= 0) {
          laneOn = .55;
          _cue('jet', laneX, f.y);
        }
      } else {
        _lane -= dt;
        if (_lane <= 0) {
          _lane = 4.2;
          laneX = x.clamp(20, 115);
          laneWarn = 1.1;
          _cue('warn', laneX, f.y);
        }
      }
    }
  }

  double _lane = 1.5;

  // ---------------------------------------------------------- the run itself

  void _progress(double dt) {
    if (boss != null) {
      record.bossSeconds += dt;
      return;
    }
    if (_next < waves[wave].entries.length || foes.isNotEmpty) return;
    if (things.any((t) => t.at == 'falling')) return;
    _calm += dt;
    if (_calm < .8) return;
    _calm = 0;
    dangers.clear();
    yarns.clear();
    shots.clear();
    sweeps.clear();
    _later.clear();
    wave++;
    _next = 0;
    waveTime = 0;
    life = math.min(Rules.life, life + 2);
    picks = wave == Rules.boxAfter ? 2 : 1;
    _cards();
    _go(Phase.picking);
    _cue(picks > 1 ? 'box' : 'clear', x, y);
  }

  Card _attach(PartKind k) {
    final taken = {for (final p in parts) p.mount};
    var m = plan[k]!;
    if (taken.contains(m)) m = Mount.values.firstWhere((e) => !taken.contains(e));
    return Card.attach(k, m);
  }

  void _cards() {
    final out = <Card>[];
    final have = {for (final p in parts) p.travel, for (final p in parts) p.effect};
    final single = [...PartKind.values.where((k) => !have.contains(k))]..shuffle(random);
    final room = parts.length < Mount.values.length;
    if (parts.isEmpty) {
      cards = [for (final k in single.take(3)) _attach(k)];
      return;
    }
    // Two full parts: a merge is certain, in one direction or the other.
    final full = [...parts.where((p) => !p.merged && p.full)]..shuffle(random);
    if (full.length >= 2) {
      out.add(Card.merge(full[0], full[1]));
      out.add(Card.merge(full[1], full[0]));
    }
    // Parts already changed once come first, so a merge is in reach.
    final open = <Card>[
      for (final p in parts)
        if (!p.merged && !p.full)
          for (final m in Mod.values)
            if (!p.mods.contains(m)) Card.change(p, m),
    ]..shuffle(random);
    open.sort((a, b) => b.part!.mods.length.compareTo(a.part!.mods.length));
    final singles = parts.where((p) => !p.merged).length;
    if (out.isEmpty && singles < 2 && room && single.isNotEmpty) {
      out.addAll(single.take(2).map(_attach));
    }
    while (out.length < 3 && open.isNotEmpty) {
      final c = open.removeAt(0);
      if (out.any((o) => o.mod == c.mod)) continue;
      // Leave one place for a part while there is room.
      if (out.length == 2 && room && single.isNotEmpty && !out.any((o) => o.kind == CardKind.attach)) break;
      out.add(c);
    }
    final more = single.isNotEmpty ? single : ([...PartKind.values]..shuffle(random));
    for (final k in more) {
      if (out.length >= 3 || !room) break;
      if (!out.any((o) => o.partKind == k)) out.add(_attach(k));
    }
    cards = out;
  }

  bool get canRedraw => kibble >= Rules.redraw;
  void redraw() {
    if (phase != Phase.picking || !canRedraw) return;
    kibble -= Rules.redraw;
    _cards();
  }

  void choose(Card c) {
    if (phase != Phase.picking || !cards.contains(c)) return;
    chosen = c;
    if (c.kind == CardKind.change) c.part!.mods.add(c.mod!);
    _go(Phase.merging);
    _cue('chose', x, y);
  }

  /// The moment two pieces meet (seconds into [Phase.merging]).
  static double meets(Card c) => switch (c.kind) {
    CardKind.attach => .62,
    CardKind.change => .4,
    CardKind.merge => 1.1,
  };

  void _settle() {
    final c = chosen;
    chosen = null;
    if (c != null) {
      switch (c.kind) {
        case CardKind.attach:
          parts.add(Part(c.partKind!, c.mount!));
        case CardKind.change:
          break;
        case CardKind.merge:
          parts
            ..remove(c.part)
            ..remove(c.other)
            ..add(Part.merge(c.part!, c.other!));
          if (record.mergedAt < 0) record.mergedAt = wave.toDouble();
      }
    }
    grace = 1;
    if (--picks > 0) {
      _cards();
      _go(Phase.picking);
      return;
    }
    if (wave >= waves.length && boss == null) {
      _startBoss();
    } else {
      _go(Phase.fight);
      _cue('wave', 0, 0, wave + 1);
    }
  }

  void _startBoss() {
    boss = Foe(FoeKind.boss, 67.5, -40)..act = 2.4;
    foes.add(boss!);
    for (final t in things) {
      if (t.at != 'stolen') continue;
      t
        ..at = 'worn'
        ..health = 150
        ..sway = 2 + t.keep.index * .7
        ..x = 67.5 + worn(t.keep).x
        ..y = -40 + worn(t.keep).y;
    }
    _go(Phase.bossIntro);
    _cue('boss', 0, 0);
  }

  int get stars => things.where((t) => t.at == 'home').length;

  void _win() {
    laneOn = laneWarn = wind = 0;
    // What is in the air comes home; what the boss still wore is lost with it.
    for (final t in things) {
      if (t.at == 'worn') t.at = 'stolen';
      if (t.at == 'falling' || t.at == 'carried') {
        t
          ..at = 'home'
          ..x = t.homeX
          ..y = t.homeY;
      }
    }
    dangers.clear();
    yarns.clear();
    wind = 0;
    _go(Phase.won);
    _cue('won', x, y);
  }
}
