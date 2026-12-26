import 'dart:math' as math;

import 'cat_gear.dart';
import 'ship_modules.dart';

/// What the cat keeps between flights (docs/REBUILD_DESIGN.md, 11.1): parts
/// that merge three to one, and eight places on the craft that hold them.
/// A place has the level; whatever part sits there is as good as its grade.
enum KitPlace {
  nose('nose', '기수'),
  armor('armor', '동체 장갑'),
  wings('wings', '날개'),
  engines('engines', '추진기'),
  tip('W1', '날개 끝'),
  under('W2', '날개 밑'),
  tail('W3', '꼬리'),
  core('S1', '보조 장치');

  const KitPlace(this.id, this.title);
  final String id, title;

  bool get gear => index < 4;
  bool get weapon => index >= 4 && index < 7;
  static KitPlace? of(Object? id) =>
      values.where((p) => p.id == id).firstOrNull;
}

/// What a piece of equipment can do from the third grade on; twice as much
/// from the fifth.
enum KitPerk {
  fang('앞발 힘', '덮치기가 아프다'),
  eyes('밤눈', '밤에 멀리 본다'),
  sniff('킁킁', '사료를 더 줍는다'),
  brave('배짱', '하트가 적으면 세진다'),
  fur('두툼한 털', '덜 다친다'),
  purr('골골송', '파도를 치우면 낫는다'),
  light('가벼운 발', '덮치기가 빨리 찬다'),
  hush('숨죽이기', '더 오래 웅크린다'),
  breeze('꽃바람', '사료를 멀리서 끈다'),
  dash('우다다', '덮친 뒤 세진다'),
  sneak('살금살금', '덮친 뒤 안 다친다'),
  again('벌떡', '한 번 다시 일어난다');

  const KitPerk(this.title, this.line);
  final String title, line;
}

const kitGradeNames = ['일반', '고급', '희귀', '영웅', '전설', '신화'];

/// A kind of part. Weapons carry the names of the run's parts (RunKind).
class KitKind {
  const KitKind.gear(this.place, this.set, KitPerk this.perk)
    : partId = null,
      gifts = const [];
  const KitKind.part(
    this.place,
    this.set,
    String this.partId, [
    this.gifts = const [],
  ]) : perk = null;

  final KitPlace place;

  /// The set of a piece of equipment, or the name of a weapon or device.
  final String set;
  final KitPerk? perk;
  final String? partId;

  /// The changes a weapon has of its own, by the name of the RunMod: the
  /// first from the third grade on, the second from the fifth.
  final List<String> gifts;

  String get id => place.gear ? '${place.id}:$set' : set;
  String get name => place.gear
      ? '${catGearSet(set).name} ${place.title}'
      : moduleParts.firstWhere((p) => p.id == partId).name;

  /// Names of its pictures: in the hangar, and on the craft (null: as is).
  String picture({bool small = false}) =>
      '${small ? 'small' : 'big'}-${place.gear ? '${place.id}-$set' : set}';

