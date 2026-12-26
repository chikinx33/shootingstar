import 'dart:math' as math;
import 'dart:ui';

import 'dots.dart';
import 'rules.dart';
import 'trial.dart';

/// A spark, ring or word left behind by a [Cue]. Drawing only.
class Bit {
  Bit(this.kind, this.x, this.y, this.life, {this.vx = 0, this.vy = 0, this.size = 1, this.color = Kraft.white, this.text = ''});
  final String kind, text;
  final double life, size;
  final Color color;
  double x, y, vx, vy, age = 0;
  double get t => (age / life).clamp(0, 1);
}

/// Draws one frame of the trial, 135 dots wide.
class TrialPainter {
  TrialPainter(this.art, this.t);
  final DotArt art;
  final Trial t;
  final bits = <Bit>[];
  final random = math.Random(3);

  /// Real seconds since the screen opened, and since the last step.
  double clock = 0, shake = 0, flash = 0;

  /// The card pressed once, waiting for the second press.
  Card? held;
  bool paused = false;
  String hint = '';

  double get h => t.height;
  static const w = Rules.width;

  int _beat(double fps, int n) => (clock * fps).floor() % n;

  // --------------------------------------------------------------- effects

  void burst(double x, double y, int n, List<Color> colors, {double speed = 70, double size = 2, double life = .45}) {
    for (var i = 0; i < n; i++) {
      final a = random.nextDouble() * 6.283, v = speed * (.35 + random.nextDouble() * .65);
      bits.add(Bit('spark', x, y, life * (.6 + random.nextDouble() * .4),
          vx: math.cos(a) * v, vy: math.sin(a) * v,
          size: size * (.6 + random.nextDouble() * .6), color: colors[i % colors.length]));
    }
  }

  void puff(double x, double y, double r, {double late = 0}) {
    for (var i = 0; i < 6; i++) {
      final a = i * 1.047 + random.nextDouble();
      bits.add(Bit('puff', x + math.cos(a) * r * .5, y + math.sin(a) * r * .5, .28 + random.nextDouble() * .2,
          vx: math.cos(a) * 26, vy: math.sin(a) * 26, size: r * (.45 + random.nextDouble() * .3))
        ..age = -late);
    }
    bits.add(Bit('ring', x, y, .22, size: r * 1.7, color: const Color(0xFFFFF8C8))..age = -late);
  }

  void word(String s, double x, double y, {Color color = Kraft.white, double life = .9, bool big = false}) =>
      bits.add(Bit('word', x, y, life, vy: -16, size: big ? 2 : 1, text: s, color: color));

  void advance(double dt, double worldDt) {
    clock += dt;
    shake = math.max(0, shake - dt * 14);
    flash = math.max(0, flash - dt * 9);
    for (final b in bits) {
      final d = b.kind == 'word' ? dt : worldDt;
      b.age += d;
      if (b.age < 0) continue;
      b.x += b.vx * d;
      b.y += b.vy * d;
      if (b.kind == 'spark') {
        b.vx *= 1 - d * 3;
        b.vy *= 1 - d * 3;
      }
    }
    bits.removeWhere((b) => b.age >= b.life);
    if (bits.length > 260) bits.removeRange(0, bits.length - 260);
  }

  // ----------------------------------------------------------------- frame

  static const _effect = {
    PartKind.fish: Color(0xFFFF9F2A),
    PartKind.yarn: Color(0xFFFF9AA6),
    PartKind.rod: Color(0xFFE83A48),
    PartKind.bell: Color(0xFFFFE24E),
  };

  void paint(Canvas c) {
    c.save();
    c.scale(2);
    if (t.phase == Phase.picking || t.phase == Phase.merging) {
      _bench(c);
    } else if (t.phase == Phase.won || t.phase == Phase.lost) {
      _field(c);
      _result(c);
    } else {
      _field(c);
      _hud(c);
    }
    if (flash > .5) DotArt.box(c, 0, 0, w, h, Kraft.white);
    if (paused) _pause(c);
    c.restore();
  }

  void _ground(Canvas c) {
    // The camera leans a little with the cat, over the 171-dot-wide yard.
    final lean = (18 + (t.x - w / 2) * .24).clamp(0.0, 36.0).roundToDouble();
    final top = h - 165, plain = Paint()..filterQuality = FilterQuality.none;
    c.drawImageRect(art.yard, Rect.fromLTWH(lean, 0, w, 165), Rect.fromLTWH(0, top, w, 165), plain);
    c.drawImageRect(art.road, Rect.fromLTWH(lean, 341 - top - 26, w, top), Rect.fromLTWH(0, 0, w, top), plain);
  }

