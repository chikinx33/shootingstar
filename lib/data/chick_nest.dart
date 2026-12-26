import 'dart:math' as math;

/// The chicks brought home from the thieves (docs/REBUILD_DESIGN.md 11.3).
/// A chick is not fed or trained: it grows only by being rescued again, and
/// each step of that is one more feather on its cap.
class ChickNest {
  static const kinds = 9;

  /// How often each kind has been rescued; 0 = still in the thieves' sack.
  final List<int> rescued = [1, ...List.filled(kinds - 1, 0)];

  /// Rescues it takes for the first feather, the second and so on.
  static const steps = [3, 6, 10, 15, 21];
  static int get top => steps.length;

  static int feathersFor(int rescues) =>
      steps.where((need) => rescues >= need).length;

  bool home(int kind) => kind >= 0 && kind < kinds && rescued[kind] > 0;
  int feathers(int kind) => home(kind) ? feathersFor(rescued[kind]) : 0;

  /// Rescues until the next feather, counted from none; 0 at the top.
  int need(int kind) {
    final f = feathers(kind);
    return f == top ? 0 : steps[f];
  }

  /// The kind still missing that comes home next, or null with all at home.
  int? get missing {
    final at = rescued.indexOf(0);
    return at < 0 ? null : at;
  }

  /// Which chick the boss of [stage] holds: one not yet home if there is any,
  /// else every house has its own.
  int caughtAt(int stage) => missing ?? stage % kinds;

  void add(int kind, [int n = 1]) =>
      rescued[kind] = (rescued[kind] + n).clamp(0, 9999);

  // What a feather is worth in battle. The numbers of the old levels, ranks
  // and awakenings end at the same place as five feathers.
  static int levelOf(int feathers) => 1 + feathers * 8;
  static double powerOf(int feathers) => feathers * .036;
  static double restOf(int feathers) => feathers * .024;
  static double strength(int feathers) =>
      (1 + (levelOf(feathers) - 1) * .01 + feathers * .06) *
      (1 + powerOf(feathers));

  Map<String, dynamic> toJson() => {'rescued': rescued};

  static ChickNest restore(Map raw) {
    final nest = ChickNest(), v = raw['rescued'];
    if (v is List) {
      for (var i = 0; i < kinds && i < v.length; i++) {
        if (v[i] is int) nest.rescued[i] = (v[i] as int).clamp(0, 9999);
      }
    }
    if (nest.rescued.every((n) => n == 0)) nest.rescued[0] = 1;
    return nest;
  }

  /// From a save of before v15.15: no chick may help less than it did, every
  /// gene was one more rescue, and an unused rescue ticket is one too.
  static ChickNest fromOld(Map content) {
    int at(String key, int i, int max, [Object? from]) {
      final v = (from ?? content) is Map ? ((from ?? content) as Map)[key] : 0;
      return v is List && i < v.length && v[i] is int
          ? (v[i] as int).clamp(0, max)
          : 0;
    }

    final nest = ChickNest(), bond = content['petBond'];
    if (content['petLevels'] is! List) return nest;
    for (var i = 0; i < kinds; i++) {
      final level = at('petLevels', i, 70);
      if (level == 0) {
        nest.rescued[i] = 0;
        continue;
      }
      final rank = at('petRanks', i, 5);
      final awake = bond is Map ? at('awakening', i, 3, bond) : 0;
      final was =
          (1 + math.min(.4, (level - 1) * .01) + rank * .06) *
          (1 + awake * (i == 0 ? .06 : .05));
      var f = 0;
      while (f < top && strength(f) < was - 1e-9) {
        f++;
      }
      final genes =
          1 +
          at('petShards', i, 9999) +
          3 * rank * (rank + 1) ~/ 2 +
          awake * (awake + 1) ~/ 2;
      nest.rescued[i] = math.max(genes, f == 0 ? 1 : steps[f - 1]);
    }
    if (nest.rescued.every((n) => n == 0)) nest.rescued[0] = 1;
    final tickets = content['petEggs'];
    for (var i = tickets is int ? tickets.clamp(0, 999) : 0; i > 0; i--) {
      final least = nest.rescued.reduce(math.min);
      nest.add(nest.missing ?? nest.rescued.indexOf(least));
    }
    return nest;
  }
}
