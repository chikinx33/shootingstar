part of 'engine.dart';

/// What a flight is for: a house, or one of the two rounds everybody flies
/// (docs/REBUILD_DESIGN.md, chapter 12).
enum Sortie { house, hours, giant }

/// 새벽 세 시: nothing to guard and no boss, only wave after wave until the
/// hearts are gone. Everyone meets the same waves for a week. Now and then
/// the cat runs for no reason at all, the way cats do at that hour.
extension SmallHours on GameEngine {
  /// Nobody lasts four hours; if anyone does, the sun comes up.
  static const dawn = 4 * 3600.0;

  /// Seconds of the mad dash and how much quicker pounces come back in it.
  static const dash = 8.0, rush = 9.0;

  /// How much a hit hurts beside the same one over a house.
  static const sting = .8;

  bool get smallHours => sortie == Sortie.hours;

  /// The wave being fought: the score of the night.
  int get reached => _waveId;

  /// Every wave is a little stronger than the last, without an end. The first
  /// eight are for putting a build together.
  double get hoursThreat =>
      1.0 *
      math.pow(1.09, (_waveId - 1).clamp(0, 7)) *
      math.pow(1.13, math.max(0, _waveId - 8));

  /// What the night adds to a wave stays away for the first four.
  bool get nightTricks => challenge && !(smallHours && _waveId < 5);

  /// The later it gets, the quicker they all are.
  double get hurry =>
      smallHours ? math.min(3.5, 1 + .014 * math.max(0, _waveId - 5)) : 1;

  /// Decides what comes: shared by everyone in a round, so that how the cards
  /// and drops fall can never change the waves.
  CombatRandom get waveDice => smallHours ? _roundDice : random;

  /// Every wave has its own dice: a chief that outlived its wave for one cat
  /// and not for another must not change what either meets next.
  void _rollWave() {
    if (smallHours) _roundDice = CombatRandom(round * 1000 + _waveId);
  }

  /// How far the flight has come, for what may be mixed into a wave.
  double get _lateness =>
      smallHours ? math.min(1, _waveId / 22) : elapsed / duration;

  Set<FoeJob> get _known => smallHours
      ? {...jobsAt(99)}.difference(const {FoeJob.thief})
      : jobsAt(stageIndex);
  FoeJob? get _debut => smallHours ? null : debutAt(stageIndex);

  /// One more errand for every eight waves behind the cat.
  List<Entry> _pressing(WaveCard card) {
    if (!smallHours || _waveId <= 8) return const [];
    final jobs = [
      for (final j in _known)
        if (j != FoeJob.dust && j != FoeJob.laundry && j != FoeJob.fixer) j,
    ];
    return [
      for (var i = 0; i < math.min(8, (_waveId - 1) ~/ 8); i++)
        Entry(
          1.5 + i * .9,
          jobs[waveDice.nextInt(jobs.length)],
          60 + waveDice.nextDouble() * 300,
        ),
    ];
  }

  void _missedOne(Foe e) {
    final job = e.job;
    if (!smallHours || job == null || e.hp <= 0) return;
    if (_missed.length < 12) _missed.add((job, e.hp));
  }

  /// Nobody is guarding a door here, so whoever got past comes round again
  /// with the next wave: only what is caught is gone.
  void _missedReturn() {
    if (_missed.isEmpty) return;
    final room = math.max(0, FoeWork.foeLimit - 6 - enemies.length);
    for (final (i, (job, left)) in _missed.take(room).indexed) {
      final foe = hire(job, 50 + random.nextDouble() * 320)
        ..position -= Offset(0, 26.0 * i)
        ..waveId = -1;
      foe.hp = math.min(foe.hp, left);
      enemies.add(foe);
    }
    if (_hinted.isEmpty) {
      _hinted.add(FoeJob.thief);
      pickupNotice = '놓친 놈이 또 온다냥!';
      noticeTime = 2;
    }
    _missed.clear();
  }

  /// The third wave of every five.
  bool _startZoomies() {
    // a heart comes with the fourth of every five
    if (smallHours && _waveId % 5 == 4) {
      supplies.add(Supply(_safeDrop(), 0));
    }
    if (!smallHours || _waveId % 5 != 3) return false;
    zoomies = dash;
    pickupNotice = '우다다 시간이다냥!';
    noticeTime = 2.2;
    onEvent?.call('zoomies');
    return true;
  }
}
