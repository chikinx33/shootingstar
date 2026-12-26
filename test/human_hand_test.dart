import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/data/cat_tower.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';

import 'foe_pace_test.dart' show grown, prey, steer;

const print_ = bool.fromEnvironment('PACE');
const only = String.fromEnvironment('ONLY');

/// A hand made of flesh: it sees late, thinks a few times a second, is never
/// quite where it meant to be and now and then does not notice at all.
class Hand {
  const Hand(
    this.name,
    this.late,
    this.think,
    this.off,
    this.miss,
    this.leap,
    this.guess,
  );
  final String name;

  /// Seconds from seeing to moving, and between two thoughts.
  final double late, think;

  /// How far off it lands, and how often a danger goes unseen.
  final double off, miss;

  /// Seconds between two pounces it finds the time for.
  final double leap;

  /// How much of its own lateness it makes up for by seeing ahead.
  final double guess;

  static const good = Hand('good', .16, .13, 8, .04, 2.0, .8);
  static const usual = Hand('usual', .24, .2, 14, .12, 2.8, .5);
  static const clumsy = Hand('clumsy', .32, .28, 20, .25, 4.0, .2);
  static const slow = Hand('slow', .4, .4, 30, .35, 5.0, 0);
  static const slower = Hand('slower', .5, .5, 40, .45, 6.0, 0);
  static const slowest = Hand('slowest', .6, .7, 55, .55, 8.0, 0);
  static const all = [good, usual, clumsy, slow, slower, slowest];
}

GameEngine take(
  Profile p,
  int houses, {
  required Sortie sortie,
  int stage = 3,
  int round = 7,
  int seed = 1,
}) =>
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
        bonusPickup: p.kit.pickup,
        damageReduction: .07 * (p.kit.perks[KitPerk.fur] ?? 0),
        magnetLevel: p.magnetLevel,
        equipmentIndex: -1,
        armament: p.moduleLoadout.signature,
        challenge: sortie == Sortie.hours,
        sortie: sortie,
        round: round,
        seed: seed,
      )
      ..viewportHeight = 760
      ..startDisassembled();

/// Flies [g] to its end the way [hand] would.
double fly(
  GameEngine g,
  Hand hand, {
  int seed = 1,
  void Function(GameEngine)? see,
}) {
  final dice = math.Random(seed * 977 + hand.name.length);
  final waiting = <(double, Offset)>[];
  var clock = 0.0, thought = 0.0, rested = 0.0, ready = 0.0;
  for (; clock < 1500 && !g.finished; clock += 1 / 30) {
    if (g.choices.isNotEmpty) {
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
    }
    if (clock >= thought) {
      thought = clock + hand.think * (.7 + dice.nextDouble() * .6);
      if (dice.nextDouble() >= hand.miss) {
        final a = dice.nextDouble() * math.pi * 2;
        final off = Offset(math.cos(a), math.sin(a)) * hand.off;
        waiting.add((
          clock + hand.late,
          (g.fork?.stage == ForkStage.wait
                  ? g.forkSpot((g.forksMet + seed) % 2)
                  : steer(g, late: hand.late * hand.guess)) +
              off * dice.nextDouble(),
        ));
      }
    }
    while (waiting.isNotEmpty && waiting.first.$1 <= clock) {
      g.steerTarget = waiting.removeAt(0).$2;
    }
    if (clock > rested) {
      final at = prey(g);
      if (at != null && g.pounceTo(at, touched: at)) {
        rested = clock + hand.leap * (.7 + dice.nextDouble() * .6);
      }
    }
    see?.call(g);
    if (g.ultimateReady &&
        (g.boss != null || g.enemies.where((e) => e.hp > 0).length > 2)) {
      ready += 1 / 30;
      if (ready > 1.2) {
        ready = 0;
        g.activateCommonUltimate();
      }
    }
    g.update(1 / 30);
  }
  return clock;
}

String hearts(GameEngine g) => (g.hp / g.maxHp * 5).toStringAsFixed(1);

/// Hearts lost on the way, mended ones and all.
double lost(GameEngine g) =>
    g.damageTakenBySource.values.fold(0.0, (a, b) => a + b) / g.maxHp * 5;