  void _field(Canvas c) {
    c.save();
    if (shake > .2) {
      c.translate((random.nextDouble() * 2 - 1) * shake, (random.nextDouble() * 2 - 1) * shake);
    }
    _ground(c);
    _yard(c);
    final slow = t.crouching;
    if (slow) DotArt.box(c, 0, 0, w, h, const Color(0x3A1A1236));

    // Shadows on the ground keep the air layer apart from the picture.
    for (final f in t.foes) {
      DotArt.disc(c, f.x + 5, f.y + 12, f.radius * .7, const Color(0x33201840));
    }
    if (t.laneWarn > 0 || t.laneOn > 0) _lane(c);
    for (final s in t.sweeps) {
      _sweep(c, s);
    }
    _threads(c);
    for (final f in t.foes) {
      _foe(c, f);
    }
    for (final k in t.things) {
      if (k.at == 'carried' || k.at == 'falling' || k.at == 'worn') _thing(c, k);
    }
    for (final s in t.shots) {
      _shot(c, s);
    }
    _bits(c, front: false);
    if (t.phase != Phase.lost) _cat(c);
    for (final b in t.yarns) {
      DotArt.disc(c, b.x + 2, b.y + 4, b.radius, const Color(0x44201840));
      if (b.football) {
        art.centre(c, 'keep-ball', b.x, b.y);
        DotArt.ring(c, b.x, b.y, 9, _beat(8, 2) == 0 ? Kraft.cheeseLit : Kraft.white);
      } else {
        art.put(c, b.back ? 'back-yarn' : 'yarn', b.x, b.y, frame: _beat(10, 3));
      }
    }
    for (final b in t.dangers) {
      DotArt.disc(c, b.x, b.y, 4, const Color(0x66201840));
      art.put(c, 'shot', b.x, b.y, frame: _beat(9, 2));
    }
    _bits(c, front: true);
    if (t.wind != 0) _wind(c);
    c.restore();
  }

  void _yard(Canvas c) {
    for (final k in t.things) {
      // A picnic mat marks the place even when it is empty.
      final wanted = t.foes.any((f) => f.kind == FoeKind.thief && f.prey == k && f.state < 2);
      final lit = wanted && _beat(6, 2) == 0;
      DotArt.box(c, k.homeX - 11, k.homeY + 5, 22, 6, Kraft.dark);
      DotArt.box(c, k.homeX - 10, k.homeY + 6, 20, 4, lit ? Kraft.tomato : Kraft.tape);
      for (var i = 0; i < 5; i++) {
        DotArt.box(c, k.homeX - 9 + i * 4, k.homeY + 6 + (i.isEven ? 0 : 2), 2, 2, lit ? Kraft.white : Kraft.cheese);
      }
      if (k.at == 'home') {
        final held = t.foes.any((f) => f.prey == k && f.state == 1);
        art.centre(c, 'keep-${k.keep.name}', k.homeX + (held ? _beat(20, 2) * 2 - 1 : 0), k.homeY - 2, frame: _beat(8, 2));
      }
      if (wanted) art.say(c, '!', k.homeX, k.homeY - 24 - _beat(6, 2), big: true, color: Kraft.tomato, rim: Kraft.white, align: .5);
    }
  }

  void _thing(Canvas c, Thing k) {
    final name = 'keep-${k.keep.name}';
    if (k.at == 'falling') {
      // A little parachute napkin, and a ring where the cat should be.
      DotArt.ring(c, k.x, k.y, 13 + _beat(6, 3).toDouble(), _beat(6, 2) == 0 ? Kraft.white : Kraft.cheeseLit);
    }
    if (k.at == 'worn') {
      DotArt.disc(c, k.x, k.y, 12, const Color(0xFF8C1C48));
      DotArt.ring(c, k.x, k.y, 12, Kraft.dark);
      DotArt.ring(c, k.x, k.y, 11, _beat(4, 2) == 0 ? const Color(0xFFFF2484) : const Color(0xFFA01468));
    }
    art.centre(c, name, k.x, k.y, frame: _beat(12, 2), white: k.flash > 0);
    if (k.at == 'worn' && k.health < 150) {
      DotArt.box(c, k.x - 9, k.y + 13, 18, 3, Kraft.dark);
      DotArt.box(c, k.x - 8, k.y + 14, 16 * k.health / 150, 1, Kraft.cheeseLit);
    }
  }

