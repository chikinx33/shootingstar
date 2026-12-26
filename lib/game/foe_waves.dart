/// What the invaders came to do, and the forty waves they do it in
/// (docs/REBUILD_DESIGN.md, chapter 9). One unit is a point of the 420-wide
/// field; times are seconds. A wave is written by hand around one question.
library;

/// Every foe has a different errand; none differs by health alone.
enum FoeJob {
  dust(24, 13, 'dust', 5),
  thief(130, 17, 'thief', 14),
  sprayer(95, 15, 'enemy-3', 11),
  spinner(120, 18, 'spinner', 11),
  robot(170, 19, 'enemy-0', 14),
  clipper(120, 17, 'enemy-7', 12),
  alarm(140, 16, 'enemy-10', 14),
  dryer(150, 17, 'enemy-8', 13),
  laundry(110, 22, 'laundry', 7),
  iron(170, 18, 'iron', 13),
  fixer(110, 15, 'fixer', 13),
  washer(420, 27, 'washer', 26),
  chief(1200, 30, 'enemy-mid', 60);

  const FoeJob(this.health, this.radius, this.sprite, this.worth);

  /// [health] is what it takes on the first wave of the first house;
  /// [worth] is the experience a fallen one pays.
  final double health, radius, worth;
  final String sprite;

  bool get heavy => this == robot || this == washer || this == chief;
}

/// How dust falls.
enum Drift { straight, snake, right, left }

/// One line of a wave: [job] comes in at [x], [at] seconds after the wave.
class Entry {
  const Entry(this.at, this.job, this.x, {this.drift = Drift.straight});
  final double at, x;
  final FoeJob job;
  final Drift drift;

  Entry mirrored() => Entry(
    at,
    job,
    420 - x,
    drift: switch (drift) {
      Drift.right => Drift.left,
      Drift.left => Drift.right,
      _ => drift,
    },
  );
}

class WaveCard {
  const WaveCard(this.asks, this.level, this.entries);

  /// The question the wave puts to the player.
  final String asks;

  /// 0 introduces a foe; 1..4 say how late in a flight it may come.
  final int level;
  final List<Entry> entries;

  Set<FoeJob> get jobs => {for (final e in entries) e.job};
}

/// The house (1-1 .. 1-10) each foe first shows up at.
const firstHouse = {
  FoeJob.dust: 0,
  FoeJob.thief: 0,
  FoeJob.sprayer: 0,
  FoeJob.spinner: 1,
  FoeJob.robot: 2,
  FoeJob.clipper: 3,
  FoeJob.alarm: 4,
  FoeJob.dryer: 5,
  FoeJob.laundry: 6,
  FoeJob.iron: 7,
  FoeJob.fixer: 8,
  FoeJob.washer: 9,
};

Set<FoeJob> jobsAt(int stageIndex) => {
  for (final e in firstHouse.entries)
    if (stageIndex >= e.value) e.key,
};

/// The foe this house is the first to meet, if any.
FoeJob? debutAt(int stageIndex) {
  if (stageIndex == 0) return FoeJob.thief;
  for (final e in firstHouse.entries) {
    if (e.value == stageIndex) return e.key;
  }
  return null;
}

List<Entry> _vee(double at, double x, [int n = 5]) => [
  for (var i = 0; i < n; i++)
    Entry(
      at + (i - n ~/ 2).abs() * .26,
      FoeJob.dust,
      (x + (i - n ~/ 2) * 50).clamp(20, 400),
    ),
];
List<Entry> _snake(double at, double x, [int n = 6]) => [
  for (var i = 0; i < n; i++)
    Entry(at + i * .4, FoeJob.dust, x, drift: Drift.snake),
];
List<Entry> _slant(double at, Drift way, [int n = 5]) => [
  for (var i = 0; i < n; i++)
    Entry(at + i * .36, FoeJob.dust, way == Drift.right ? 14 : 406, drift: way),
];

/// Dust blowing along with a wave.
List<Entry> escort(double at, double x) => _snake(at, x, 5);

/// A row of washing: three pieces side by side on one line.
List<Entry> _line(double at, double x) => [
  for (var i = -1; i < 2; i++) Entry(at, FoeJob.laundry, x + i * 52),
];

const _thief = FoeJob.thief,
    _spray = FoeJob.sprayer,
    _spin = FoeJob.spinner,
    _robot = FoeJob.robot,
    _clip = FoeJob.clipper,
    _alarm = FoeJob.alarm,
    _dry = FoeJob.dryer,
    _iron = FoeJob.iron,
    _fix = FoeJob.fixer,
    _wash = FoeJob.washer;