  static const all = [
    KitKind.gear(KitPlace.nose, 'sunshine', KitPerk.fang),
    KitKind.gear(KitPlace.nose, 'night', KitPerk.eyes),
    KitKind.gear(KitPlace.nose, 'bloom', KitPerk.sniff),
    KitKind.gear(KitPlace.armor, 'sunshine', KitPerk.brave),
    KitKind.gear(KitPlace.armor, 'night', KitPerk.fur),
    KitKind.gear(KitPlace.armor, 'bloom', KitPerk.purr),
    KitKind.gear(KitPlace.wings, 'sunshine', KitPerk.light),
    KitKind.gear(KitPlace.wings, 'night', KitPerk.hush),
    KitKind.gear(KitPlace.wings, 'bloom', KitPerk.breeze),
    KitKind.gear(KitPlace.engines, 'sunshine', KitPerk.dash),
    KitKind.gear(KitPlace.engines, 'night', KitPerk.sneak),
    KitKind.gear(KitPlace.engines, 'bloom', KitPerk.again),
    KitKind.part(KitPlace.tip, 'vulcan', 'gun_vulcan', ['pierce', 'split']),
    KitKind.part(KitPlace.tip, 'laser', 'laser_cat', ['hot', 'more']),
    KitKind.part(KitPlace.tip, 'zap', 'zap_cat', ['bounce', 'more']),
    KitKind.part(KitPlace.under, 'fish', 'missile_hawk', ['more', 'split']),
    KitKind.part(KitPlace.under, 'yarn', 'yarn_cat', ['bounce', 'more']),
    KitKind.part(KitPlace.under, 'ball', 'ball_cat', ['split', 'more']),
    KitKind.part(KitPlace.tail, 'mortar', 'mortar_cat', ['big', 'split']),
    KitKind.part(KitPlace.tail, 'paw', 'paw_cat', ['more', 'hot']),
    KitKind.part(KitPlace.tail, 'crescent', 'crescent_cat', ['big', 'split']),
    KitKind.part(KitPlace.core, 'shield', 'shield'),
    KitKind.part(KitPlace.core, 'repair', 'repair'),
    KitKind.part(KitPlace.core, 'armor', 'armor'),
    KitKind.part(KitPlace.core, 'sensor', 'sensor'),
    KitKind.part(KitPlace.core, 'capacitor', 'capacitor'),
  ];
  static KitKind? of(Object? id) => all.where((k) => k.id == id).firstOrNull;
  static KitKind? ofPart(String partId) =>
      all.where((k) => k.partId == partId).firstOrNull;

  /// The grade an old part of [level] is worth.
  static int gradeOf(int level) => (level ~/ 10).clamp(0, 3);
  static List<KitKind> at(KitPlace place) => [
    for (final k in all)
      if (k.place == place) k,
  ];
}

/// Parts are counted, never told apart: a kind and a grade say it all.
class KitPiece {
  const KitPiece(this.kind, this.grade);
  final KitKind kind;
  final int grade;

  String get id => '${kind.id}@$grade';
  KitPlace get place => kind.place;
  String get gradeName => kitGradeNames[grade];
  KitPiece get next => KitPiece(kind, grade + 1);

  static KitPiece? of(Object? id) {
    if (id is! String) return null;
    final at = id.lastIndexOf('@');
    if (at < 0) return null;
    final kind = KitKind.of(id.substring(0, at));
    final grade = int.tryParse(id.substring(at + 1));
    return kind == null || grade == null || grade < 0 || grade > PartKit.top
        ? null
        : KitPiece(kind, grade);
  }

  @override
  bool operator ==(Object other) => other is KitPiece && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

/// Three went in, [made] came out ([fitted]: right where it sat).
class KitMerge {
  const KitMerge(this.from, this.fitted);
  final KitPiece from;
  final bool fitted;
  KitPiece get made => from.next;
}

class PartKit {
  PartKit();

  /// A new cat flies with one plain part in every place.
  factory PartKit.starter() {
    final kit = PartKit();
    for (final place in KitPlace.values) {
      kit.fitted[place] = KitPiece(KitKind.at(place).first, 0);
    }
    return kit;
  }

  static const top = 5, maxLevel = 30, boxParts = 3, sure = 10;
  static const boxStardust = 12;

  /// The chances of a box, best last (percent).
  static const odds = [70.0, 22.0, 6.5, 1.5];

  final bag = <String, int>{};
  final fitted = <KitPlace, KitPiece>{};
  final levels = <KitPlace, int>{};

  /// Steps climbed on the cat tower, and boxes since the last hero part.
  int tower = 0, dry = 0;

  /// How many parts have ever turned up, for the quests, and the last old
  /// piece of equipment that has been turned into a part.
  int found = 0, seen = 0;

  int level(KitPlace p) => levels[p] ?? 1;
  int count(KitPiece p) => bag[p.id] ?? 0;
  int get owned => fitted.length + bag.values.fold(0, (a, b) => a + b);

  void add(KitPiece p, [int n = 1]) {
    final now = count(p) + n;
    if (now <= 0) {
      bag.remove(p.id);
    } else {
      bag[p.id] = math.min(now, 9999);
    }
  }

  /// A part that turned up.
  KitPiece give(KitKind kind, int grade) {
    final p = KitPiece(kind, grade);
    found++;
    add(p);
    return p;
  }

