import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/cat_tower.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';

/// A steady hand on the finger: it looks a third of a second ahead at a few
/// places around the cat, keeps out of the way of shots and planes, and
/// otherwise lines up with the nearest plane or gem.
Offset steer(GameEngine g, {double late = 0}) {
  final r = g.fieldRect.deflate(30);
  Offset? want;
  var near = double.infinity;
  for (final at in [...g.supplies.map((s) => s.position), ...g.crystals]) {
    final d = (at - g.position).distance;
    if (d < 170 && d < near) {
      near = d;
      want = at;
    }
  }
  // what a player would drop everything for: a falling thing, a thief, yarn
  for (final e in g.enemies) {
    if (careless) break;
    if ((e.job == FoeJob.thief || e.partKind == 4) && e.step == 2 && e.hp > 0) {
      want = Offset(e.position.dx, r.top + r.height * .86);
    }
  }
  for (final k in g.keeps) {
    if (k.state == KeepState.falling && !careless) want = k.position;
  }
  if (want == null) {
    var best = double.infinity;
    for (final e in g.enemies) {
      if (e.hp <= 0 || e.retired) continue;
      final d = (e.position.dx - g.position.dx).abs() + (e.kind == 3 ? -80 : 0);
      if (e.position.dy < g.position.dy - 60 && d < best) {
        best = d;
        want = Offset(e.position.dx, r.top + r.height * .76);
      }
    }
  }
  want ??= Offset(r.center.dx, r.top + r.height * .76);
  var choice = g.position, cost = double.infinity;
  for (var i = 0; i < 17; i++) {
    final reach = i == 0
        ? 0.0
        : i <= 8
        ? 34.0
        : 78.0;
    final a = i * math.pi / 4;
    var p = g.position + Offset(math.cos(a), math.sin(a)) * reach;
    p = Offset(p.dx.clamp(r.left, r.right), p.dy.clamp(r.top + 60, r.bottom));
    var c = (p - want).distance * .02;
    for (final s in g.shots) {
      if (!s.hostile) continue;
      for (final t in const [.05, .15, .3, .45]) {
        final d = (s.position + s.velocity * (t + late) - p).distance;
        if (d < 30) c += (30 - d) * .5;
      }
    }
    for (final y in g.yarns) {
      if (y.back) continue;
      for (final t in const [.0, .2, .4]) {
        final d = (y.position + y.velocity * (t + late) - p).distance;
        if (d < 48) c += (48 - d) * .5;
      }
    }
    for (final z in g.zones) {
      final d = (z.position - p).distance;
      if (z.warn < .7 && d < z.radius + 24) c += (z.radius + 24 - d) * .5;
    }
    for (final l in g.dangerLines) {
      final along = Offset(math.cos(l.angle), math.sin(l.angle));
      final to = p - l.origin;
      final off = (to.dx * along.dy - to.dy * along.dx).abs();
      if (off < 58) c += (58 - off) * .5;
    }
    for (final s in g.shots) {
      if (s.kind != 23) continue;
      final to = p - s.position, v = s.velocity / s.velocity.distance;
      final off = (to.dx * v.dy - to.dy * v.dx).abs();
      if (off < 50) c += (50 - off) * .5;
    }
    for (final e in g.enemies) {
      if (e.hp <= 0 || e.retired) continue;
      for (final t in const [.0, .25]) {
        final d = (e.position + e.velocity * (t + late) - p).distance;
        if (d < e.radius + 40) c += (e.radius + 40 - d) * .4;
      }
    }
    if (c < cost) {
      cost = c;
      choice = p;
    }
  }
  return choice;
}

/// A player who has not understood what the roof is for.
const careless = bool.fromEnvironment('CARELESS');