  void _foe(Canvas c, Foe f) {
    final white = f.flash > 0, n = _beat(5, 2);
    final x = f.x + (f.stun > 0 ? _beat(16, 2) : 0), y = f.y;
    switch (f.kind) {
      case FoeKind.dust:
        art.put(c, 'dust', x, y, frame: n, white: white);
      case FoeKind.thief:
        art.put(c, f.shut ? 'thief-shut' : 'thief', x, y, frame: f.state == 2 ? 1 : 0, white: white);
        if (f.state == 2 && _beat(4, 2) == 0) {
          art.say(c, '!', x + 11, y - 16, color: Kraft.white, rim: Kraft.tomato);
        }
      case FoeKind.sprayer:
        art.put(c, 'sprayer', x + (f.tell > 0 ? _beat(18, 2) : 0), y, frame: n, white: white);
        if (f.tell > 0) DotArt.disc(c, x, y + 13, 1 + _beat(14, 3).toDouble(), Kraft.tomato);
      case FoeKind.spinner:
        art.put(c, 'spinner', x, y + (f.tell > 0 ? _beat(18, 2) : 0), frame: n, white: white);
      case FoeKind.robot:
        art.put(c, 'robot', x, y, frame: n, white: white, turn: f.tipped > 0 ? 2 : 0);
        if (f.guarding) {
          // The mouth it swallows shots with.
          for (var i = -9; i <= 9; i += 2) {
            final d = 13 - (i * i) / 22;
            DotArt.box(c, x + i, y + d + _beat(8, 2), 2, 2, i % 4 == 0 ? const Color(0xFF38C8F4) : Kraft.white);
          }
        }
      case FoeKind.boss:
        final angry = f.health < f.kind.health / 2;
        art.put(c, 'boss', x + (angry ? _beat(14, 2) : 0), y, frame: n, white: white);
    }
    if (f.stun > 0 || f.tipped > 0) {
      for (var i = 0; i < 3; i++) {
        final a = clock * 7 + i * 2.09;
        DotArt.box(c, x + math.cos(a) * 9, y - f.radius - 3 + math.sin(a) * 3, 2, 2, const Color(0xFFFFE24E));
      }
    }
    if (f.kind != FoeKind.dust && f.kind != FoeKind.boss && f.health < f.full) {
      DotArt.box(c, x - 8, y - f.radius - 6, 16, 3, Kraft.dark);
      DotArt.box(c, x - 7, y - f.radius - 5, (14 * f.health / f.full).clamp(1.0, 14.0), 1, const Color(0xFF7FD46A));
    }
  }

  void _threads(Canvas c) {
    final bound = [for (final f in t.foes) if (f.bound > 0) f];
    for (var i = 0; i < bound.length; i++) {
      final f = bound[i];
      for (var k = i + 1; k < bound.length; k++) {
        final o = bound[k];
        if ((o.x - f.x).abs() + (o.y - f.y).abs() < 84) {
          DotArt.line(c, f.x, f.y, o.x, o.y, const Color(0xFFFF9AA6), gap: 2, size: 2);
        }
      }
      DotArt.ring(c, f.x, f.y, f.radius + 2, const Color(0xFFFF9AA6));
      DotArt.ring(c, f.x, f.y + 1, f.radius, const Color(0xFFD8607C));
    }
  }

  void _shot(Canvas c, Shot s) {
    final p = s.part;
    if (p == null) {
      art.put(c, 'my-shot', s.x, s.y);
      return;
    }
    final tint = _effect[p.effect]!;
    if (s.shard) {
      DotArt.box(c, s.x - 1, s.y - 1, 3, 3, Kraft.dark);
      DotArt.box(c, s.x, s.y, 2, 2, tint);
      return;
    }
    if (p.travel == PartKind.fish) {
      final a = math.atan2(s.vy, s.vx);
      for (var i = 1; i < 4; i++) {
        DotArt.box(c, s.x - math.cos(a) * (4 + i * 3), s.y - math.sin(a) * (4 + i * 3), 3.0 - i * .6, 3.0 - i * .6, i == 1 ? Kraft.white : tint);
      }
      // Eight headings: up or slanting, in quarter turns.
      final e = ((a + math.pi / 2) / (math.pi / 4)).round() % 8;
      art.centre2(c, e.isEven ? 'fish-up' : 'fish-di', s.x, s.y, e ~/ 2, p.size > 1.3 ? 2 : 1);
    } else {
      DotArt.line(c, s.x, s.y, s.x - s.vx * .09, s.y - s.vy * .09, tint, gap: 2, size: 2);
      art.put(c, 'my-yarn', s.x, s.y, frame: _beat(14, 3), zoom: p.size > 1.3 ? 2 : 1);
    }
  }

  void _sweep(Canvas c, Sweep s) {
    if (s.age >= s.seconds) return;
    final tint = _effect[s.part.effect]!;
    if (s.part.travel == PartKind.bell) {
      final r = s.t * s.reach;
      DotArt.ring(c, s.x, s.y, r + 1, Kraft.dark);
      DotArt.ring(c, s.x, s.y, r, tint, thick: s.t < .6 ? 3 : 2);
      if (r > 14) DotArt.ring(c, s.x, s.y, r - 9, Kraft.white);
      return;
    }
    // A line whipped round with the feather at its end, and its wake.
    double at(double k) => s.from + (s.to - s.from) * k;
    for (var i = 0; i < 9; i++) {
      final k = s.t - i * .055;
      if (k < 0) break;
      final a = at(k), z = 5.0 - i * .5;
      DotArt.disc(c, s.x + math.cos(a) * s.reach, s.y + math.sin(a) * s.reach, z, i < 3 ? Kraft.white : tint);
      DotArt.disc(c, s.x + math.cos(a) * s.reach * .72, s.y + math.sin(a) * s.reach * .72, z * .5, tint);
    }
    final a = at(s.t), ex = s.x + math.cos(a) * s.reach, ey = s.y + math.sin(a) * s.reach;
    DotArt.line(c, s.x, s.y, ex, ey, Kraft.dark, size: 2);
    DotArt.line(c, s.x, s.y, ex, ey, Kraft.white);
    DotArt.disc(c, ex, ey, 5, Kraft.dark);
    DotArt.disc(c, ex, ey, 4, Kraft.tomato);
    DotArt.disc(c, ex - 1, ey - 1, 2, const Color(0xFFFF8078));
  }

