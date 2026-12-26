import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/data/cat_tower.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/game/engine.dart';

import 'foes_test.dart' show bring, house, kept, quiet;

/// What the hangar and the cat tower do to a flight.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);

  Future<GameEngine> flight(
    void Function(PartKit kit) kit, {
    int stage = 2,
    bool night = false,
  }) async => (await house(stage, night: night, kit: kit))..startDisassembled();

  void wear(PartKit kit, String id) {
    final p = KitPiece.of(id)!;
    kit.fitted[p.place] = p;
  }

  test('a weapon joins with what its grade gives it', () async {
    for (final (grade, gifts, mods) in [
      (0, 0, 0),
      (2, 1, 0),
      (3, 1, 1),
      (4, 2, 1),
    ]) {
      final g = await flight((k) => wear(k, 'vulcan@$grade'));
      final card = g.joinCard(RunKind.vulcan);
      expect(card is RareCard, mods > 0, reason: '$grade');
      final part = g.newPart(RunKind.vulcan);
      expect(part.gifts, hasLength(gifts), reason: '$grade');
      expect(part.full, isFalse, reason: 'gifts take no place');
      for (final m in part.gifts) {
        expect(part.has(m), isTrue);
      }
    }
  });

  test('a better weapon hits harder, and only that weapon', () async {
    Future<double> hurt(String id, RunKind kind) async {
      final g = await flight((k) => wear(k, id));
      g.deck!.parts.add(RunPart(kind));
      final foe = bring(g, FoeJob.robot, 210)
        ..hp = 1e6
        ..position = g.position - const Offset(0, 200)
        ..speed = 0;
      final hp = foe.hp;
      quiet(g, 3);
      return hp - foe.hp;
    }

    expect(
      await hurt('laser@3', RunKind.laser),
      greaterThan(await hurt('laser@0', RunKind.laser) * 1.1),
    );
    expect(
      await hurt('laser@3', RunKind.vulcan),
      closeTo(await hurt('laser@0', RunKind.vulcan), 1e-6),
    );
  });

  test('a myth keeps flying its own way after the fusion', () async {
    final g = await flight((k) => wear(k, 'vulcan@5'));
    final fused = RunPart.fuse(
      RunPart(RunKind.yarn),
      g.newPart(RunKind.vulcan),
    );
    expect(fused.twin, isTrue);
    expect(fused.travel, RunKind.yarn);
    fused.other(() => expect(fused.travel, RunKind.vulcan));
    expect(fused.travel, RunKind.yarn);
    expect(
      RunPart.fuse(RunPart(RunKind.yarn), RunPart(RunKind.vulcan)).twin,
      isFalse,
    );
  });

  test('the tower packs the bag before the flight', () async {
    final bare = await flight((_) {});
    final g = await flight((k) => k.tower = CatTower.top);
    expect(g.maxHp, closeTo(bare.maxHp * 1.6, .01), reason: 'three hearts');
    expect(g.deck!.kibble, 30);
    expect(g.deck!.free, 3);
    expect(g.deck!.habits.toSet(), hasLength(2));
    expect(g.pounceMax, bare.pounceMax + 1);
    expect(g.joinCard(RunKind.ball), isA<RareCard>());
    // a free new hand costs nothing and is counted down
    g.dealHand();
    expect(g.deck!.redrawPrice, 0);
    expect(g.rerollChoices(), isTrue);
    expect([g.deck!.free, g.deck!.kibble], [2, 30]);
  });

  test('the first flight of all carries nothing but the box', () async {
    final g = await house(0, kit: (k) => k.tower = CatTower.top)
      ..firstFlight = true
      ..startDisassembled();
    expect(g.deck!.habits, isEmpty);
  });

  test('down, and up again: once', () async {
    final g = await flight((k) => wear(k, 'engines:bloom@2'));
    expect(g.growth.perk(KitPerk.again), 1);
    quiet(g, .1);
    g.hp = .01;
    void bite() => bring(g, FoeJob.robot, 210)..position = g.position;
    bite();
    quiet(g, .3);
    expect(g.finished, isFalse);
    expect(g.hp, greaterThan(1));
    kept.clear();
    quiet(g, 3, until: () => (g.choices = []).isNotEmpty);
    g.hp = .01;
    // it must not sit still, or it crouches out of sight
    for (var i = 0; i < 40 && !g.finished; i++) {
      g.steerTarget = g.position + Offset(i.isEven ? 60 : -60, 0);
      bite();
      quiet(g, .1, until: () => (g.choices = []).isNotEmpty);
    }
    expect(g.finished, isTrue);
  });
}
