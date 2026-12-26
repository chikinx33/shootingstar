import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';

/// What the invaders do and what the cat can do about it
/// (docs/REBUILD_DESIGN.md, chapters 4, 5, 9 and 10).
Future<GameEngine> house(
  int stage, {
  int seed = 31,
  bool night = false,
  int ship = 0,
  List<ChickLoadout> chicks = const [],
  int prints = 0,
  void Function(PartKit kit)? kit,
}) async {
  SharedPreferences.setMockInitialValues({});
  final p = await Profile.load();
  p
    ..unlockedShips.add(ship)
    ..selectShip(ship);
  kit?.call(p.kit);
  return GameEngine(
      stageIndex: stage,
      shipIndex: p.selectedShip,
      aircraft: p.aircraftAssembly,
      supportLevels: p.aircraftSupportLevels,
      attackLevel: 0,
      hullLevel: 0,
      magnetLevel: p.magnetLevel,
      equipmentIndex: -1,
      armament: p.moduleLoadout.signature,
      armamentLevel: p.moduleLoadout.airframeLevel - 1,
      challenge: night,
      chickRoster: chicks,
      growth: RunGrowth.of(p.kit, prints: prints),
      seed: seed,
    )
    ..viewportHeight = 760
    ..xpNeeded = 1e9;
}

/// One unarmed cat and nothing else: time passes, the street stays empty.
void quiet(GameEngine g, double seconds, {bool Function()? until}) {
  for (var t = 0.0; t < seconds; t += .025) {
    g.shots.removeWhere((s) => !s.hostile);
    g.enemies.removeWhere((e) => !kept.contains(e));
    g.update(.025);
    if (until?.call() == true) return;
  }
}

