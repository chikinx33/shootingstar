part of 'engine.dart';

/// What the cat did for the gauge, on its way there as a spark.
class ChargeMote {
  ChargeMote(this.from, this.worth);
  static const life = .42;
  final Offset from;
  final double worth;
  double age = 0;
}

/// The gauge of the grand merge (docs/REBUILD_DESIGN.md, 6.5). It fills with
/// what a cat does well — yarn batted back, things caught, foes bitten — and
/// only slowly by itself. Played well it is full about every ninety seconds.
/// What happens then is in [TitanCat].
extension CommonUltimate on GameEngine {
  // v12.20 F4: the very first flight keeps it back; the second flight
  // introduces it.
  bool get hasCommonUltimate =>
      (unifiedModules || pilot == 'common') && !firstFlight;
  double get ultimateCharge => _ultimateCharge;
  double get ultimateRemaining => math.max(0, _ultimateUntil - combatTime);
  bool get ultimateReady =>
      hasCommonUltimate &&
      _ultimateCharge >= 100 &&
      ultimateRemaining == 0 &&
      mergingPart == null &&
      fork == null &&
      !resolvingBoss &&
      !pouncing &&
      !paused &&
      !finished &&
      choices.isEmpty;

  /// Seconds of flight for a full gauge when the cat does nothing for it.
  static const idleSeconds = 180.0;

  /// What a deed is worth, of a hundred.
  static const swatWorth = 5.0, keepWorth = 9.0, biteWorth = 4.0;

  /// Which robot the current craft makes.
  int get ultimateKind => unifiedModules ? shipIndex.clamp(0, 2) : 0;

  static const ultimateNames = ['왕치즈', '왕구름', '왕까미'];
  static const ultimateLines = ['한 방이 크다', '앞발이 멀리 닿는다', '앞발이 두 배 빠르다'];
  static const ultimateAssets = [
    'assets/art/icons_v14/titan_0.webp',
    'assets/art/icons_v14/titan_1.webp',
    'assets/art/icons_v14/titan_2.webp',
  ];
  String get ultimateName => ultimateNames[ultimateKind];

  String get ultimateDescription => hasCommonUltimate
      ? '$ultimateName · 충전 ${_ultimateCharge.floor()}% · 사용 $_ultimateUses회\n'
            '${ultimateLines[ultimateKind]}'
      : '';

  /// Something for the gauge happened [at].
  void _earnCharge(double worth, Offset at) {
    if (!hasCommonUltimate || titanActive || _ultimateCharge >= 100) return;
    chargeMotes.add(ChargeMote(at, worth));
  }

  void _updateCommonUltimate(double dt) {
    chargeFlash = math.max(0, chargeFlash - dt);
    for (final m in chargeMotes) {
      m.age += dt;
      if (m.age < ChargeMote.life) continue;
      chargeFlash = .22;
      if (titanActive) continue;
      _ultimateCharge = math.min(100, _ultimateCharge + m.worth);
    }
    chargeMotes.removeWhere((m) => m.age >= ChargeMote.life);
    if (!hasCommonUltimate) return;
    if (titanActive) {
      _titanStep(dt);
    } else if (_titanOut) {
      _titanEnds();
    } else if (fork == null) {
      _ultimateCharge = math.min(
        100,
        _ultimateCharge +
            dt *
                (100 / idleSeconds) *
                (1 + .15 * (moduleLoadout?.supportPower('capacitor') ?? 0)),
      );
    }
  }
}