  void _lane(Canvas c) {
    final y = t.boss?.y ?? 40;
    if (t.laneOn > 0) {
      DotArt.box(c, t.laneX - 14, y + 20, 28, h, const Color(0xFF1C86C4));
      DotArt.box(c, t.laneX - 12, y + 20, 24, h, const Color(0xFF38C8F4));
      DotArt.box(c, t.laneX - 6, y + 20, 12, h, Kraft.white);
      for (var i = 0; i < 14; i++) {
        final q = (i * 23 + clock * 420) % (h - y);
        DotArt.box(c, t.laneX - 11 + (i * 7) % 20, y + 20 + q, 2, 7, const Color(0xFFD8FBFF));
      }
    } else if (_beat(10, 2) == 0) {
      for (var q = y + 24; q < h; q += 9) {
        DotArt.box(c, t.laneX - 14, q, 2, 5, Kraft.tomato);
        DotArt.box(c, t.laneX + 12, q, 2, 5, Kraft.tomato);
      }
      art.say(c, '!', t.laneX, h * .55, big: true, color: Kraft.tomato, rim: Kraft.white, align: .5);
    }
  }

  void _wind(Canvas c) {
    for (var i = 0; i < 12; i++) {
      final v = (clock * 120 + i * 47) % 175;
      final x = t.wind > 0 ? v - 20 : 155 - v;
      DotArt.box(c, x, 70 + (i * 61) % (h - 100), 12, 1, const Color(0xAAFFFFFF));
    }
  }

  void _bits(Canvas c, {required bool front}) {
    for (final b in bits) {
      if (b.age < 0) continue;
      if (const {'word', 'star', 'claw'}.contains(b.kind) != front) continue;
      switch (b.kind) {
        case 'spark':
          final s = math.max(1.0, b.size * (1 - b.t) + .5);
          DotArt.box(c, b.x, b.y, s, s, b.color);
        case 'puff':
          final r = b.size * (1 - b.t * b.t);
          DotArt.disc(c, b.x, b.y, r + 1, Kraft.dark);
          DotArt.disc(c, b.x, b.y, r, b.t < .25 ? Kraft.white : (b.t < .6 ? Kraft.cheeseLit : Kraft.cheese));
        case 'ring':
          DotArt.ring(c, b.x, b.y, b.size * math.sqrt(b.t), b.color, thick: b.t < .5 ? 2 : 1);
        case 'word':
          art.say(c, b.text, b.x.clamp(26, 109), b.y, big: b.size > 1, color: b.color, rim: Kraft.dark, align: .5);
        case 'ghost':
          // Speed streaks, thinning out behind the leap.
          final r = 7 * (1 - b.t);
          DotArt.disc(c, b.x, b.y, r + 1, Kraft.cheese);
          DotArt.disc(c, b.x, b.y, r, const Color(0xFFFFF8C8));
        case 'star':
          // A comic burst: eight points that snap out, then hollow.
          final r = b.size * math.min(1, b.t * 5 + .4);
          for (final (k, col) in [(1.0, Kraft.dark), (.86, Kraft.cheese), (.62, const Color(0xFFFFF8C8))]) {
            if (b.t > .7 && k < .8) break;
            for (var i = 0; i < 8; i++) {
              final a = i * math.pi / 4 + .2, l = r * k * (i.isEven ? 1 : .72);
              for (var q = 0.0; q < l; q += 2) {
                DotArt.disc(c, b.x + math.cos(a) * q, b.y + math.sin(a) * q, (1 - q / l) * r * .42 * k, col);
              }
            }
          }
        case 'claw':
          for (var i = -1; i <= 1; i++) {
            final l = 17 * math.min(1.0, b.t * 4), cut = b.t > .5 ? (b.t - .5) * 34 : 0.0;
            for (final (size, col) in [(5.0, Kraft.dark), (3.0, Kraft.white)]) {
              DotArt.line(c, b.x + i * 8 + 7 - cut * .4, b.y - l + cut, b.x + i * 8 - 7, b.y + l, col, size: size);
            }
          }
      }
    }
  }

  // --------------------------------------------------------------- the cat

  void _cat(Canvas c) {
    var x = t.x, y = t.y;
    if (t.phase == Phase.intro) {
      _intro(c);
      return;
    }
    if (t.crouching) {
      // Gathering itself: the bottom wiggles, and the reach shows.
      x += _beat(14, 2) * 2 - 1;
      y += 2;
      for (var i = 0; i < 28; i++) {
        final a = i * math.pi / 14 + clock * .6;
        DotArt.box(c, t.x + math.cos(a) * Rules.pounceReach, t.y + math.sin(a) * Rules.pounceReach, 2, 2, t.pounce >= 1 ? Kraft.cheeseLit : const Color(0xFFA094B0));
      }
    }
    DotArt.disc(c, x + 6, y + 14, 11, const Color(0x33201840));
    final blink = t.grace > 0 && !t.pouncing && _beat(14, 2) == 0 && t.record.hits > 0 && t.phase == Phase.fight;
    if (!blink) craft(c, x, y, t.parts);
    if (t.phase == Phase.won) return;
    // Paws: pounces left.
    for (var i = 0; i < Rules.pounces; i++) {
      final full = t.pounce >= i + 1;
      art.put(c, full ? 'paw' : 'paw-empty', x + (i == 0 ? -22 : 22), y - 17);
    }
  }

