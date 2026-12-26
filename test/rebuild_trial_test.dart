import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/rebuild/rules.dart';
import 'package:shootingstar/rebuild/trial.dart';

/// Rules of the rebuild trial that must hold whatever the numbers are.
void main() {
  Trial fighting([int seed = 4]) {
    final t = Trial(seed: seed);
    for (var i = 0; i < 6000 && t.phase != Phase.fight; i++) {
      if (t.phase == Phase.picking && t.phaseTime > .5) t.choose(t.cards.first);
      t.step(1 / 60);
    }
    expect(t.phase, Phase.fight);
    return t;
  }

  test('a press far away after letting go is a pounce and spends one paw', () {
    final t = fighting();
    t.press(t.x, t.y);
    t.step(1 / 60);
    t.release();
    t.step(1 / 60);
    expect(t.crouching, isTrue);
    final before = t.pounce;
    t.press(t.x > 67 ? t.x - 50 : t.x + 50, t.y);
    t.step(1 / 60);
    expect(t.pouncing, isTrue);
    expect(t.pounce, lessThan(before));
  });

  test('without a paw left the cat flies there instead', () {
    final t = fighting()..pounce = 0;
    t.release();
    t.step(1 / 60);
    t.press(20, 150);
    t.step(1 / 60);
    expect(t.pouncing, isFalse);
  });

  test('two finished parts merge into one that travels like the first', () {
    final a = Part(PartKind.fish, Mount.nose)..mods.addAll([Mod.more, Mod.big]);
    final b = Part(PartKind.bell, Mount.left)..mods.add(Mod.fast);
    final m = Part.merge(a, b);
    expect((m.travel, m.effect, m.mount), (PartKind.fish, PartKind.bell, Mount.nose));
    expect(m.mods, [Mod.more, Mod.big, Mod.fast]);
  });

  test('every run ends, and the three household things never vanish', () {
    for (var seed = 1; seed <= 12; seed++) {
      final t = Trial(seed: seed)..press(67, 200);
      for (var i = 0; i < 60 * 900 && t.phase != Phase.won && t.phase != Phase.lost; i++) {
        if (t.phase == Phase.picking && t.phaseTime > .5) t.choose(t.cards.last);
        t.step(1 / 60);
        t.takeCues();
        expect(t.dangers.length, lessThanOrEqualTo(Rules.maxDanger + 12));
      }
      expect(t.phase == Phase.won || t.phase == Phase.lost, isTrue, reason: 'seed $seed');
      expect(t.things.length, 3);
    }
  });
}
