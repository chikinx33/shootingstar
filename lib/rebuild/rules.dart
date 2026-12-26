/// Tuning numbers and content of the rebuild trial (docs/REBUILD_DESIGN.md,
/// stage 1). One unit is one dot of the 135-dot-wide field; times are seconds.
library;

abstract final class Rules {
  static const width = 135.0;

  // Hearts are counted in halves.
  static const life = 10, hitCost = 2, catchHeal = 1;
  static const hurtGrace = 1.5;

  // Crouch: the world slows while the finger is up.
  static const crouchPace = .16, crouchSeconds = .8, crouchRefill = .22;

  // Pounce.
  static const pounces = 2, pounceRefill = 4.0;
  static const pounceReach = 88.0, pounceSpeed = 620.0, pounceMinimum = 16.0;
  static const pounceGrace = .16, pounceWidth = 11.0, pounceDamage = 14.0;
  static const flySpeed = 480.0;

  // Household things.
  static const grabSeconds = 1.5, escapeSeconds = 4.0;
  static const fallSpeed = 24.0, catchReach = 14.0;

  static const maxDanger = 60;
  static const shotDamage = 1.25, shotEvery = .125;
  static const redraw = 25;

  // The first two parts join at once; a box after this wave gives two picks.
  static const firstPicks = 2, boxAfter = 4;
  static const mergedPower = 3.0;

  /// How much tougher each wave's enemies are than the last. Written into the
  /// stage; it never looks at how strong the player has become.
  static const tougher = .08;
  static const thiefDive = 74.0, shutTakes = .12;
}

/// The five places a part can sit; the place decides where it points.
enum Mount { nose, left, right, back, tail }

/// How a part travels, and what it does where it lands.
enum PartKind {
  fish('고등어', '적을 따라간다', '터진다'),
  yarn('털실공', '적 사이를 튕긴다', '실로 묶는다'),
  rod('낚싯대', '앞을 크게 휘두른다', '끌어당긴다'),
  bell('방울', '둥글게 울려 퍼진다', '멍하게 만든다');

  const PartKind(this.title, this.travel, this.effect);
  final String title, travel, effect;
}

enum Mod {
  more('하나 더', '한 번 더 나간다'),
  bounce('튕기기', '맞고 또 튄다'),
  pierce('꿰뚫기', '막혀도 뚫는다'),
  big('커지기', '크고 세진다'),
  fast('빨라지기', '더 자주 나간다'),
  split('쪼개지기', '맞으면 조각난다');

  const Mod(this.title, this.line);
  final String title, line;
}

/// A part on the craft. A merged part travels like [travel], lands like
/// [effect] and keeps the changes of both.
class Part {
  Part(this.travel, this.mount) : effect = travel, merged = false;
  Part.merge(Part a, Part b)
    : travel = a.travel,
      effect = b.travel,
      mount = a.mount,
      merged = true {
    mods.addAll(a.mods);
    mods.addAll(b.mods);
  }

  final PartKind travel, effect;
  final Mount mount;
  final bool merged;
  final mods = <Mod>[];
  double wait = .4;

  int count(Mod m) => mods.where((e) => e == m).length;
  bool get full => mods.length >= 2;
  String get title =>
      merged ? '${travel.title}×${effect.title}' : travel.title;

  double get power => (merged ? Rules.mergedPower : 1) * (1 + .3 * count(Mod.big));
  double get size => 1 + .35 * count(Mod.big);
  double get every =>
      switch (travel) {
        PartKind.fish => 1.15,
        PartKind.yarn => 1.35,
        PartKind.rod => 1.45,
        PartKind.bell => 2.2,
      } /
      (1 + .4 * count(Mod.fast));
}

enum FoeKind {
  dust(4, 7),
  thief(26, 9),
  sprayer(14, 8),
  spinner(20, 10),
  robot(30, 11),
  boss(1600, 24);

  const FoeKind(this.health, this.radius);
  final double health, radius;
}

/// One entry of a wave: [kind] comes in at [x] after [at] seconds.
class Entry {
  const Entry(this.at, this.kind, this.x, {this.path = 0, this.y = -14});
  final double at, x, y;
  final FoeKind kind;