  /// The craft with [parts] on it. [zoom] is whole.
  void craft(Canvas c, double x, double y, List<Part> parts, {int zoom = 1, Mount? empty, bool flames = true}) {
    bool has(Mount m) => parts.any((p) => p.mount == m);
    void hull(String n, {int frame = 0}) => art.put(c, 'ship0-$n', x, y, zoom: zoom, frame: frame);
    final z = zoom.toDouble();
    if (has(Mount.left)) hull('wing_l@sunshine');
    if (has(Mount.right)) hull('wing_r@sunshine');
    if (flames) hull('flame_base', frame: _beat(12, 4));
    for (final p in parts) {
      if (p.mount == Mount.tail) _partAt(c, p, x, y + 17 * z, zoom);
    }
    hull('base');
    if (has(Mount.nose)) hull('nose@sunshine');
    if (parts.length > 1) hull('armor@sunshine');
    hull('canopy');
    for (final p in parts) {
      if (p.mount == Mount.tail) continue;
      final s = Trial.seat(p.mount);
      _partAt(c, p, x + s.x * z, y + (p.mount == Mount.back ? 10 : s.y) * z, zoom);
    }
    if (empty != null && _beat(4, 2) == 0) {
      final s = Trial.seat(empty);
      DotArt.ring(c, x + s.x * z, y + s.y * z, 9 * z, Kraft.white, thick: zoom);
    }
  }

  void _partAt(Canvas c, Part p, double x, double y, int zoom) {
    if (p.merged) {
      art.centre(c, 'part-${p.effect.name}', x + 3 * zoom, y + 3 * zoom, zoom: zoom);
      art.centre(c, 'part-${p.travel.name}', x - 2 * zoom, y - 2 * zoom, zoom: zoom);
      final a = clock * 4;
      for (var i = 0; i < 3; i++) {
        DotArt.box(c, x + math.cos(a + i * 2.09) * 12 * zoom, y + math.sin(a + i * 2.09) * 12 * zoom, 2, 2, const Color(0xFFFFE24E));
      }
    } else {
      art.centre(c, 'part-${p.travel.name}', x, y, zoom: zoom);
    }
  }

  List<Part> get _plan => [for (final e in Trial.plan.entries) Part(e.key, e.value)];

  void _intro(Canvas c) {
    final s = t.phaseTime, y = t.y;
    if (s < 1) {
      craft(c, t.x + (s > .7 ? _beat(24, 2) * 2 - 1 : 0), y - (s * 10).clamp(0, 8), _plan);
    } else {
      craft(c, t.x, y - 8 * (1 - ((s - 1) * 1.4).clamp(0, 1)), const []);
      final k = ((s - 1) / .9).clamp(0.0, 1.0);
      if (k < 1) {
        for (final p in _plan) {
          final m = Trial.seat(p.mount), d = math.max(1.0, math.sqrt(m.x * m.x + m.y * m.y));
          final go = k * k * 170 + k * 30;
          _partAt(c, p, t.x + m.x + m.x / d * go, y + m.y + m.y / d * go - math.sin(k * 3.1) * 14, 1);
        }
      }
    }
    if (s < 2.2) {
      DotArt.tape(c, 24, 58, 87, 19);
      art.say(c, '민지네 집', w / 2, 60, big: true, align: .5);
    }
  }

  // ------------------------------------------------------------------- hud

  void _hud(Canvas c) {
    // How far the visit has come: one stitch a wave, the last is the boss.
    final n = waves.length + 1, each = (w - 8) / n;
    for (var i = 0; i < n; i++) {
      final done = t.boss != null ? i < n - 1 : i < t.wave, now = t.boss != null ? i == n - 1 : i == t.wave;
      DotArt.box(c, 4 + i * each, 3, each - 1, 3, Kraft.dark);
      DotArt.box(c, 5 + i * each, 4, each - 3, 1, done ? Kraft.cheese : (now && _beat(3, 2) == 0 ? Kraft.white : const Color(0xFF7466B8)));
    }
    for (var i = 0; i < Rules.life ~/ 2; i++) {
      final s = art.size('icon-heart'), x = 5 + i * (s.width + 1), left = t.life - i * 2;
      art.corner(c, 'icon-heart', x, 9, shadow: true);
      if (left > 0) {
        c.save();
        if (left == 1) c.clipRect(Rect.fromLTWH(x, 9, (s.width / 2).ceilToDouble(), s.height));
        art.corner(c, 'icon-heart', x, 9 + (t.life <= 2 ? _beat(6, 2).toDouble() : 0));
        c.restore();
      }
    }
    art.corner(c, 'icon-pause', w - 14, 9);
    final b = t.boss;
    if (b != null) {
      DotArt.box(c, 14, 24, w - 28, 5, Kraft.dark);
      DotArt.box(c, 15, 25, (w - 30) * (b.health / b.kind.health).clamp(0, 1), 3, Kraft.tomato);
      DotArt.box(c, 15 + (w - 30) / 2, 24, 1, 5, Kraft.white);
    }
    if (t.phase == Phase.bossIntro) {
      final k = t.phaseTime / 1.6;
      final x = k < .25 ? 220 - k * 4 * 153 : (k > .8 ? 67 - (k - .8) * 5 * 220 : 67.0);
      DotArt.box(c, 0, h * .42, w, 32, Kraft.dark);
      DotArt.box(c, 0, h * .42 + 2, w, 1, Kraft.tomato);
      DotArt.box(c, 0, h * .42 + 29, w, 1, Kraft.tomato);
      art.say(c, '분무 대위 스프리츠', x.toDouble(), h * .42 + 9, big: true, color: Kraft.white, align: .5);
    }
    if (hint.isNotEmpty) {
      final wide = art.wide(hint) + 8;
      DotArt.tape(c, (w - wide) / 2, 33, wide, 11);
      art.say(c, hint, w / 2, 35, align: .5);
    }
  }