final kept = <Foe>{};
Foe bring(GameEngine g, FoeJob job, double x, [double? y]) {
  final e = g.hire(job, x);
  if (y != null) e.position = g.screenOrigin + Offset(x, y);
  e.hp = e.maxHp = 1e6;
  g.enemies.add(e);
  kept.add(e);
  return e;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);

  test('forty waves, each with its own question', () {
    expect(waveCards.length, 40);
    expect(waveCards.map((c) => c.asks).toSet(), hasLength(40));
    for (final c in waveCards) {
      expect(c.entries, isNotEmpty);
      expect(c.entries.length, lessThanOrEqualTo(26), reason: c.asks);
      for (final e in c.entries) {
        expect(e.x, inInclusiveRange(10, 410), reason: c.asks);
        expect(e.at, inInclusiveRange(0, 11), reason: c.asks);
      }
    }
    // the first house lives on dust, thieves and sprayers alone
    final first = waveCards.where((c) => jobsAt(0).containsAll(c.jobs));
    expect(first.length, greaterThanOrEqualTo(12));
    // every new foe is shown before it is mixed
    for (final e in firstHouse.entries) {
      if (e.value == 0) continue;
      final show = waveCards.firstWhere((c) => c.jobs.contains(e.key));
      expect(show.level, 0, reason: e.key.name);
      expect(show.jobs.difference({e.key, FoeJob.dust}).length, lessThan(2));
      expect(debutHints[e.key], isNotNull);
    }
  });

  test('a flight never repeats a wave and stays under its limits', () async {
    for (final (stage, night) in const [(0, false), (3, true), (9, false)]) {
      final g = await house(stage, night: night)
        ..developerInvincible = true;
      final asks = <String>[];
      var shots = 0, foes = 0;
      while (g.elapsed < 120 && g.boss == null) {
        g.steerTarget = g.screenToField(
          Offset(210 + math.sin(g.elapsed) * 120, 540),
        );
        g.update(1 / 30);
        if (g.playedWaves.length > asks.length) asks.add(g.playedWaves.last);
        shots = math.max(shots, g.shots.where((s) => s.kind == 4).length);
        foes = math.max(foes, g.enemies.length);
      }
      expect(asks.toSet().length, asks.length, reason: 'house $stage');
      expect(asks.length, greaterThanOrEqualTo(6));
      expect(shots, lessThanOrEqualTo(60));
      expect(foes, lessThanOrEqualTo(28));
    }
  });

  test(
    'a thief takes a thing; brought down, it falls back to the cat',
    () async {
      final g = await house(0);
      quiet(g, .1);
      expect(g.keeps, hasLength(3));
      g.position = g.screenOrigin + const Offset(210, 200);
      final thief = bring(g, FoeJob.thief, 84);
      expect(g.keepsHome, 3);
      quiet(g, 1);
      expect(thief.shut, isTrue, reason: 'empty hands: the lid is shut');
      expect(g.foeGuard(thief, 'gun'), lessThan(.5));
      quiet(g, 8, until: () => g.keepsHome == 2);
      final k = g.keeps.firstWhere((k) => k.state == KeepState.carried);
      expect(k.lane, 84);
      expect(thief.shut, isFalse);
      expect(g.foeGuard(thief, 'gun'), 1);
      quiet(g, 2);
      thief.hp = 0;
      g.update(.025);
      expect(k.state, KeepState.falling);
      g.hp = g.maxHp * .5;
      g.position = k.position;
      g.update(.025);
      expect(k.state, KeepState.home);
      expect(g.keepsCaught, 1);
      expect(g.hp, closeTo(g.maxHp * .6, .01), reason: 'half a heart back');
    },
  );

  test('what is carried off comes back bolted on the boss', () async {
    final g = await house(0)
      ..developerInvincible = true;
    quiet(g, .1);
    g.position = g.screenOrigin + const Offset(360, 300);
    bring(g, FoeJob.thief, 84);
    quiet(g, 16, until: () => g.keepsLost == 1);
    expect(g.keepsLost, 1);
    final k = g.keeps.firstWhere((k) => k.state == KeepState.stolen);
    g.enemies.clear();
    g.elapsed = g.nextBossAt;
    g.update(.025);
    expect(g.wornKeeps.single.worn, k.keep);
    expect(k.state, KeepState.worn);
    g.wornKeeps.single.hp = 0;
    g.update(.025);
    expect(k.state, KeepState.falling);
    for (var i = 0; i < 400 && k.state != KeepState.home; i++) {
      g.update(.025);
    }
    expect(k.state, KeepState.home, reason: 'it finds its mat by itself');
  });

  test(
    'a house that kept everything meets a bare boss, except at night',
    () async {
      final day = await house(0);
      quiet(day, .1);
      day.elapsed = day.nextBossAt;
      day.update(.025);
      expect(day.wornKeeps, isEmpty);
      final night = await house(0, night: true);
      quiet(night, .1);
      night.elapsed = night.nextBossAt;
      night.update(.025);
      expect(night.wornKeeps.length, 1);
      expect(
        night.keeps.map((k) => k.keep),
        isNot(contains(night.wornKeeps.single.worn)),
      );
    },
  );

  test('yarn: pounced on it flies back, run into it hurts', () async {
    final g = await house(1);
    quiet(g, .1);
    final from = bring(g, FoeJob.spinner, 210, 150)..act = 99;
    g.yarns.add(
      YarnBall(
        g.position - const Offset(0, 120),
        const Offset(0, 20),
        from: from,
      ),
    );
    expect(g.pounceTo(g.position - const Offset(0, 200)), isTrue);
    quiet(g, .3);
    expect(g.yarnsReturned, 1);
    final before = from.hp;
    quiet(g, 1.5, until: () => from.stun > 0);
    expect(from.hp, lessThan(before));
    expect(from.stun, greaterThan(0), reason: 'a hit stops it for a while');

    final still = await house(1);
    quiet(still, .5);
    still.steerTarget = still.position;
    final hp = still.hp;
    still.yarns.add(
      YarnBall(still.position - const Offset(0, 60), const Offset(0, 160)),
    );
    quiet(still, 1);
    expect(still.hp, lessThan(hp));
    expect(still.yarns, isEmpty);
  });

  test('the robot swallows what comes at its mouth, not at its side', () async {
    final g = await house(2);
    final e = bring(g, FoeJob.robot, 210, 260)..step = 1;
    g.position = e.position + const Offset(0, 220);
    expect(g.robotGuards(e), isTrue);
    g.position = e.position + const Offset(190, 60);
    expect(g.robotGuards(e), isFalse, reason: 'from the side');
    g.position = e.position + const Offset(0, 220);
    e.step = 2;
    expect(g.robotGuards(e), isFalse, reason: 'while it breathes out');
    e
      ..step = 1
      ..stun = 1;
    expect(g.robotGuards(e), isFalse, reason: 'hit by yarn');
    expect(g.foeGuard(e, 'swat'), 1);
  });

  test('the dryer pushes the finger itself and lets go again', () async {
    final g = await house(5)
      ..developerInvincible = true;
    quiet(g, .1);
    final at = g.position;
    g.steerTarget = at;
    final e = bring(g, FoeJob.dryer, 60, 300)
      ..step = 2
      ..act = 5
      ..blow = const Offset(100, 0);
    quiet(g, 1.5);
    expect(g.position.dx - at.dx, inInclusiveRange(40, 110));
    e.hp = 0;
    quiet(g, 2);
    expect((g.position - at).distance, lessThan(3));
  });

  test('an alarm left alone hurries everybody for a while', () async {
    final g = await house(4)
      ..developerInvincible = true;
    quiet(g, .1);
    bring(g, FoeJob.alarm, 210, 200)
      ..step = 1
      ..tell = 0;
    quiet(g, 4);
    expect(g.alarmTime, 0);
    quiet(g, 1.5);
    expect(g.alarmTime, greaterThan(5));
  });

  test('washing never hurts and tears at one pounce', () async {
    final g = await house(6);
    quiet(g, .1);
    final e = bring(g, FoeJob.laundry, 210, 300)..step = 1;
    final hp = g.hp;
    for (var i = 0; i < 10; i++) {
      g.position = e.position;
      g.update(.025);
    }
    expect(g.hp, hp);
    expect(e.hp, greaterThan(0));
    g.position = e.position + const Offset(0, 150);
    expect(g.pounceTo(e.position), isTrue);
    quiet(g, .2);
    expect(e.hp, lessThanOrEqualTo(0));
  });

  test('the fixer mends until the cat cuts its cable', () async {
    final g = await house(8)
      ..developerInvincible = true;
    quiet(g, .1);
    final robot = bring(g, FoeJob.robot, 300, 260);
    final fixer = bring(g, FoeJob.fixer, 120, 220)..act = 0;
    robot.hp = robot.maxHp * .5;
    quiet(g, 1);
    expect(robot.hp, greaterThan(robot.maxHp * .5));
    final mended = robot.hp;
    g.position = (robot.position + fixer.position) / 2;
    g.steerTarget = g.position;
    g.update(.025);
    expect(fixer.act, greaterThan(3));
    quiet(g, 1);
    expect(robot.hp, closeTo(mended, robot.maxHp * .005));
  });

  test('a spot shows itself before it hurts', () async {
    final g = await house(7);
    quiet(g, .1);
    g.steerTarget = g.position;
    g.zones.add(DangerZone(ZoneKind.steam, g.position, 60, .8, .5));
    final hp = g.hp;
    quiet(g, .6);
    expect(g.hp, hp);
    quiet(g, .5);
    expect(g.hp, lessThan(hp));
    expect(g.lastDamageSource, '바닥 함정');
  });

  test('five kinds of boss, one after another down the street', () async {
    expect({
      for (var i = 0; i < 5; i++) houseBossKindAt(i),
    }, HouseBossKind.values.toSet());
    for (var stage = 0; stage < 5; stage++) {
      final g = await house(stage)
        ..developerInvincible = true;
      quiet(g, .1);
      g.elapsed = g.nextBossAt;
      g.update(.025);
      final b = g.boss!;
      expect(g.houseBossKind, houseBossKindAt(stage));
      expect(g.houseBossShielded, g.houseBossKind == HouseBossKind.fortress);
      var acts = 0, most = 0;
      final seen = <Object>{};
      for (var i = 0; i < 40 * 16; i++) {
        g.steerTarget = g.screenToField(
          Offset(210 + math.sin(i / 30) * 150, 560),
        );
        if (i == 40 * 6) b.hp = b.maxHp * .5;
        if (i == 40 * 11) b.hp = b.maxHp * .25;
        g.update(.025);
        for (final o in [
          ...g.shots.where((s) => s.hostile),
          ...g.yarns,
          ...g.zones,
        ]) {
          if (seen.add(o)) acts++;
        }
        most = math.max(most, g.shots.where((s) => s.kind == 4).length);
        expect(g.screenRect.inflate(40).contains(b.position) || i < 80, isTrue);
      }
      expect(acts, greaterThan(20), reason: '${g.houseBossKind}');
      expect(most, lessThanOrEqualTo(60));
      for (final part in g.bossParts.toList()) {
        part.hp = 0;
      }
      g.update(.025);
      expect(g.houseBossShielded, isFalse);
      expect(g.houseBossDamage(b), 1);
    }
  });

  test('every stolen thing adds its own trouble', () async {
    for (final keep in Keep.values) {
      final g = await house(0)
        ..developerInvincible = true;
      quiet(g, .1);
      g.keeps.first.state = KeepState.stolen;
      final worn = HouseKeep(keep, 84)..state = KeepState.stolen;
      g.keeps[0] = worn;
      g.elapsed = g.nextBossAt;
      g.update(.025);
      final part = g.wornKeeps.single;
      expect(part.worn, keep);
      if (keep == Keep.quilt) {
        expect(g.houseBossDamage(g.boss!), lessThan(1));
        continue;
      }
      var trouble = false;
      for (var i = 0; i < 40 * 14 && !trouble; i++) {
        g.steerTarget = g.position;
        // only the thing itself may act
        final before = {...g.shots, ...g.yarns, ...g.zones, ...g.dangerLines};
        final act = part.act;
        g.update(.025);
        trouble =
            part.act > act &&
                {
                  ...g.shots,
                  ...g.yarns,
                  ...g.zones,
                  ...g.dangerLines,
                }.difference(before).isNotEmpty ||
            part.blow != Offset.zero;
      }
      expect(trouble, isTrue, reason: keep.name);
    }
  });

  test('foes grow by the written wave, never by the craft', () async {
    final weak = await house(4), strong = await house(4);
    strong.upgrades['gun'] = 5;
    strong.growthEnhance['gun'] = 3;
    expect(
      weak.hire(FoeJob.robot, 210).maxHp,
      strong.hire(FoeJob.robot, 210).maxHp,
    );
  });
}