/// What a player pounces on: a thief with its loot, yarn, a robot's guard, a
/// foe right in the face. Never as fast as a machine could.
Offset? prey(GameEngine g) {
  if (careless) {
    // hops at whatever is near and never minds the roof
    return g.enemies
        .where((e) => e.hp > 0 && !e.retired && e.job != null)
        .where((e) => (e.position - g.position).distance < CatPounce.reach)
        .where((e) => (e.position - g.position).distance > CatPounce.least)
        .map((e) => e.position)
        .firstOrNull;
  }
  Offset? best;
  var worth = 0.0;
  void look(Offset at, double value) {
    final d = (at - g.position).distance;
    final far = g.catWay == CatWay.fetch ? CatWays.pawReach : CatPounce.reach;
    if (d < CatPounce.least || d > far || value <= worth) return;
    worth = value;
    best = at;
  }

  for (final y in g.yarns) {
    if (!y.back) look(y.position, 2);
  }
  for (final e in g.enemies) {
    if (e.hp <= 0 || e.retired) continue;
    if (e.job == FoeJob.thief && e.step == 2) look(e.position, 4);
    if (e.job == FoeJob.thief && e.step == 1) look(e.position, 3);
    if (e.job == FoeJob.robot && g.robotGuards(e)) look(e.position, 1);
    if (e.worn != null) look(e.position, 1);
    if (e.partKind == 4 && e.prey?.state == KeepState.carried) {
      look(e.position, 4);
    }
    if (e.kind == 3) look(e.position, .5);
  }
  return best;
}

/// A profile that has really looked after [houses] houses, losing every third
/// flight once, and has put everything it earned into the hangar and the
/// tower the way the buttons suggest.
Future<Profile> grown(int houses, {int seed = 1}) async {
  SharedPreferences.setMockInitialValues({});
  final p = await Profile.load();
  final rng = math.Random(seed);
  for (var h = 0; h < houses; h++) {
    for (final won in [if (h % 3 == 2) false, true]) {
      p.completeRun(
        victory: won,
        stageIndex: h,
        kills: won ? 170 : 90,
        level: won ? 14 : 8,
        seconds: won ? 210 : 130,
        bossesDefeated: won ? 1 : 0,
        training: false,
        runId: '$seed-$h-$won',
      );
    }
    while (p.canOpenBox) {
      p.openPartBox(rng);
    }
    p.mergeParts();
    for (final (piece, _) in p.kit.pieces().reversed.toList()) {
      if (piece.grade > p.kit.fitted[piece.place]!.grade) p.fitPart(piece);
    }
    p.mergeParts();
    for (var i = 0; ; i++) {
      final low = KitPlace.values.reduce(
        (a, b) => p.kit.level(b) < p.kit.level(a) ? b : a,
      );
      if (!(i % 3 == 0
          ? p.climbTower() || p.raisePlace(low)
          : p.raisePlace(low) || p.climbTower())) {
        break;
      }
    }
  }
  return p;
}

