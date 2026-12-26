part of 'engine.dart';

/// The household things a house keeps on its roof (docs/REBUILD_DESIGN.md,
/// chapter 5). Thieves carry them off; a boss wears what was taken.
enum Keep {
  teddy('인형을 되찾았다냥!', '인형을 빼앗겼다냥!'),
  ball('축구공을 되찾았다냥!', '축구공을 빼앗겼다냥!'),
  fan('선풍기를 되찾았다냥!', '선풍기를 빼앗겼다냥!'),
  lamp('스탠드를 되찾았다냥!', '스탠드를 빼앗겼다냥!'),
  plant('화분을 되찾았다냥!', '화분을 빼앗겼다냥!'),
  radio('라디오를 되찾았다냥!', '라디오를 빼앗겼다냥!'),
  quilt('이불을 되찾았다냥!', '이불을 빼앗겼다냥!'),
  pot('냄비를 되찾았다냥!', '냄비를 빼앗겼다냥!');

  const Keep(this.saved, this.lost);
  final String saved, lost;
}

/// The three things of each of a street's ten houses.
const houseKeeps = [
  [Keep.teddy, Keep.ball, Keep.fan],
  [Keep.radio, Keep.teddy, Keep.plant],
  [Keep.ball, Keep.lamp, Keep.quilt],
  [Keep.pot, Keep.fan, Keep.radio],
  [Keep.quilt, Keep.plant, Keep.ball],
  [Keep.lamp, Keep.pot, Keep.teddy],
  [Keep.fan, Keep.radio, Keep.quilt],
  [Keep.plant, Keep.teddy, Keep.lamp],
  [Keep.ball, Keep.quilt, Keep.pot],
  [Keep.radio, Keep.lamp, Keep.fan],
];

enum KeepState { home, carried, falling, stolen, worn }

class HouseKeep {
  HouseKeep(this.keep, this.lane) : position = Offset.zero;
  final Keep keep;

  /// Its mat on the roof: 84, 210 or 336 across the screen.
  final double lane;
  Offset position;
  KeepState state = KeepState.home;
  double sway = 0;

  /// Seconds left of the hop it makes when it lands on its mat.
  double hop = 0;
}

/// A yellow ball of yarn: pounce on it and it flies back.
class YarnBall {
  YarnBall(
    this.position,
    this.velocity, {
    this.from,
    this.football = false,
    this.toy = false,
  });
  Offset position, velocity;
  final Foe? from;

  /// The stolen football bounces off the walls and never rolls away soon.
  final bool football;

  /// Made of a red shot by a chick: it hurts nobody, a touch bats it.
  final bool toy;
  bool back = false;
  double age = 0;
  int left = 3;
  final struck = <Foe>{};
}

enum ZoneKind { steam, vine, lid }

/// A spot on the field that is about to hurt, then hurts for a while.
class DangerZone {
  DangerZone(this.kind, this.position, this.radius, this.warn, this.life)
    : warnTotal = warn,
      lifeTotal = life;
  final ZoneKind kind;
  final Offset position;
  final double radius, warnTotal, lifeTotal;
  double warn, life;
  bool get live => warn <= 0;
}

/// A telegraph: a thin warning line before a dash or a beam.
class DangerLine {
  DangerLine(this.origin, this.angle, this.total, {this.beam = false})
    : time = total;
  Offset origin;
  double angle, time;
  final double total;
  final bool beam;
}

extension HouseKeeps on GameEngine {
  /// Where a thing stands on its mat, in field coordinates.
  Offset keepHome(HouseKeep k) =>
      screenOrigin + Offset(k.lane, viewportHeight - 74);

  int get keepsHome => keeps.where((k) => k.state == KeepState.home).length;

  /// Which of the three stand on their mats, one bit each: the run's stars.
  int get keepsMask => [
    for (var i = 0; i < keeps.length; i++)
      if (keeps[i].state == KeepState.home) 1 << i,
  ].fold(0, (a, b) => a | b);

  void _layOutKeeps() {
    if (keeps.isNotEmpty || !screenMode || sortie != Sortie.house) return;
    final set = houseKeeps[stageIndex % houseKeeps.length];
    for (var i = 0; i < set.length; i++) {
      keeps.add(HouseKeep(set[i], 84.0 + i * 126));
    }
  }

