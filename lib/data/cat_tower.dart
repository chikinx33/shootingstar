/// The cat tower (docs/REBUILD_DESIGN.md, 11.2): one way up, a step at a
/// time, paid in churu. The fifth step of every floor holds something big.
enum TowerPrize {
  attack('힘', '공격력 +1.5%'),
  hull('튼튼', '하트가 +2% 튼튼하다'),
  redraw('공짜 뽑기', '다시 뽑기 한 번 공짜'),
  heart('하트', '하트 한 칸 더'),
  habit('버릇', '습성 하나 들고 나간다'),
  kibble('도시락', '사료 30 들고 나간다'),
  thanks('고마움', '살림을 받으면 하트가 더 찬다'),
  ready('준비 끝', '첫 부품에 개조가 달려 온다'),
  paw('발바닥', '덮치기 한 번 더');

  const TowerPrize(this.title, this.line);
  final String title, line;
  bool get big => index >= 2;
}

abstract final class CatTower {
  static const floors = 12, perFloor = 5, top = floors * perFloor;
  static const _big = [
    TowerPrize.redraw, TowerPrize.heart, TowerPrize.habit, //
    TowerPrize.kibble, TowerPrize.heart, TowerPrize.redraw,
    TowerPrize.thanks, TowerPrize.ready, TowerPrize.heart,
    TowerPrize.habit, TowerPrize.redraw, TowerPrize.paw,
  ];

  /// What waits on step [n] (1..60).
  static TowerPrize prize(int n) => n % perFloor == 0
      ? _big[n ~/ perFloor - 1]
      : (n - (n ~/ perFloor)).isOdd
      ? TowerPrize.attack
      : TowerPrize.hull;

  /// From step [n] - 1 up to [n]; the big ones cost half as much again.
  static int price(int n) {
    final plain = 50 + 22 * n;
    return n % perFloor == 0 ? (plain * 1.5).round() : plain;
  }

  static int count(int climbed, TowerPrize p) {
    var n = 0;
    for (var i = 1; i <= climbed && i <= top; i++) {
      if (prize(i) == p) n++;
    }
    return n;
  }

  static double attack(int climbed) => count(climbed, TowerPrize.attack) * .015;
  static double hull(int climbed) => count(climbed, TowerPrize.hull) * .02;

  /// The floor being climbed (0-based); the last one stays once it is done.
  static int floor(int climbed) =>
      climbed >= top ? floors - 1 : climbed ~/ perFloor;
}
