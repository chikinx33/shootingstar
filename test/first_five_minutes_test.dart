import 'dart:convert';
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/game/flight_coach.dart';

/// v12.20 (user 2026-12-11): the first five minutes of a new pilot.
Future<GameEngine> houseRun({int stage = 0, int seed = 31}) async {
  SharedPreferences.setMockInitialValues({});
  final p = await Profile.load();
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
      seed: seed,
    )
    ..viewportHeight = 760
    ..developerInvincible = true;
}

/// Flies [seconds] with the cards auto-picked; returns the most mid-bosses
/// seen at once and the second the first one showed up.
(int, int?) fly(GameEngine g, double seconds) {
  var most = 0;
  int? firstAt;
  for (var t = 0.0; t < seconds && !g.finished; t += .025) {
    if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.first.id);
    g.update(.025);
    final up = g.enemies.where((e) => e.elite && e.hp > 0 && !e.retired);
    if (up.isNotEmpty) firstAt ??= g.elapsed.round();
    if (up.length > most) most = up.length;
  }
  return (most, firstAt);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('F2: one mid-boss at a time on every house', () async {
    for (final stage in [1, 4, 12]) {
      final g = await houseRun(stage: stage);
      expect(g.gentleOpening, isFalse);
      final (most, first) = fly(g, 150);
      expect(first, isNotNull, reason: 'stage $stage');
      expect(most, 1, reason: 'stage $stage');
    }
  });

  test('F3: 1-1 eases in, later houses are unchanged', () async {
    final easy = await houseRun();
    final usual = await houseRun(stage: 1);
    expect(easy.gentleOpening, isTrue);
    final (easyMost, easyFirst) = fly(easy, 150);
    final (_, usualFirst) = fly(usual, 150);
    expect(easyMost, 1);
    // the first mid-boss comes clearly later on 1-1
    expect(easyFirst! - usualFirst!, greaterThanOrEqualTo(5));
  });

  test(
    'F4: the first flight holds back new paw weapons and the star cannon',
    () async {
      final g = await houseRun()
        ..firstFlight = true;
      expect(g.hasCommonUltimate, isFalse);
      for (var i = 0; i < 6; i++) {
        expect(g.growthChoices().where((c) => c.growth == 'new'), isEmpty);
      }
      final restored = BattleCheckpoint.restore(
        jsonDecode(jsonEncode(g.checkpoint())),
      );
      expect(restored.firstFlight, isTrue);
      final later = await houseRun();
      expect(later.hasCommonUltimate, isTrue);
      expect(later.growthChoices().any((c) => c.growth == 'new'), isTrue);
    },
  );

  test('F1: coach lines are short and never name PC keys', () async {
    final g = await houseRun();
    final coach = FlightCoach();
    for (final lesson in FlightLesson.values) {
      coach.lesson = lesson;
      final line = coach.hint(g);
      expect(line.length, lessThan(24), reason: lesson.name);
      expect(line, isNot(matches(RegExp(r'\b[RPN]\b'))));
    }
  });

  test('F1: a sliding finger clears the move lesson', () async {
    final g = await houseRun();
    final coach = FlightCoach()..lesson = FlightLesson.move;
    final start = g.position;
    for (var i = 0; i < 40; i++) {
      g.steerTarget = start + Offset(i * 3.0, 0);
      coach.observe(g, .025, pressed: true);
    }
    expect(g.input.distance, 0);
    expect(coach.lesson, FlightLesson.collect);
  });

  test('F1: a still finger does not clear the move lesson', () async {
    final g = await houseRun();
    final coach = FlightCoach()..lesson = FlightLesson.move;
    g.steerTarget = g.position;
    for (var i = 0; i < 40; i++) {
      coach.observe(g, .025, pressed: true);
    }
    expect(coach.lesson, FlightLesson.move);
  });
}