  void _dropKeep(HouseKeep? k, Offset at) {
    if (k == null) return;
    k
      ..state = KeepState.falling
      ..position = at
      ..sway = 0;
  }

  void _updateKeeps(double dt) {
    _layOutKeeps();
    for (final k in keeps) {
      k.hop = math.max(0, k.hop - dt);
      if (k.state == KeepState.home) k.position = keepHome(k);
      if (k.state != KeepState.falling) continue;
      final home = keepHome(k);
      k.sway += dt;
      k.position += Offset(
        (math.cos(k.sway * 3) * 32 +
                (home.dx - k.position.dx) * .3 +
                gust.dx * .6) *
            dt,
        74 * dt,
      );
      final near = (k.position - position).distance < 46;
      if (!near && k.position.dy < home.dy) continue;
      k
        ..state = KeepState.home
        ..position = home
        ..hop = .5;
      if (!near) continue;
      keepsCaught++;
      _earnCharge(CommonUltimate.keepWorth, k.position);
      deck?.thanked++;
      hp = math.min(maxHp, hp + maxHp * (growth.thanks ? .15 : .1));
      pickupNotice = k.keep.saved;
      noticeTime = 1.4;
      visuals.emit(CombatCueKind.heal, position, source: 'keep', radius: 34);
      onEvent?.call('pickup');
    }
  }

  // ------------------------------------------------------------------ yarn

  void _updateYarns(double dt) {
    final field = fieldRect;
    for (final y in yarns) {
      y.age += dt;
      if (y.back) {
        final target = _yarnTarget(y);
        if (target != null) {
          y.velocity = _unit(target.position - y.position) * 560;
        }
        y.position += y.velocity * dt;
        for (final e in enemies) {
          if (e.hp <= 0 || e.retired || y.struck.contains(e)) continue;
          if ((e.position - y.position).distance > e.radius + 20) continue;
          y.struck.add(e);
          y.left--;
          _hit(
            e,
            (e.kind == 3 ? 150 : 130) * waveToughness * damageFactor,
            'swat',
          );
          if (e.kind != 3) e.stun = 1.6;
          shake = math.max(shake, .1);
          onEvent?.call('explosion');
          if (y.left <= 0) break;
        }
        continue;
      }
      y.position += y.velocity * dt;
      if ((y.position.dx < field.left + 14 && y.velocity.dx < 0) ||
          (y.position.dx > field.right - 14 && y.velocity.dx > 0)) {
        y.velocity = Offset(-y.velocity.dx, y.velocity.dy);
      }
      if (y.football && y.age < 7) {
        if ((y.position.dy < field.top + 60 && y.velocity.dy < 0) ||
            (y.position.dy > field.bottom - 90 && y.velocity.dy > 0)) {
          y.velocity = Offset(y.velocity.dx, -y.velocity.dy);
        }
      }
      if ((y.position - position).distance > 30) continue;
      if (pounceGrace > 0 || y.toy) {
        _batYarn(y);
      } else if (_hurt <= 0) {
        _damage(10, source: '털실');
        y.left = 0;
      }
    }
    yarns.removeWhere(
      (y) =>
          y.left <= 0 ||
          (y.back && y.age > 2.5) ||
          (y.toy && !y.back && y.age > 5) ||
          !field.inflate(60).contains(y.position),
    );
  }

  Foe? _yarnTarget(YarnBall y) {
    final from = y.from;
    if (from != null &&
        from.hp > 0 &&
        !from.retired &&
        !y.struck.contains(from)) {
      return from;
    }
    Foe? best;
    var near = double.infinity;
    for (final e in enemies) {
      if (e.hp <= 0 || e.retired || y.struck.contains(e)) continue;
      final d = (e.position - y.position).distance;
      if (d < near) {
        near = d;
        best = e;
      }
    }
    return best;
  }

  void _updateZones(double dt) {
    for (final z in zones) {
      if (z.warn > 0) {
        z.warn -= dt;
        if (z.warn <= 0) onEvent?.call('explosion');
        continue;
      }
      z.life -= dt;
      if (_hurt <= 0 &&
          z.life > 0 &&
          (z.position - position).distance < z.radius + hitRadius) {
        _damage(13, source: '바닥 함정');
      }
    }
    zones.removeWhere((z) => z.live && z.life <= 0);
  }
}