final waveCards = <WaveCard>[
  // ------------------------------------------------ dust, thief, sprayer
  WaveCard('쏘고 비키기', 1, [..._vee(.2, 210), ..._vee(3.4, 110), ..._vee(6, 310)]),
  WaveCard('도둑을 잡고 살림 받기', 0, [
    const Entry(.3, _thief, 210),
    ..._slant(4, Drift.right),
    const Entry(7, _thief, 320),
  ]),
  WaveCard('겨누는 적 옆으로 비키기', 1, [
    const Entry(.3, _spray, 120),
    const Entry(1, _spray, 300),
    ..._vee(5, 210),
  ]),
  WaveCard('떼를 쓸까, 도둑을 쫓을까', 1, [
    ..._snake(.2, 100),
    const Entry(1.5, _thief, 330),
    ..._snake(5, 320),
    const Entry(6.5, _thief, 90),
  ]),
  WaveCard('양쪽 도둑, 어느 쪽부터', 2, [
    const Entry(.3, _thief, 70),
    const Entry(.8, _thief, 350),
    ..._vee(4, 210),
    const Entry(7, _thief, 210),
  ]),
  WaveCard('겨누는 틈에 도둑이 온다', 2, [
    const Entry(.2, _spray, 90),
    const Entry(.2, _spray, 330),
    const Entry(3, _thief, 210),
    ..._slant(6, Drift.left),
  ]),
  WaveCard('좌우로 번갈아 비키기', 2, [
    ..._slant(.2, Drift.right, 7),
    ..._slant(3, Drift.left, 7),
    const Entry(5, _spray, 210),
  ]),
  WaveCard('셋이 겨눈다', 3, [
    const Entry(.2, _spray, 80),
    const Entry(.6, _spray, 210),
    const Entry(1, _spray, 340),
    ..._vee(5, 210, 7),
  ]),
  WaveCard('도둑 셋이 차례로', 3, [
    const Entry(.2, _thief, 80),
    const Entry(2.6, _thief, 210),
    const Entry(5, _thief, 340),
    ..._snake(3, 150),
    ..._snake(3.2, 270),
  ]),
  WaveCard('떼 속에 숨은 도둑', 3, [
    ..._vee(.2, 210, 7),
    const Entry(.9, _thief, 210),
    ..._vee(4, 130),
    ..._vee(4.4, 290),
    const Entry(5.2, _thief, 290),
    const Entry(7, _spray, 130),
  ]),
  WaveCard('비질하듯 쓸기', 1, [
    ..._snake(.2, 80, 7),
    ..._snake(2, 340, 7),
    ..._vee(6, 210, 7),
  ]),
  WaveCard('한꺼번에 막기', 4, [
    ..._vee(.2, 210, 7),
    const Entry(1.4, _spray, 90),
    const Entry(1.6, _spray, 330),
    const Entry(3.4, _thief, 140),
    const Entry(3.8, _thief, 280),
    ..._slant(6, Drift.right, 6),
    ..._slant(6.4, Drift.left, 6),
  ]),
  // ------------------------------------------------------------- spinner
  WaveCard('털실은 받아쳐서 되돌리기', 0, [
    const Entry(.3, _spin, 210),
    ..._vee(5, 110),
    ..._vee(6.4, 310),
  ]),
  WaveCard('털실 둘, 어느 것부터', 2, [
    const Entry(.3, _spin, 100),
    const Entry(1.2, _spin, 320),
    ..._snake(5, 210),
  ]),
  WaveCard('털실을 튕길까, 도둑을 쫓을까', 3, [
    const Entry(.3, _spin, 110),
    const Entry(1.4, _thief, 320),
    const Entry(4, _spray, 310),
    const Entry(5, _thief, 120),
  ]),
  WaveCard('노란 것은 치고 붉은 것은 피하기', 3, [
    const Entry(.2, _spin, 210),
    const Entry(.8, _spray, 90),
    const Entry(.8, _spray, 330),
    ..._vee(6, 210, 7),
  ]),
  // --------------------------------------------------------------- robot
  WaveCard('막는 적은 옆에서', 0, [
    const Entry(.3, _robot, 210),
    ..._vee(5, 100),
    ..._vee(6, 320),
  ]),
  WaveCard('로봇 뒤에 숨은 도둑', 2, [
    const Entry(.2, _robot, 210),
    const Entry(2.2, _thief, 210),
    ..._slant(6, Drift.right),
  ]),
  WaveCard('두 로봇 사이', 3, [
    const Entry(.2, _robot, 110),
    const Entry(.6, _robot, 310),
    const Entry(3.2, _spray, 210),
    const Entry(6, _thief, 210),
  ]),
  WaveCard('털실로 로봇 넘어뜨리기', 3, [
    const Entry(.2, _robot, 150),
    const Entry(.8, _spin, 290),
    ..._snake(5, 100),
  ]),
  // ------------------------------------------------------------- clipper
  WaveCard('붉은 줄에서 비켜서기', 0, [const Entry(.3, _clip, 210), ..._vee(5.4, 210)]),
  WaveCard('줄 두 개', 2, [
    const Entry(.3, _clip, 100),
    const Entry(1.3, _clip, 320),
    ..._snake(6, 210),
  ]),
  WaveCard('돌진을 피하며 도둑 잡기', 3, [
    const Entry(.3, _clip, 320),
    const Entry(1, _thief, 100),
    const Entry(5.4, _thief, 320),
    ..._vee(6, 160),
  ]),
  WaveCard('비킬 자리에 겨눈 탄', 4, [
    const Entry(.3, _clip, 120),
    const Entry(.9, _clip, 300),
    const Entry(2, _spray, 210),
    const Entry(5, _spin, 210),
  ]),
  // --------------------------------------------------------------- alarm
  WaveCard('울리기 전에 끄기', 0, [
    ..._vee(.2, 210),
    const Entry(1.4, _alarm, 210),
    const Entry(5, _spray, 110),
  ]),
  WaveCard('시계는 왼쪽, 도둑은 오른쪽', 2, [
    const Entry(.3, _alarm, 80),
    const Entry(.6, _thief, 340),
    ..._snake(5, 210),
  ]),
  WaveCard('로봇이 시계를 지킨다', 3, [
    const Entry(.2, _robot, 210),
    const Entry(1.2, _alarm, 210),
    ..._slant(5, Drift.left),
    const Entry(6.4, _thief, 100),
  ]),
  WaveCard('빨라지면 위험한 떼', 4, [
    const Entry(.2, _alarm, 330),
    ..._vee(3, 210, 7),
    const Entry(3.6, _clip, 120),
    ..._snake(6, 120),
    ..._snake(6.4, 300),
  ]),
  // --------------------------------------------------------------- dryer
  WaveCard('바람을 거슬러 가기', 0, [
    const Entry(.3, _dry, 60),
    ..._vee(4.4, 280),
    ..._vee(6.4, 140),
  ]),
  WaveCard('바람에 밀리며 비키기', 3, [
    const Entry(.3, _dry, 360),
    const Entry(1.6, _spray, 120),
    const Entry(4, _thief, 210),
  ]),
  WaveCard('맞바람 사이 도둑', 4, [
    const Entry(.3, _dry, 60),
    const Entry(2.8, _thief, 300),
    const Entry(4, _dry, 360),
    const Entry(6, _thief, 120),
  ]),
  // ------------------------------------------------------------- laundry
  WaveCard('빨래 걷어 내기', 0, [
    ..._line(.3, 210),
    const Entry(1.6, _spray, 210),
    ..._vee(6, 210),
  ]),
  WaveCard('빨래 뒤의 도둑과 시계', 3, [
    ..._line(.3, 140),
    const Entry(1.2, _alarm, 140),
    const Entry(3.6, _thief, 330),
    ..._slant(6, Drift.left),
  ]),
  WaveCard('빨래 뒤에서 털실이 굴러온다', 3, [
    ..._line(.3, 280),
    const Entry(1.2, _spin, 280),
    const Entry(4, _clip, 100),
  ]),
  // ---------------------------------------------------------------- iron
  WaveCard('지붕의 다리미 치우기', 0, [
    const Entry(.4, _iron, 210),
    ..._vee(5, 110),
    ..._vee(6.4, 310),
  ]),
  WaveCard('다리미 사이로 받기', 4, [
    const Entry(.3, _iron, 110),
    const Entry(1.4, _iron, 310),
    const Entry(3, _thief, 210),
    const Entry(5, _spray, 210),
  ]),
  // --------------------------------------------------------------- fixer
  WaveCard('고치는 줄 끊기', 0, [
    const Entry(.3, _robot, 250),
    const Entry(1.2, _fix, 110),
    ..._vee(6, 210),
  ]),
  WaveCard('고쳐 주는 돌진', 4, [
    const Entry(.3, _spin, 110),
    const Entry(.9, _fix, 210),
    const Entry(1.8, _spray, 320),
    const Entry(5, _thief, 210),
  ]),
  // -------------------------------------------------------------- washer
  WaveCard('세탁기를 부술까, 도둑을 막을까', 0, [
    const Entry(.3, _wash, 210),
    const Entry(4, _thief, 90),
    const Entry(6.5, _thief, 330),
  ]),
  WaveCard('세탁기와 수리공', 4, [
    const Entry(.3, _wash, 130),
    const Entry(1.4, _fix, 310),
    const Entry(4.4, _dry, 360),
    const Entry(6.4, _thief, 210),
  ]),
];