Future<Map<String, Object>> flight(
  int stage, {
  int seed = 1,
  bool night = false,
  int houses = 0,
  int ship = 0,
  List<ChickJob> chicks = const [],
}) async {
  final p = await grown(houses, seed: seed)
    ..unlockedShips.add(ship)
    ..selectShip(ship);
  final g =
      GameEngine(
          stageIndex: stage,
          shipIndex: p.selectedShip,
          aircraft: p.aircraftAssembly,
          supportLevels: p.aircraftSupportLevels,
          attackLevel: 0,
          hullLevel: 0,
          gearDamage: p.kit.attack + CatTower.attack(p.kit.tower),
          gearHull: p.kit.hull + CatTower.hull(p.kit.tower),
          growth: RunGrowth.of(p.kit),
          hurtGuard: p.kit.guard,
          bonusPickup: p.kit.pickup + .3 * (p.kit.perks[KitPerk.breeze] ?? 0),
          damageReduction: .07 * (p.kit.perks[KitPerk.fur] ?? 0),
          magnetLevel: p.magnetLevel,
          equipmentIndex: -1,
          armament: p.moduleLoadout.signature,
          armamentLevel: p.moduleLoadout.airframeLevel - 1,
          challenge: night,
          chickRoster: [for (final c in chicks) ChickLoadout(c.index)],
          seed: seed,
        )
        ..viewportHeight = 760
        ..startDisassembled();
  // It cannot fall; what it takes is counted instead.
  var taken = 0.0, shots = 0, frames = 0, most = 0, drops = 0;
  final got = <Supply>{};
  final levels = <int>[], merges = <int>[];
  final by = <String, int>{};
  final lived = <String, List<double>>{};
  final seen = <Foe, double>{}, arms = <Foe, int>{};
  var clock = 0.0, calm = 0, calmFoes = 0;
  final bosses = <String>[], roads = <String>[];
  double? bossAt;
  var rested = 0.0;
  for (var t = 0.0; t < 600 && !g.finished; t += 1 / 30) {
    if (g.choices.isNotEmpty) {
      // a player who likes to see things fuse, and otherwise picks around
      final c = [
        for (final e in g.choices)
          if ((g.priceOf(e.id) ?? 0) <= g.deck!.kibble) e,
      ]..sort((a, b) => a.id.compareTo(b.id));
      final fuse = c.where((e) => e.id.startsWith('fuse'));
      if (c.isEmpty) {
        g.leaveStall();
      } else {
        g.chooseUpgrade(
          fuse.isEmpty ? c[g.level % c.length].id : fuse.first.id,
        );
      }
      levels.add(g.elapsed.round());
    }
    final fork = g.fork;
    g.steerTarget = steer(g);
    if (fork != null && fork.stage == ForkStage.wait) {
      final way = (g.forksMet + seed + ship) % 2;
      g.steerTarget = g.forkSpot(way);
      if (roads.length < g.forksMet) roads.add(fork.roads[way].name);
    }
    if (clock > rested) {
      final at = prey(g);
      if (at != null && g.pounceTo(at, touched: at)) rested = clock + 1.6;
    }
    // the paw is pressed once there is something to punch
    if (g.ultimateReady &&
        (g.boss != null || g.enemies.where((e) => e.hp > 0).length > 2)) {
      merges.add(g.combatTime.round());
      g.activateCommonUltimate();
    }
    final before = g.hp;
    g.update(1 / 30);
    clock += 1 / 30;
    for (final d in g.supplies) {
      if (got.add(d)) drops++;
    }
    if (g.hp < before) {
      taken += before - g.hp;
      final why = g.boss == null
          ? g.lastDamageSource
          : 'boss:${g.lastDamageSource}';
      by[why] = (by[why] ?? 0) + (before - g.hp).round();
    }
    for (final e in g.enemies) {
      if (e.partKind == 4) arms[e] = e.step;
      if (e.job != null && e.hp > 0) seen.putIfAbsent(e, () => clock);
    }
    seen.removeWhere((e, at) {
      if (g.enemies.contains(e) && e.hp > 0 && !e.retired) return false;
      if (e.hp <= 0) (lived[e.job!.name] ??= []).add(clock - at);
      return true;
    });
    if (g.hp < g.maxHp * .6) g.hp = g.maxHp;
    if (g.boss != null) {
      bossAt ??= clock;
    } else {
      if (bossAt != null) {
        bosses.add('${g.houseBossKind.name} ${(clock - bossAt).round()}');
        bossAt = null;
      }
      calm++;
      calmFoes += g.enemies.where((e) => e.hp > 0).length;
    }
    final up = g.shots.where((s) => s.hostile).length;
    shots += up;
    if (up > most) most = up;
    frames++;
  }
  return {
    'cat': g.catWay.name,
    'helped': {for (final e in g.squad.done.entries) e.key.name: e.value},
    'stage': stage,
    'night': night,
    'won': g.victory,
    'hearts': (taken / g.maxHp * 5).toStringAsFixed(1),
    'level': g.level,
    'fused': g.deck!.fused,
    'kibble': g.deck!.kibble,
    'parts': g.deck!.parts.map((p) => '${p.title}+${p.mods.length}').join(', '),
    'at': levels.join(' '),
    'first': levels.isEmpty ? '-' : levels.first,
    'kills': g.kills,
    'boss': bosses,
    'roads': roads,
    'shots': (shots / frames).toStringAsFixed(1),
    'most': most,
    'foes': (calmFoes / calm).toStringAsFixed(1),
    'keeps':
        '+${g.keepsCaught}-${g.keepsLost} yarn ${g.yarnsReturned} pounce ${g.pouncesMade}',
    'stars': g.keepsHome,
    'arms': arms.values.join(' '),
    'drops': drops,
    'merges': merges,
    'every': (g.combatTime / math.max(1, merges.length)).round(),
    'by': by,
    'lived': {
      for (final e in lived.entries)
        e.key: (e.value.reduce((a, b) => a + b) / e.value.length)
            .toStringAsFixed(1),
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const only = String.fromEnvironment('PACE');
  for (var ship = 0; ship < 3; ship++) {
    test('pace of every kind of house, ${CatWay.values[ship].name}', () async {
      // stage, night, houses looked after before it
      for (final (stage, night, houses) in const [
        (0, false, 0),
        (0, true, 3),
        (2, false, 2),
        (3, false, 3),
        (4, false, 4),
        (4, true, 8),
        (9, false, 9),
        (24, false, 24),
        (24, true, 30),
      ]) {
        for (var seed = 1; seed <= (only.isEmpty ? 1 : 3); seed++) {
          // the cats' own guns and hulls were weighed long ago: a sample does
          if (only.isEmpty && ship > 0 && stage % 4 != 0) continue;
          final r = await flight(
            stage,
            night: night,
            houses: houses,
            seed: seed,
            ship: ship,
          );
          if (only.isNotEmpty) {
            // ignore: avoid_print
            print(r);
          }
          final why = 'house $stage ${night ? 'night' : 'day'}: $r';
          expect(r['won'], isTrue, reason: why);
          expect(r['level'], inInclusiveRange(8, 24), reason: why);
          expect(double.parse('${r['hearts']}'), lessThan(13), reason: why);
          expect(double.parse('${r['foes']}'), greaterThan(1.8), reason: why);
          expect(r['most'], lessThanOrEqualTo(66), reason: why);
          for (final b in r['boss']! as List<String>) {
            expect(int.parse(b.split(' ').last), inInclusiveRange(5, 220));
          }
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  // How far the money goes: printed with --dart-define=PACE=1.
  test('what a player has after so many houses', () async {
    var last = 0.0;
    for (final houses in [0, 1, 2, 4, 9, 24, 49, 99]) {
      final p = await grown(houses), kit = p.kit;
      final strong =
          (1 + kit.attack + CatTower.attack(kit.tower)) *
          kit.value(kit.fitted[KitPlace.tip]!);
      if (only.isNotEmpty) {
        // ignore: avoid_print
        print(
          '$houses houses: x${strong.toStringAsFixed(2)} '
          'grades ${[for (final f in kit.fitted.values) f.grade].join()} '
          'levels ${[for (final l in KitPlace.values) kit.level(l)].join(' ')} '
          'tower ${kit.tower} hull +${(kit.hull * 100).round()}% '
          'churu ${p.credits} dust ${p.blueprints}',
        );
      }
      expect(strong, greaterThanOrEqualTo(last), reason: '$houses houses');
      last = strong;
    }
    expect(last, inInclusiveRange(2, 4.5));
  });

  // Every chick finds work in a real sortie, and none of them decides it.
  for (final night in const [false, true]) {
    test('pace with the chicks along, ${night ? 'night' : 'day'}', () async {
      for (final job in ChickJob.values) {
        for (var seed = 1; seed <= (only.isEmpty ? 1 : 3); seed++) {
          final r = await flight(
            night ? 4 : 2,
            night: night,
            houses: night ? 8 : 2,
            seed: seed,
            chicks: [job],
          );
          if (only.isNotEmpty) {
            // ignore: avoid_print
            print(
              '${job.name} ${r['hearts']} level ${r['level']} '
              '${r['kills']} ${r['keeps']} ${r['helped']}',
            );
          }
          final why = '${job.name}: $r';
          expect(r['won'], isTrue, reason: why);
          expect(r['level'], inInclusiveRange(8, 24), reason: why);
          expect(double.parse('${r['hearts']}'), lessThan(13), reason: why);
          expect((r['helped']! as Map)[job.name] ?? 0, greaterThan(2));
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
