import 'dart:math' as math;

import 'fleet_journal.dart' show FleetReward;

/// What a save from before v15.14 had earned but not taken in the pages that
/// are gone: Captain Momo's chain, the endless achievements, the season road,
/// the growth missions and the three marks of every house. All of it comes in
/// one letter, once.
FleetReward oldDebts(Map<String, dynamic> save) {
  final content = save['content'] is Map ? save['content'] as Map : const {};
  final quests = save['quests'] is Map ? save['quests'] as Map : const {};
  final journal = content['journal'] is Map
      ? content['journal'] as Map
      : const {};
  int number(Map from, String key) {
    final v = from[key];
    return v is int ? v.clamp(0, 9999999) : 0;
  }

  Set<int> marks(Map from, String key) =>
      from[key] is List ? (from[key] as List).whereType<int>().toSet() : {};

  final cleared = marks(save, 'clearedStages');
  final chicks = content['petLevels'] is List
      ? (content['petLevels'] as List).whereType<int>().fold(
          0,
          (a, b) => a + b.clamp(0, 70),
        )
      : 1;
  final worlds = [
    for (var w = 0; w < 10; w++)
      if (List.generate(10, (s) => w * 10 + s).every(cleared.contains)) w,
  ].length;
  final parts = save['kit'] is Map ? number(save['kit'] as Map, 'found') : 0;
  final have = {
    'flights': number(save, 'runs'),
    'kills': number(save, 'totalKills'),
    'bosses': number(quests, 'bosses'),
    'stagesCleared': cleared.length,
    'worldsCleared': worlds,
    'gearUpgrades': number(quests, 'gearUpgrades'),
    'gearOwned': parts,
    'pilotLevel': number(save, 'pilotLevel'),
    'chickLevel': chicks,
  };
  var churu = 0, dust = 0, keys = 0;

  // Captain Momo's twelve steps: (what, how many, churu, dust, part)
  const story = [
    ('flights', 1, 120, 2, 0),
    ('kills', 50, 150, 0, 1),
    ('stagesCleared', 1, 200, 4, 0),
    ('gearUpgrades', 1, 180, 3, 0),
    ('chickLevel', 3, 220, 4, 0),
    ('bosses', 3, 260, 0, 1),
    ('worldsCleared', 1, 400, 10, 0),
    ('gearOwned', 12, 300, 0, 1),
    ('worldsCleared', 2, 500, 12, 0),
    ('pilotLevel', 10, 600, 0, 2),
    ('worldsCleared', 4, 800, 20, 0),
    ('worldsCleared', 10, 3000, 0, 5),
  ];
  for (final (what, goal, c, d, k) in story.skip(number(quests, 'storyStep'))) {
    if (have[what]! < goal) break;
    churu += c;
    dust += d;
    keys += k;
  }

  // the achievements, tier after tier
  final tiers = quests['tiers'] is Map ? quests['tiers'] as Map : const {};
  for (final MapEntry(key: what, value: count) in have.entries) {
    for (var t = math.max(1, number(tiers, what)); t < 999; t++) {
      final tri = t * (t + 1) ~/ 2;
      final goal = switch (what) {
        'kills' => tri * 150,
        'bosses' => tri * 2,
        'flights' || 'gearUpgrades' => tri * 3,
        'worldsCleared' => t,
        'gearOwned' => t * 8,
        'pilotLevel' => t * 5,
        'chickLevel' => t * 4,
        _ => t * 3,
      };
      if (count < goal) break;
      final step = math.min(20, t - 1);
      churu += 60 + step * 25;
      dust += 1 + step ~/ 3 + (t % 5 == 0 ? 10 + math.min(40, t) : 0);
    }
  }

  // tokens of the daily challenge
  final daily = content['dailyChallenge'];
  if (daily is Map) churu += number(daily, 'tokens') * 20;

  // the season road
  final taken = marks(content, 'seasonClaims');
  for (var t = 1; t <= math.min(20, number(content, 'seasonXp') ~/ 100); t++) {
    if (taken.contains(t)) continue;
    churu += 50 + t * 10;
    dust++;
    if (t % 2 == 0 || t % 3 == 0) keys++;
  }

  // the growth missions and the marks of the houses
  final missions = marks(save, 'claimedMissions');
  final done = [
    have['kills']! >= 100,
    have['flights']! >= 3,
    cleared.isNotEmpty,
    have['gearUpgrades']! >= 5,
  ];
  for (var i = 0; i < 4; i++) {
    if (!done[i] || missions.contains(i)) continue;
    churu += 100;
    dust += 3;
  }
  final marked = marks(journal, 'chapterClaims');
  for (final stage in cleared) {
    if (!marked.contains(stage * 3)) {
      churu += 40;
      dust++;
    }
    if (!marked.contains(stage * 3 + 1)) dust++;
    if (!marked.contains(stage * 3 + 2)) keys++;
  }
  return FleetReward(
    credits: math.min(churu, 99999),
    plans: math.min(dust, 9999),
    gearKeys: math.min(keys, 100),
  );
}
