/// Original earned rewards. No premium currency, checkout or ad entitlement.
class FleetReward {
  const FleetReward({
    this.credits = 0,
    this.plans = 0,
    this.gearKeys = 0,
    this.collectionKeys = 0,
  });
  final int credits, plans, gearKeys, collectionKeys;
  String get summary => [
    if (credits > 0) '$credits 츄르',
    if (plans > 0) '별가루 $plans',
    if (gearKeys > 0) '상자 열쇠 $gearKeys',
    if (collectionKeys > 0) '수집품 보급권 $collectionKeys',
  ].join(' · ');
}