  /// One of a grade that was promised, of a kind that is likely of use.
  KitPiece gift(math.Random rng, int grade) => give(_kind(rng), grade);

  /// Everything in the box: the best first, then by place.
  List<(KitPiece, int)> pieces([KitPlace? place]) {
    final out = [
      for (final e in bag.entries)
        if (KitPiece.of(e.key) case final p?)
          if (place == null || p.place == place) (p, e.value),
    ];
    int order(KitPiece p) => KitKind.all.indexOf(p.kind);
    out.sort((a, b) {
      final g = b.$1.grade.compareTo(a.$1.grade);
      return g != 0 ? g : order(a.$1).compareTo(order(b.$1));
    });
    return out;
  }

  bool fit(KitPiece p) {
    if (count(p) < 1) return false;
    final was = fitted[p.place];
    if (was == p) return false;
    add(p, -1);
    if (was != null) add(was);
    fitted[p.place] = p;
    return true;
  }

  // ----------------------------------------------------------------- merging
  int _alike(KitPiece p) => count(p) + (fitted[p.place] == p ? 1 : 0);
  bool canMerge(KitPiece p) => p.grade < top && _alike(p) >= 3;

  /// How many merges wait right now.
  int get merges {
    var n = 0;
    for (final id in bag.keys) {
      final p = KitPiece.of(id);
      if (p != null && p.grade < top) n += _alike(p) ~/ 3;
    }
    return n;
  }

  /// The lowest one that waits, so that a row of merges builds up.
  KitPiece? get nextMerge {
    KitPiece? out;
    for (final id in bag.keys) {
      final p = KitPiece.of(id);
      if (p == null || !canMerge(p)) continue;
      if (out == null || p.grade < out.grade) out = p;
    }
    return out;
  }

  KitMerge? merge(KitPiece p) {
    if (!canMerge(p)) return null;
    // the one on the craft goes in first, and what comes out stays there
    final on = fitted[p.place] == p;
    add(p, on ? -2 : -3);
    if (on) {
      fitted[p.place] = p.next;
    } else {
      add(p.next);
    }
    return KitMerge(p, on);
  }

  /// Everything that can be merged, from the lowest grade up.
  List<KitMerge> mergeAll() {
    final done = <KitMerge>[];
    for (var grade = 0; grade < top; grade++) {
      for (final kind in KitKind.all) {
        for (var m = merge(KitPiece(kind, grade)); m != null;) {
          done.add(m);
          m = merge(KitPiece(kind, grade));
        }
      }
    }
    return done;
  }

  // ------------------------------------------------------------------ levels
  /// A place may be raised as far as the houses already looked after allow.
  static int cap(int houses) => math.min(maxLevel, 5 + houses);
  static int price(int level) => 40 + 20 * level;
  static int spent(int level) {
    var sum = 0;
    for (var l = 1; l < level; l++) {
      sum += price(l);
    }
    return sum;
  }

  // ----------------------------------------------------------------- finding
  /// Half of what turns up is a kind that is on the craft right now, so the
  /// next merge is never far away.
  KitKind _kind(math.Random rng) {
    if (rng.nextDouble() < .5 && fitted.isNotEmpty) {
      return fitted.values.elementAt(rng.nextInt(fitted.length)).kind;
    }
    return KitKind.all[rng.nextInt(KitKind.all.length)];
  }

  /// What a won flight brings home: the farther the house, the better.
  KitPiece find(math.Random rng, {int world = 0, bool boss = false}) {
    final roll = rng.nextDouble();
    final hero = .008 + world * .006, rare = .06 + world * .02;
    var grade = roll < hero
        ? 3
        : roll < hero + rare
        ? 2
        : roll < hero + rare + .24
        ? 1
        : 0;
    if (boss) grade = math.max(grade, 1);
    return give(_kind(rng), grade);
  }

  /// Three parts; a hero part is in one of every ten boxes at the latest.
  List<KitPiece> open(math.Random rng) {
    final out = <KitPiece>[];
    dry++;
    for (var i = 0; i < boxParts; i++) {
      var roll = rng.nextDouble() * 100, grade = 0;
      for (var g = odds.length - 1; g > 0; g--) {
        if (roll < odds[g]) {
          grade = g;
          break;
        }
        roll -= odds[g];
      }
      if (i == boxParts - 1 && dry >= sure) grade = 3;
      if (grade == 3) dry = 0;
      out.add(gift(rng, grade));
    }
    return out;
  }

