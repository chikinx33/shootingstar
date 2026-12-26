/// Original earned rewards. No premium currency, checkout or ad entitlement.
class FleetReward {
  const FleetReward({
    this.credits = 0,
    this.plans = 0,
    this.food = 0,
    this.gearKeys = 0,
    this.eggs = 0,
    this.collectionKeys = 0,
  });
  final int credits, plans, food, gearKeys, eggs, collectionKeys;
  String get summary => [
    if (credits > 0) '$credits 츄르',
    if (plans > 0) '별가루 $plans',
    if (food > 0) '먹이 $food',
    if (gearKeys > 0) '상자 열쇠 $gearKeys',
    if (eggs > 0) '펫 구조권 $eggs',
    if (collectionKeys > 0) '수집품 보급권 $collectionKeys',
  ].join(' · ');
}
