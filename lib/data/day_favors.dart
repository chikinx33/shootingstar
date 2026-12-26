import 'dart:math' as math;

import 'fleet_journal.dart' show FleetReward;

/// What a neighbour's cat may ask for (docs/REBUILD_DESIGN.md, chapter 12).
enum Favor {
  win('집 한 채만\n지켜 달라냥', 1),
  things('살림 다섯 개만\n지켜 달라냥', 5),
  whole('살림 셋을\n몽땅 지켜 달라냥', 1),
  chase('시끄러운 놈들\n백 마리만!', 100),
  boss('대장 둘만\n혼내 달라냥', 2),
  pounce('덮치기 서른 번\n보여 달라냥', 30),
  yarn('실뭉치 열 개만\n쳐 내라냥', 10),
  night('밤에도 한 번\n지켜 달라냥', 1),
  box('상자 하나만\n뜯어 보라냥', 1),
  merge('부품 한 번\n합쳐 보라냥', 1),
  turf('내 영역도\n돌아보라냥', 1);

  const Favor(this.line, this.target);
  final String line;
  final int target;

  /// Can be done without a flight.
  bool get home => this == box || this == merge || this == turf;
}

/// 오늘의 부탁: three a day, all on one board. A done one pays churu, all
/// three together a key.
class DayFavors {
  DayFavors();
  static const each = FleetReward(credits: 80);
  static const all = FleetReward(plans: 3, gearKeys: 2);

  String day = '';
  List<Favor> today = [];

  /// How far each has got, and which were paid.
  List<int> done = [0, 0, 0];
  List<bool> paid = [false, false, false];

  bool ready(int i) =>
      i < today.length && !paid[i] && done[i] >= today[i].target;
  int get waiting =>
      [for (var i = 0; i < today.length; i++) i].where(ready).length;
  bool get complete => today.isNotEmpty && paid.every((p) => p);

  /// Another morning: three new ones, different every day but the same
  /// however often the game is opened. Returns what yesterday's still owed.
  FleetReward? advance(String now, {bool night = false, bool merge = false}) {
    if (day == now) return null;
    final owed = pay();
    day = now;
    final pool =
        [
          for (final f in Favor.values)
            if ((f != Favor.night || night) && (f != Favor.merge || merge)) f,
        ]..shuffle(
          math.Random(
            now.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0xffffff),
          ),
        );
    // never two that need no flight, and the one for flying comes first
    final flights = pool.where((f) => !f.home).toList();
    final home = pool.where((f) => f.home).first;
    today = [flights[0], flights[1], home];
    done = [0, 0, 0];
    paid = [false, false, false];
    return owed;
  }

  void count(Favor what, [int n = 1]) {
    final i = today.indexOf(what);
    if (i < 0 || n <= 0) return;
    done[i] = math.min(what.target, done[i] + n);
  }

  /// Takes everything that is ready, the reward for all three with the last.
  FleetReward? pay() {
    var churu = 0, plans = 0, keys = 0;
    for (var i = 0; i < today.length; i++) {
      if (!ready(i)) continue;
      paid[i] = true;
      churu += each.credits;
      if (complete) {
        plans += all.plans;
        keys += all.gearKeys;
      }
    }
    return churu == 0
        ? null
        : FleetReward(credits: churu, plans: plans, gearKeys: keys);
  }

  Map<String, dynamic> toJson() => {
    'day': day,
    'today': [for (final f in today) f.name],
    'done': done,
    'paid': paid,
  };

  static DayFavors restore(dynamic raw) {
    final book = DayFavors();
    if (raw is! Map || raw['day'] is! String) return book;
    final names = raw['today'], done = raw['done'], paid = raw['paid'];
    if (names is! List || names.length != 3) return book;
    final today = [
      for (final n in names) ...Favor.values.where((f) => f.name == n),
    ];
    if (today.toSet().length != 3) return book;
    book
      ..day = raw['day'] as String
      ..today = today;
    for (var i = 0; i < 3; i++) {
      final d = done is List && i < done.length ? done[i] : 0;
      book.done[i] = d is int ? d.clamp(0, today[i].target) : 0;
      book.paid[i] = paid is List && i < paid.length && paid[i] == true;
    }
    return book;
  }
}

/// Letters from the cats of the houses already guarded: who writes, what
/// they say and what lies in the envelope.
class HouseLetter {
  const HouseLetter(this.stage, this.from, this.line, this.gift);
  final int stage;
  final String from, line;
  final FleetReward gift;
}

const houseLetters = [
  HouseLetter(
    1,
    '담장 위 삼색이',
    '어젯밤 처음으로 푹 잤다냥.\n낮잠까지 잤다냥!',
    FleetReward(credits: 120),
  ),
  HouseLetter(
    4,
    '골목 대장 턱시도',
    '네 덮치기 봤다냥.\n내가 가르친 걸로 해 두자냥.',
    FleetReward(credits: 150, gearKeys: 1),
  ),
  HouseLetter(
    9,
    '빵집 앞 고등어',
    '빵 굽는 냄새가 돌아왔다냥.\n부스러기는 내 거다냥.',
    FleetReward(credits: 200, gearKeys: 1),
  ),
  HouseLetter(
    14,
    '우체통 옆 흰둥이',
    '편지가 안 젖고 오니 참 좋다냥.',
    FleetReward(credits: 200, plans: 5),
  ),
  HouseLetter(
    19,
    '놀이터 치즈 형제',
    '미끄럼틀은 우리가 지킨다냥.\n하늘은 부탁한다냥!',
    FleetReward(credits: 250, gearKeys: 1),
  ),
  HouseLetter(
    29,
    '옥상 할머니 고양이',
    '이 나이에 별을\n다시 볼 줄은 몰랐다냥.',
    FleetReward(credits: 300, plans: 8),
  ),
  HouseLetter(
    39,
    '시장 골목 얼룩이',
    '생선 가게가 문을 열었다냥.\n꼬리는 네 몫이다냥.',
    FleetReward(credits: 300, gearKeys: 2),
  ),
  HouseLetter(
    49,
    '정류장 꼬마 고양이',
    '나도 크면 상자 타고 날 거다냥!',
    FleetReward(credits: 350, plans: 10),
  ),
  HouseLetter(
    59,
    '연못가 회색이',
    '물에 비친 달이 다시 동그랗다냥.',
    FleetReward(credits: 350, gearKeys: 2),
  ),
  HouseLetter(
    74,
    '창고 쥐잡이 부부',
    '새끼가 셋 태어났다냥.\n하나는 네 이름이다냥.',
    FleetReward(credits: 400, plans: 12),
  ),
  HouseLetter(
    99,
    '온 동네 고양이들',
    '이제 우리가\n네 낮잠을 지켜 주겠다냥.',
    FleetReward(credits: 1000, plans: 20, gearKeys: 3),
  ),
];
