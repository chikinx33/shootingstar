/// A star is a thing that stayed: each house keeps three things on its roof
/// and every one still there when the house is won is a star, by day and by
/// night (docs/REBUILD_DESIGN.md, chapter 5). The best flight counts.
class StarBook {
  StarBook();

  /// Which of a house's three things stood there, one bit each.
  final Map<int, int> day = {}, night = {};

  /// Stars on the way from one box key to the next.
  static const step = 10;

  static int count(int mask) => (mask & 1) + (mask >> 1 & 1) + (mask >> 2 & 1);

  int mask(int stage, {bool night = false}) =>
      (night ? this.night : day)[stage] ?? 0;
  int of(int stage, {bool night = false}) => count(mask(stage, night: night));

  int get total => [
    ...day.values,
    ...night.values,
  ].fold(0, (sum, mask) => sum + count(mask));

  /// Notes a won house; how many stars more than ever before.
  int record(int stage, int kept, {bool night = false}) {
    final before = of(stage, night: night), now = count(kept & 7);
    if (now <= before) return 0;
    (night ? this.night : day)[stage] = kept & 7;
    return now - before;
  }

  Map<String, dynamic> toJson() => {
    for (final (name, book) in [('day', day), ('night', night)])
      name: {for (final e in book.entries) '${e.key}': e.value},
  };

  /// Houses won before there were stars start with one.
  static StarBook restore(dynamic raw, Set<int> days, Set<int> nights) {
    final book = StarBook();
    for (final (name, target, won) in [
      ('day', book.day, days),
      ('night', book.night, nights),
    ]) {
      final saved = raw is Map ? raw[name] : null;
      if (saved is Map) {
        for (final e in saved.entries) {
          final stage = int.tryParse('${e.key}'), mask = e.value;
          if (stage == null || stage < 0 || stage >= 100) continue;
          if (mask is int && mask > 0 && mask < 8) target[stage] = mask;
        }
      } else if (raw is! Map) {
        for (final stage in won) {
          target[stage] = 1;
        }
      }
    }
    return book;
  }
}
