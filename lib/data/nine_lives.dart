import 'dart:math' as math;

/// A cat has nine lives (docs/REBUILD_DESIGN.md, 11.5). Only a lost flight
/// takes one; they come back by themselves, one every twenty minutes, and
/// nothing is ever sold for them.
class NineLives {
  NineLives({this.fullAt = 0, this.graceUntil = 0});

  static const most = 9;
  static const each = 20 * 60 * 1000, grace = 2 * 24 * 3600 * 1000;

  /// A flight given up before this is no defeat.
  static const mercy = 15;

  /// When all nine will be back, and until when none is lost (UTC ms).
  int fullAt, graceUntil;

  int count(int now) => (most - ((fullAt - now) / each).ceil()).clamp(0, most);

  /// The first two days.
  bool safe(int now) => now < graceUntil;

  /// Milliseconds to the next one, 0 when all are there.
  int next(int now) {
    final left = fullAt - now;
    return left <= 0 ? 0 : (left - 1) % each + 1;
  }

  /// A lost flight; whether it took a life.
  bool lose(int now) {
    if (safe(now) || count(now) == 0) return false;
    fullAt = math.max(fullAt, now) + each;
    return true;
  }

  bool giveBack(int now) {
    if (count(now) >= most) return false;
    fullAt -= each;
    return true;
  }

  Map<String, dynamic> toJson() => {'fullAt': fullAt, 'grace': graceUntil};

  /// A save from before there were lives begins its two days [now]. A clock
  /// set back never costs more than all nine.
  static NineLives restore(dynamic raw, int now) {
    int read(String key, int most) {
      final v = raw is Map ? raw[key] : null;
      return v is int ? v.clamp(0, most) : 0;
    }

    return NineLives(
      fullAt: read('fullAt', now + most * each),
      graceUntil: raw is Map ? read('grace', now + grace) : now + grace,
    );
  }
}