  // ----------------------------------------------------------------- cards

  /// Where card [i] of the picking screen lies.
  Rect cardAt(int i) {
    final top = h * .37, each = math.min(52.0, (h - top - 30) / 3);
    return Rect.fromLTWH(5, (top + i * each).roundToDouble(), w - 10, (each - 7).roundToDouble());
  }

  Rect get redrawAt => Rect.fromLTWH(35, h - 23, 65, 15);
  Rect get againAt => Rect.fromLTWH(14, h * .5 + 66, w - 28, 25);

  void _bench(Canvas c) {
    // The workbench is the bottom of a big box: cardboard, not a dark void.
    DotArt.box(c, 0, 0, w, h, const Color(0xFFB9824E));
    for (var y = 0.0; y < h; y += 8) {
      DotArt.box(c, 0, y, w, 1, const Color(0xFFAA7443));
    }
    final open = t.phase == Phase.merging;
    final floor = open ? h : (h * .37 - 6).roundToDouble();
    // Through the open flaps: today's sky.
    DotArt.box(c, 7, 0, w - 14, floor, const Color(0xFF8FD8F0));
    c.save();
    c.clipRect(Rect.fromLTWH(7, 0, w - 14, floor));
    final grass = open ? 62.0 : 16.0;
    DotArt.box(c, 7, floor - grass, w - 14, grass, const Color(0xFF93AB74));
    DotArt.box(c, 7, floor - grass - 1, w - 14, 1, const Color(0xFFA9BD84));
    art.put(c, 'cloud', 26 + (clock * 3) % 130 - 20, 22, frame: 1);
    art.put(c, 'cloud', 112 - (clock * 2) % 120, 48, frame: 1);
    if (open) art.put(c, 'cloud', 30 + (clock * 2) % 90, h * .62, frame: 1);
    c.restore();
    DotArt.box(c, 4, 0, 3, floor, Kraft.lip);
    DotArt.box(c, w - 7, 0, 3, floor, Kraft.lip);
    DotArt.box(c, 4, floor, w - 8, 3, Kraft.lip);

    final cx = w / 2, cy = open ? h * .36 : floor * .5 + 7;
    if (t.phase == Phase.merging) {
      _join(c, cx, cy);
      return;
    }
    final card = held;
    var parts = t.parts;
    Mount? empty;
    if (card != null) {
      switch (card.kind) {
        case CardKind.attach:
          parts = [...t.parts, Part(card.partKind!, card.mount!)];
        case CardKind.merge:
          parts = [
            for (final p in t.parts) if (p != card.part && p != card.other) p,
            Part.merge(card.part!, card.other!),
          ];
        case CardKind.change:
          empty = card.part!.mount;
      }
    }
    craft(c, cx, cy + math.sin(clock * 3), parts, zoom: 2, empty: empty);

    for (final (i, k) in t.cards.indexed) {
      // They drop in one after another.
      final late = ((t.phaseTime - i * .07) / .22).clamp(0.0, 1.0);
      if (late <= 0) continue;
      var r = cardAt(i).translate(0, ((1 - late) * (1 - late) * 90).roundToDouble());
      final on = k == held;
      if (on) r = r.translate(0, -2);
      _card(c, r, k, on);
    }
    final can = t.canRedraw, r = redrawAt;
    DotArt.board(c, r, lip: can ? 3 : 0, ribs: false, face: can ? Kraft.tape : Kraft.shade, shade: can ? Kraft.face : Kraft.shade, edge: Kraft.lip);
    final ink = can ? Kraft.ink : Kraft.soft;
    art.say(c, '다시 뽑기', r.left + 7, r.top + 5, color: ink);
    art.put(c, 'kibble', r.left + 45, r.top + 8);
    art.say(c, '${Rules.redraw}', r.left + 49, r.top + 5, color: ink);
    // What is in the bowl.
    final n = '${t.kibble}', wide = art.wide(n) + 11;
    DotArt.tape(c, w - 11 - wide, 4, wide, 11);
    art.put(c, 'kibble', w - 6 - wide, 9);
    art.say(c, n, w - 2 - wide, 6);
  }