  // ------------------------------------------------------------- what it does
  static const _attack = [.02, .04, .06, .09, .12, .16];
  static const _hull = [.03, .06, .09, .13, .18, .24];
  static const _other = [.05, .1, .15, .21, .28, .36];
  static const _might = [1.0, 1.12, 1.2, 1.3, 1.4, 1.55];

  /// The plain number of a part in its place: a share for equipment, how
  /// many times a plain one for a weapon or a device.
  double value(KitPiece p, [int? at]) {
    final l = (at ?? level(p.place)) - 1, g = p.grade;
    return switch (p.place) {
      KitPlace.nose => _attack[g] + .005 * l,
      KitPlace.armor => _hull[g] + .01 * l,
      KitPlace.wings || KitPlace.engines => _other[g] + .008 * l,
      _ => _might[g] * (1 + .012 * l),
    };
  }

  static String label(KitPlace p) => switch (p) {
    KitPlace.nose => '화력',
    KitPlace.armor => '최대 선체',
    KitPlace.wings => '보석 흡수',
    KitPlace.engines => '피격 무적',
    KitPlace.core => '지원 효율',
    _ => '피해',
  };

  double _share(KitPlace p) => fitted[p] == null ? 0 : value(fitted[p]!);
  double get attack => _share(KitPlace.nose);
  double get hull => _share(KitPlace.armor);
  double get pickup => _share(KitPlace.wings);
  double get guard => math.min(.6, _share(KitPlace.engines));

  /// Perk → 1, or 2 from the fifth grade on.
  Map<KitPerk, int> get perks => {
    for (final p in fitted.values)
      if (p.kind.perk != null && p.grade >= 2)
        p.kind.perk!: p.grade >= 4 ? 2 : 1,
  };

  /// One number for the whole craft.
  int get power {
    var sum = tower * 6;
    for (final p in fitted.values) {
      sum += 20 + p.grade * 30 + level(p.place) * 5;
    }
    return sum;
  }

  /// The parts as the flight knows them.
  Map<String, OwnedModulePart> get mounts => {
    for (final p in fitted.values)
      if (p.kind.partId != null)
        p.place.id: OwnedModulePart(
          'kit-${p.place.id}',
          p.kind.partId!,
          (1 + p.grade * 3 + level(p.place) ~/ 3).clamp(1, 40),
        ),
  };

  // ------------------------------------------------------------------ saving
  Map<String, dynamic> toJson() => {
    'bag': bag,
    'fitted': {for (final e in fitted.entries) e.key.id: e.value.id},
    'levels': {for (final e in levels.entries) e.key.id: e.value},
    'tower': tower,
    'dry': dry,
    'found': found,
    'seen': seen,
  };

  static PartKit? restore(Object? raw) {
    if (raw is! Map) return null;
    int number(Object? v, int low, int high) =>
        v is int ? v.clamp(low, high) : low;
    final kit = PartKit()
      ..tower = number(raw['tower'], 0, 60)
      ..dry = number(raw['dry'], 0, sure)
      ..found = number(raw['found'], 0, 9999999)
      ..seen = number(raw['seen'], 0, 1 << 30);
    if (raw['bag'] case final Map bag) {
      for (final e in bag.entries) {
        final p = KitPiece.of(e.key);
        if (p != null) kit.add(p, number(e.value, 0, 9999));
      }
    }
    if (raw['fitted'] case final Map on) {
      for (final e in on.entries) {
        final place = KitPlace.of(e.key), p = KitPiece.of(e.value);
        if (place != null && p?.place == place) kit.fitted[place] = p!;
      }
    }
    if (raw['levels'] case final Map levels) {
      for (final e in levels.entries) {
        final place = KitPlace.of(e.key);
        if (place != null) kit.levels[place] = number(e.value, 1, maxLevel);
      }
    }
    final plain = PartKit.starter();
    for (final place in KitPlace.values) {
      kit.fitted.putIfAbsent(place, () => plain.fitted[place]!);
    }
    return kit;
  }
}