  /// Dust: 0 straight, 1 snake, 2 slanting right, 3 slanting left.
  final int path;
}

List<Entry> _v(double at, double x, {int n = 5, int path = 0}) => [
  for (var i = 0; i < n; i++)
    Entry(
      at + (i - n ~/ 2).abs() * .28,
      FoeKind.dust,
      x + (i - n ~/ 2) * 17,
      path: path,
    ),
];
List<Entry> _snake(double at, double x, {int n = 6}) => [
  for (var i = 0; i < n; i++) Entry(at + i * .42, FoeKind.dust, x, path: 1),
];
List<Entry> _slant(double at, bool right, {int n = 5}) => [
  for (var i = 0; i < n; i++)
    Entry(
      at + i * .38,
      FoeKind.dust,
      right ? 6 : Rules.width - 6,
      path: right ? 2 : 3,
    ),
];

/// Every wave asks one question; a new enemy first comes alone.
final waves = <({String asks, List<Entry> entries})>[
  (
    asks: '쏘고 비키기',
    entries: [..._v(.3, 67), ..._v(4, 38), ..._v(7, 98)],
  ),
  (
    asks: '도둑을 잡고 살림 받기',
    entries: [
      const Entry(.5, FoeKind.thief, 67),
      ..._slant(4.5, true),
      const Entry(7.5, FoeKind.thief, 102),
      ..._slant(9, false),
    ],
  ),
  (
    asks: '겨누는 적 사이로 비키기',
    entries: [
      const Entry(.4, FoeKind.sprayer, 40),
      const Entry(1, FoeKind.sprayer, 95),
      ..._v(5, 67),
      const Entry(7.5, FoeKind.sprayer, 67),
    ],
  ),
  (
    asks: '털실은 덮쳐서 되돌리기',
    entries: [
      const Entry(.4, FoeKind.spinner, 67),
      ..._v(5, 34),
      ..._v(6.5, 101),
      const Entry(9, FoeKind.spinner, 40),
    ],
  ),
  (
    asks: '양쪽 도둑, 어느 쪽부터',
    entries: [
      const Entry(.4, FoeKind.thief, 22),
      const Entry(.9, FoeKind.thief, 113),
      ..._snake(3, 67),
      const Entry(6.5, FoeKind.sprayer, 67),
      const Entry(9, FoeKind.thief, 67),
    ],
  ),
  (
    asks: '막는 적의 뒤로 돌아가기',
    entries: [
      const Entry(.4, FoeKind.robot, 67),
      const Entry(3.5, FoeKind.thief, 67),
      const Entry(6, FoeKind.robot, 36),
      const Entry(6.4, FoeKind.robot, 99),
      ..._slant(7, true),
    ],
  ),
  (
    asks: '털실을 튕길까, 도둑을 쫓을까',
    entries: [
      const Entry(.4, FoeKind.spinner, 36),
      const Entry(1, FoeKind.thief, 100),
      const Entry(3.6, FoeKind.sprayer, 98),
      const Entry(5, FoeKind.thief, 40),
      ..._snake(6, 30),
      ..._snake(6.4, 105),
      const Entry(9, FoeKind.spinner, 98),
    ],
  ),
  (
    asks: '한꺼번에 막기',
    entries: [
      ..._v(.3, 67, n: 7),
      const Entry(1.5, FoeKind.robot, 45),
      const Entry(1.8, FoeKind.robot, 90),
      const Entry(3.6, FoeKind.thief, 30),
      const Entry(4, FoeKind.thief, 105),
      ..._slant(5, true, n: 6),
      ..._slant(5.4, false, n: 6),
      const Entry(8, FoeKind.spinner, 67),
      const Entry(9, FoeKind.sprayer, 28),
      const Entry(9.3, FoeKind.sprayer, 107),
      const Entry(11, FoeKind.thief, 67),
    ],
  ),
];

/// What Minji's yard holds, left to right.
enum Keep {
  teddy('인형'),
  ball('축구공'),
  fan('선풍기');

  const Keep(this.title);
  final String title;
}