  void _card(Canvas c, Rect r, Card k, bool on) {
    final merge = k.kind == CardKind.merge;
    DotArt.board(c, r,
        lip: 4,
        face: on ? Kraft.cheeseLit : (merge ? const Color(0xFFFFD27A) : Kraft.face),
        shade: on ? Kraft.cheese : Kraft.shade,
        edge: on || merge ? Kraft.cheeseLip : Kraft.lip);
    final ph = r.height - 10, px = r.left + 4, py = r.top + 6;
    DotArt.box(c, px, py, 38, ph, Kraft.dark);
    final tint = switch (k.kind) {
      CardKind.attach => const Color(0xFFA9C8D0),
      CardKind.change => const Color(0xFFF6CCC4),
      CardKind.merge => const Color(0xFFB068E8),
    };
    DotArt.box(c, px + 1, py + 1, 36, ph - 2, tint);
    final mx = px + 19, my = py + ph / 2;
    c.save();
    c.clipRect(Rect.fromLTWH(px + 1, py + 1, 36, ph - 2));
    switch (k.kind) {
      case CardKind.attach:
        art.centre(c, 'part-${k.partKind!.name}', mx, my, zoom: 2);
      case CardKind.change:
        art.centre(c, 'part-${k.part!.travel.name}', mx - 8, my + 5);
        art.centre(c, 'mod-${k.mod!.name}', mx + 4, my - 5, zoom: 2);
      case CardKind.merge:
        // The two keep bumping into each other.
        final gap = 4 + 7 * (math.sin(clock * 5).abs());
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4 + clock;
          DotArt.line(c, mx, my, mx + math.cos(a) * 30, my + math.sin(a) * 30, const Color(0xFFD8A8F8), size: 2);
        }
        art.centre(c, 'part-${k.part!.travel.name}', mx - gap, my);
        art.centre(c, 'part-${k.other!.travel.name}', mx + gap, my);
    }
    c.restore();
    final tx = px + 43;
    art.say(c, k.title, tx, r.top + 5, big: true);
    final lines = k.line.split('\n');
    for (var i = 0; i < lines.length; i++) {
      art.say(c, lines[i], tx, r.top + 20 + i * 9, color: Kraft.soft);
    }
    if (k.kind == CardKind.change) {
      for (var i = 0; i < 2; i++) {
        final full = i < k.part!.mods.length;
        DotArt.box(c, r.right - 17 + i * 7, r.top + 8, 6, 6, Kraft.dark);
        DotArt.box(c, r.right - 16 + i * 7, r.top + 9, 4, 4, full ? Kraft.tomato : (_beat(4, 2) == 0 ? Kraft.cheeseLit : Kraft.tape));
      }
    }
    if (on) {
      final hy = r.bottom - 9 + _beat(5, 2) * 2;
      art.put(c, 'hand', r.right - 13, hy);
    }
  }

  void _join(Canvas c, double cx, double cy) {
    final k = t.chosen!, s = t.phaseTime, hit = Trial.meets(k), after = s - hit;
    // Rays behind, once it has clicked.
    if (after > 0) {
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6 + clock * .8;
        DotArt.line(c, cx + math.cos(a) * 26, cy + math.sin(a) * 26, cx + math.cos(a) * 62, cy + math.sin(a) * 62, i.isEven ? const Color(0xFFFFF8C8) : const Color(0xFFFFE24E), size: 3);
      }
    }
    final jolt = after > 0 && after < .18 ? _beat(30, 2) * 4 - 2 : 0;
    switch (k.kind) {
      case CardKind.attach:
        final p = Part(k.partKind!, k.mount!), m = Trial.seat(p.mount);
        if (after < 0) {
          craft(c, cx, cy, t.parts, zoom: 2, empty: p.mount);
          final q = (s / hit).clamp(0.0, 1.0), e = q * q * q, d = math.max(1.0, math.sqrt(m.x * m.x + m.y * m.y));
          _partAt(c, p, cx + m.x * 2 + m.x / d * (1 - e) * 110, cy + m.y * 2 + (m.y / d * 90 - 26) * (1 - e), 2);
        } else {
          craft(c, cx + jolt, cy, [...t.parts, p], zoom: 2);
        }
      case CardKind.change:
        craft(c, cx + jolt, cy, t.parts, zoom: 2);
        final m = Trial.seat(k.part!.mount), q = (s / hit).clamp(0.0, 1.0);
        if (after < 0) {
          art.centre(c, 'mod-${k.mod!.name}', cx + m.x * 2 * q, 6 + (cy + m.y * 2 - 6) * q * q, zoom: 2);
        } else if (after < .3) {
          DotArt.ring(c, cx + m.x * 2, cy + m.y * 2, after * 110, Kraft.white, thick: 2);
        }
      case CardKind.merge:
        final rest = [for (final p in t.parts) if (p != k.part && p != k.other) p];
        final a = k.part!, b = k.other!;
        if (after < 0) {
          craft(c, cx, cy + 14 * math.min(1, s * 3), rest, zoom: 2);
          // They lift off, circle faster and faster, and slam together.
          final q = (s / hit).clamp(0.0, 1.0), r = 44 * math.sin(q * math.pi).clamp(0.0, 1.0) + 2;
          final turn = q * q * 16;
          for (final (p, o) in [(a, 0.0), (b, math.pi)]) {
            final m = Trial.seat(p.mount), lift = math.min(1.0, q * 3);
            final ox = math.cos(turn + o) * r, oy = math.sin(turn + o) * r * .6 - 18;
            _partAt(c, p, cx + m.x * 2 * (1 - lift) + ox * lift, cy + m.y * 2 * (1 - lift) + oy * lift, 2);
          }
        } else {
          final one = Part.merge(a, b);
          craft(c, cx + jolt, cy + 14 * (1 - math.min(1, after * 3)), [...rest, one], zoom: 2);
          final m = Trial.seat(one.mount);
          DotArt.ring(c, cx + m.x * 2, cy + m.y * 2, after * 190, Kraft.white, thick: 3);
        }
    }
    if (after > 0) {
      final name = switch (k.kind) {
        CardKind.attach => k.partKind!.title,
        CardKind.change => k.mod!.title,
        CardKind.merge => '${k.part!.travel.title}×${k.other!.travel.title}',
      };
      final y = h * .68 + (after < .12 ? 6 : 0);
      DotArt.tape(c, 10, y, w - 20, 21, color: k.kind == CardKind.merge ? Kraft.cheeseLit : Kraft.tape);
      art.say(c, name, w / 2, y + 3, big: true, align: .5);
      final line = switch (k.kind) {
        CardKind.attach => k.partKind!.travel,
        CardKind.change => k.mod!.line,
        CardKind.merge => '${k.part!.travel.travel} · ${k.other!.travel.effect}',
      };
      art.say(c, line, w / 2, y + 27, align: .5);
    }
  }

  // --------------------------------------------------------------- endings

  void _result(Canvas c) {
    final won = t.phase == Phase.won, s = t.phaseTime;
    if (s < .9) return;
    DotArt.box(c, 0, 0, w, h, const Color(0x661A1236));
    final up = ((1 - ((s - .9) / .3).clamp(0.0, 1.0)) * 120).roundToDouble();
    final top = (h * .5 - 100 + up).roundToDouble();
    DotArt.board(c, Rect.fromLTWH(7, top, w - 14, 152));
    DotArt.tape(c, 22, top - 7, w - 44, 21, color: won ? Kraft.cheeseLit : Kraft.tape);
    art.say(c, won ? '지켰다냥!' : '물러난다냥', w / 2, top - 4, big: true, align: .5);
    // The three things of the yard are the stars.
    for (final (i, k) in t.things.indexed) {
      final x = 30 + i * 37.5, on = s > 1.3 + i * .35, home = k.at == 'home';
      final hop = on ? math.max(0.0, 6 - ((s - 1.3 - i * .35) * 30 - 6).abs()) : 0.0;
      DotArt.box(c, x - 14, top + 52, 28, 4, Kraft.lip);
      if (on && home) {
        art.centre(c, 'keep-${k.keep.name}', x, top + 42 - hop, zoom: 1, frame: _beat(8, 2));
        art.centre(c, 'icon-heart', x, top + 27 - hop);
      } else {
        art.say(c, on ? '×' : '', x, top + 32, big: true, color: Kraft.soft, align: .5);
      }
      art.say(c, k.keep.title, x, top + 58, color: Kraft.soft, align: .5);
    }
    // Trial notes: what stage 1 is judged by.
    final r = t.record;
    final notes = <(String, String)>[
      ('덮치기', '${r.pounces}'),
      ('쳐낸 털실', '${r.bats}'),
      ('받은 살림', '${r.caught}/${r.grabbed}'),
      ('맞은 횟수', '${r.hits}'),
      ('첫 융합', r.mergedAt < 0 ? '-' : '${r.mergedAt.toInt()}번째 파도'),
      ('걸린 시간', '${r.seconds ~/ 60}:${(r.seconds.toInt() % 60).toString().padLeft(2, '0')}'),
    ];
    for (final (i, n) in notes.indexed) {
      final y = top + 76 + i * 11;
      art.say(c, n.$1, 20, y, color: Kraft.soft);
      art.say(c, n.$2, w - 20, y, align: 1);
    }
    final b = againAt;
    DotArt.board(c, b, lip: 5, ribs: false, face: Kraft.cheese, shade: const Color(0xFFE87420), edge: Kraft.cheeseLip);
    DotArt.box(c, b.left + 2, b.top + 2, b.width - 4, 2, Kraft.cheeseLit);
    art.say(c, '한 판 더', w / 2, b.top + 6, big: true, align: .5);
  }

  void _pause(Canvas c) {
    DotArt.box(c, 0, 0, w, h, const Color(0x991A1236));
    DotArt.board(c, Rect.fromLTWH(18, h * .4, w - 36, 48), lip: 0);
    DotArt.tape(c, 34, h * .4 - 7, w - 68, 17);
    art.say(c, '낮잠 중', w / 2, h * .4 - 6, big: true, align: .5);
    art.say(c, '누르면 다시 난다냥', w / 2, h * .4 + 23, align: .5);
  }
}