Future<Profile> owner(int houses, int ship) async => await grown(houses)
  ..unlockedShips.add(ship)
  ..selectShip(ship);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const hands = [Hand.good, Hand.usual, Hand.clumsy, Hand.slower];
  void say(String s) {
    // ignore: avoid_print
    if (print_) print(s);
  }

  test('the giant spares a good paw and lets a slow one see the end', () async {
    final p = await owner(14, 1);
    final pain = <Hand, double>{}, fell = <Hand, int>{};
    for (final hand in Hand.all) {
      for (var s = 1; s <= 10; s++) {
        final g = take(p, 14, sortie: Sortie.giant, seed: s, round: 2970 + s);
        fly(g, hand, seed: s);
        pain[hand] = (pain[hand] ?? 0) + lost(g) / 10;
        fell[hand] = (fell[hand] ?? 0) + (g.victory ? 0 : 1);
      }
    }
    say(
      'giant pain ${pain.map((k, v) => MapEntry(k.name, v.toStringAsFixed(1)))} fell ${fell.values}',
    );
    expect(fell[Hand.clumsy], 0);
    expect(fell[Hand.slower], lessThanOrEqualTo(2));
    expect(fell[Hand.slowest], inInclusiveRange(1, 5));
    expect(pain[Hand.slower], inInclusiveRange(2, 5));
  });

  test('the first nights last long enough to build something', () async {
    final p = await owner(5, 0);
    for (final hand in const [Hand.usual, Hand.clumsy, Hand.slower]) {
      final waves = <int>[];
      for (var s = 1; s <= 9; s++) {
        final g = take(p, 5, sortie: Sortie.hours, seed: s, round: s);
        fly(g, hand, seed: s);
        waves.add(g.reached);
      }
      say('first nights ${hand.name} $waves');
      waves.sort();
      // two bad weeks in nine may end early
      expect(waves[2], greaterThanOrEqualTo(8));
      expect(waves[4], inInclusiveRange(12, 32));
      expect(waves.last, lessThan(45));
    }
  });

  test('houses: what these hands are worth', () async {
    for (final (h, ship) in const [
      (6, 0),
      (9, 0),
      (9, 1),
      (9, 2),
      (12, 0),
      (12, 1),
      (12, 2),
    ]) {
      final p = await owner(h, ship);
      for (final hand in const [Hand.usual, Hand.clumsy]) {
        final out = <String>[];
        for (var s = 1; s <= 4; s++) {
          final g = take(p, h, sortie: Sortie.house, stage: h, seed: s);
          fly(g, hand, seed: s);
          final dealt = g.damageByWeapon.values.fold(0.0, (a, b) => a + b);
          out.add(
            '${g.victory ? 'O' : 'X'}${hearts(g)}-${lost(g).toStringAsFixed(1)}/${(dealt / 1000).round()}k',
          );
        }
        say('house $h cat $ship ${hand.name}: ${out.join(' ')}');
      }
    }
  }, skip: !print_ || only != 'house');

  test('the giant', () async {
    for (final (h, ship) in const [
      (8, 0),
      (13, 0),
      (13, 1),
      (13, 2),
      (60, 1),
    ]) {
      final p = await owner(h, ship);
      for (final hand in hands) {
        GameEngine? last;
        final out = <String>[];
        for (var s = 1; s <= 4; s++) {
          final g = last = take(p, h, sortie: Sortie.giant, seed: s, round: s);
          fly(g, hand, seed: s);
          out.add(
            '${g.victory ? 'O' : 'X${g.giantClock.round()}s'}-${lost(g).toStringAsFixed(1)}/${(g.told / 1000).toStringAsFixed(1)}k(${((g.damageByWeapon['module-main'] ?? 0) / 1000).round()}+${((g.damageByWeapon['pounce'] ?? 0) / 1000).round()})',
          );
        }
        say('giant $h cat $ship ${hand.name}: ${out.join(' ')}');
        say(
          '  top ${last!.damageByWeapon.map((k, v) => MapEntry(k, (v / 1000).toStringAsFixed(1)))} fused ${last.deck!.fused}',
        );
      }
    }
  }, skip: !print_ || only != 'giant');

  test('a paw that never moves', () async {
    final p = await owner(13, 1);
    for (final sortie in Sortie.values) {
      final out = <String>[];
      for (var s = 1; s <= 4; s++) {
        final g = take(p, 12, sortie: sortie, stage: 9 + s % 3, seed: s);
        var up = 0, frames = 0, bossUp = 0, bossFrames = 0;
        for (var t = 0.0; t < 300 && !g.finished; t += 1 / 30) {
          if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.last.id);
          g.update(1 / 30);
          final n = g.shots.where((e) => e.hostile).length;
          up += n;
          frames++;
          if (g.boss != null) {
            bossUp += n;
            bossFrames++;
          }
        }
        out.add(
          '${g.victory ? 'O' : 'X'}${g.combatTime.round()}s -${lost(g).toStringAsFixed(1)} shots ${(up / frames).toStringAsFixed(1)} boss ${(bossUp / math.max(1, bossFrames)).toStringAsFixed(1)} giant ${g.giantClock.round()}',
        );
      }
      say('house still ${sortie.name}: ${out.join(' | ')}');
    }
  }, skip: !print_ || only != 'house');

  // 2026-12-27, v15.17.0: the owner fell in the giant fight after 61 seconds
  // with 12,461, and was at wave 8 after 92 seconds with three hearts left
  test('whose hand is it', () async {
    for (final hand in const [
      Hand.usual,
      Hand.clumsy,
      Hand.slow,
      Hand.slower,
      Hand.slowest,
    ]) {
      final p = await owner(14, 1);
      final giant = <String>[], night = <String>[], house = <String>[];
      for (var s = 1; s <= 5; s++) {
        final g = take(p, 14, sortie: Sortie.giant, seed: s, round: 2972);
        var at = 0;
        fly(
          g,
          hand,
          seed: s,
          see: (g) {
            if (at == 0 && g.combatTime >= 61) at = g.told;
          },
        );
        giant.add(
          '${g.victory ? 'O' : 'X${g.combatTime.round()}s'}-${lost(g).toStringAsFixed(1)}/${(at / 1000).toStringAsFixed(1)}k/${(g.told / 1000).toStringAsFixed(1)}k',
        );
        final n = take(p, 14, sortie: Sortie.hours, seed: s, round: 2972);
        var then = 0.0;
        fly(
          n,
          hand,
          seed: s,
          see: (g) {
            if (then == 0 && g.elapsed >= 92) then = lost(g);
          },
        );
        night.add('${n.reached}w(${then.toStringAsFixed(1)})');
        final h = take(p, 14, sortie: Sortie.house, stage: 10 + s % 4, seed: s);
        fly(h, hand, seed: s);
        house.add(
          '${h.victory ? 'O' : 'X'}-${lost(h).toStringAsFixed(1)}/${(h.damageByWeapon.values.fold(0.0, (a, b) => a + b) / 1000).round()}k',
        );
      }
      say('giant ${hand.name}: ${giant.join(' ')}');
      say('night ${hand.name}: ${night.join(' ')}');
      say('house ${hand.name}: ${house.join(' ')}');
    }
  }, skip: !print_ || only != 'who');

  test('first nights, week after week', () async {
    final p = await owner(5, 0);
    for (final hand in hands) {
      final out = <String>[];
      for (var s = 1; s <= 12; s++) {
        final g = take(p, 5, sortie: Sortie.hours, seed: s, round: s);
        final log = <String>[];
        var hp = g.hp;
        fly(
          g,
          hand,
          seed: s,
          see: (g) {
            if (g.hp < hp - .1) {
              log.add(
                '${g.reached}:${g.lastDamageSource}-${((hp - g.hp) / g.maxHp * 5).toStringAsFixed(1)}',
              );
            }
            hp = g.hp;
          },
        );
        out.add('${g.reached}');
        if (g.reached < 9) say('  short: week $s $log ${g.playedWaves}');
      }
      say('night first ${hand.name}: ${out.join(' ')}');
    }
  }, skip: !print_ || only != 'first');

  test('the night', () async {
    for (final (h, ship) in const [(5, 0), (13, 1), (24, 2), (60, 0)]) {
      final p = await owner(h, ship);
      for (final hand in hands) {
        final out = <String>[];
        for (var s = 1; s <= 3; s++) {
          final g = take(p, h, sortie: Sortie.hours, seed: s, round: s);
          final t = fly(g, hand, seed: s);
          out.add('${g.reached}w/${t.round()}s-${lost(g).toStringAsFixed(1)}');
          if (g.reached < 12) {
            say(
              '  short: ${g.damageTakenBySource.map((k, v) => MapEntry(k, (v / g.maxHp * 5).toStringAsFixed(1)))} threat ${g.hoursThreat.toStringAsFixed(1)} parts ${g.deck!.parts.length} cards ${g.deck!.hands}',
            );
          }
        }
        say('night $h cat $ship ${hand.name}: ${out.join(' ')}');
      }
    }
  }, skip: !print_ || only != 'night');
}
