import 'dart:math' as math;

import 'content_systems.dart' show ContentSystems;
import 'fleet_journal.dart' show FleetReward;

/// Paid once a round, for the first flight that gets this far.
class RoundPrize {
  const RoundPrize(this.goal, this.gift);
  final int goal;
  final FleetReward gift;
}

/// One player's page of a flight everybody flies alike: the best of this
/// round, the best ever, and what is still to be won. A round begins on
/// Monday, Korean time, and goes by that day's date, as on the server
/// (server/src/contest.mjs). What a place in the table is worth is nothing:
/// prizes look only at one's own best.
class RoundBook {
  RoundBook(this.kind, this.prizes);

  /// 새벽 세 시: how many waves were met.
  RoundBook.hours() : this('hours', hoursPrizes);

  /// 거대 보스 소동: how hard the giant was hit.
  RoundBook.giant() : this('giant', giantPrizes);

  static const giantPrizes = [
    RoundPrize(10000, FleetReward(credits: 300)),
    RoundPrize(20000, FleetReward(plans: 5)),
    RoundPrize(35000, FleetReward(gearKeys: 1)),
    RoundPrize(50000, FleetReward(plans: 10)),
    RoundPrize(75000, FleetReward(gearKeys: 2)),
  ];

  static const hoursPrizes = [
    RoundPrize(5, FleetReward(credits: 200)),
    RoundPrize(10, FleetReward(plans: 5)),
    RoundPrize(15, FleetReward(gearKeys: 1)),
    RoundPrize(20, FleetReward(plans: 10)),
    RoundPrize(30, FleetReward(gearKeys: 2)),
    RoundPrize(40, FleetReward(plans: 20)),
  ];

  final String kind;
  final List<RoundPrize> prizes;
  String round = '';
  int best = 0, seconds = 0, hull = 0, record = 0;

  /// Saturday and Sunday in Seoul: when the giant is about.
  static bool weekend(DateTime now) => ContentSystems.seoul(now).weekday > 5;

  static String roundOf(DateTime now) {
    final day = ContentSystems.seoul(now);
    return ContentSystems.seoul(now.subtract(Duration(days: day.weekday - 1)))
        .toIso8601String()
        .substring(0, 10);
  }

  /// The number all flights of [round] are drawn from.
  static int seedOf(String round) =>
      (DateTime.tryParse('${round}T00:00:00Z')?.millisecondsSinceEpoch ?? 0) ~/
      Duration.millisecondsPerDay ~/
      7;

  bool turn(String now) {
    if (round == now) return false;
    round = now;
    best = seconds = hull = 0;
    return true;
  }

  /// The next thing to be won in this round.
  RoundPrize? get next => prizes.where((p) => p.goal > best).firstOrNull;

  /// A flight ended at [score]; returns the prizes it reached.
  List<RoundPrize> add(int score, {required int seconds, required int hull}) {
    if (score <= best) return const [];
    final won = [
      for (final p in prizes)
        if (p.goal > best && p.goal <= score) p,
    ];
    best = score;
    this.seconds = seconds;
    this.hull = hull;
    record = math.max(record, score);
    return won;
  }

  Map<String, dynamic> toJson() => {
    'round': round,
    'best': best,
    'seconds': seconds,
    'hull': hull,
    'record': record,
  };

  void restore(dynamic raw) {
    if (raw is! Map || raw['round'] is! String) return;
    int read(String key, int most) {
      final v = raw[key];
      return v is int ? v.clamp(0, most) : 0;
    }

    round = raw['round'] as String;
    best = read('best', 2000000000);
    seconds = read('seconds', 14400);
    hull = read('hull', 9);
    record = math.max(best, read('record', 2000000000));
  }
}
