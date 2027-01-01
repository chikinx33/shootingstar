import 'dart:math' as math;

import 'content_systems.dart';
import 'fleet_journal.dart';
import '../services/ops.dart';
import 'nine_lives.dart';
import 'part_kit.dart';

/// Rewarded-ad offers (v12.13.0). Every offer is optional and capped per KST
/// day; the base reward never depends on watching.
enum AdOffer { runBonus, supplyBox, life }

const adOfferLimits = {
  AdOffer.runBonus: 3,
  AdOffer.supplyBox: 1,
  AdOffer.life: 3,
};
const adOfferNames = {
  AdOffer.runBonus: '출격 보상 +50%',
  AdOffer.supplyBox: '광고 보급 상자',
  AdOffer.life: '목숨 +1',
};

/// What the ad pass hands over without the video. The supply box holds a box
/// key, and no money may lead to the random box (see [ShopSystems]).
const adPassOffers = {AdOffer.runBonus, AdOffer.life};

/// Store products. Prices always come from the store; none are hard-coded.
enum ShopItem { starter, growthFund, monthly, adPass, supporter }

class ShopProduct {
  const ShopProduct(
    this.id,
    this.title,
    this.summary, {
    this.consumable = false,
  });
  final String id, title, summary;

  /// Consumables can be bought again; one-time items are owned once.
  final bool consumable;
}

const shopProducts = {
  ShopItem.starter: ShopProduct(
    'purr_starter_pack',
    '첫 출격 꾸러미',
    '츄르 1,000 · 영웅 발칸 1 · 한 번만 구매',
  ),
  ShopItem.growthFund: ShopProduct(
    'purr_growth_fund',
    '수호 성장 기금',
    '월드를 지킬 때마다 정해진 희귀 부품 2 · 월드 5·10 영웅 부품',
  ),
  ShopItem.monthly: ShopProduct(
    'purr_monthly_snacks',
    '월간 간식 지원',
    '즉시 희귀 수리 포드 1 · 30일 동안 매일 츄르 300',
    consumable: true,
  ),
  ShopItem.adPass: ShopProduct(
    'purr_ad_pass_30d',
    '광고 패스 30일',
    '출격 보상과 목숨을 영상 없이 바로 받기 · 하루 한도는 그대로',
    consumable: true,
  ),
  ShopItem.supporter: ShopProduct(
    'purr_supporter_frame',
    '후원 외형',
    '로비 기체에 잔광 프레임과 별 배지 · 능력치 변화 없음',
  ),
};

ShopItem? shopItemOf(String productId) {
  for (final e in shopProducts.entries) {
    if (e.value.id == productId) return e.key;
  }
  return null;
}

// Goods for money are named before they are bought. Star dust and box keys
// open the random box, so they are never among them, and churu does not turn
// into them either (docs/GOOGLE_PLAY_MONETIZATION_PLAN.md).
const starterReward = FleetReward(credits: 1000, parts: {'vulcan@3': 1});

/// One for every world kept, the first world first.
const fundRewards = [
  FleetReward(parts: {'fish@2': 2}),
  FleetReward(parts: {'nose:sunshine@2': 2}),
  FleetReward(parts: {'mortar@2': 2}),
  FleetReward(parts: {'armor:night@2': 2}),
  FleetReward(parts: {'fish@3': 1}),
  FleetReward(parts: {'wings:bloom@2': 2}),
  FleetReward(parts: {'engines:night@2': 2}),
  FleetReward(parts: {'shield@2': 2}),
  FleetReward(parts: {'zap@2': 2}),
  FleetReward(parts: {'mortar@3': 1}),
];
const monthlyFirstReward = FleetReward(parts: {'repair@2': 1});
const monthlyDailyReward = FleetReward(credits: 300);
const supplyBoxReward = FleetReward(gearKeys: 1);
const _day = Duration(days: 30);

/// Today's two parts on the counter, for churu: another kind every day, the
/// same for every cat.
enum DayPart {
  fine(1, 70),
  rare(2, 200);

  const DayPart(this.grade, this.price);
  final int grade, price;
  static const daily = 3;

  KitPiece on(String day) {
    final date = DateTime.tryParse('${day}T00:00:00Z');
    final n = (date?.millisecondsSinceEpoch ?? 0) ~/ 86400000;
    const kinds = KitKind.all;
    return KitPiece(kinds[(n * 7 + index * 12) % kinds.length], grade);
  }
}

/// Purchases and ad counters live in the save, so they work without a game
/// account. The store keeps the receipt; the server only confirms it is
/// real. A purchase token is applied once per save.
class ShopLedger {
  String day = '', monthlyDay = '';

  /// Random per-save id sent to the store as the obfuscated account id.
  String binding = '';
  final Map<AdOffer, int> adsToday = {};
  int adPassUntil = 0, monthlyUntil = 0;
  bool starterGranted = false, fundOwned = false, supporterOwned = false;
  Set<int> fundClaims = {};
  List<String> tokens = [];
  List<String> bonusRuns = [];

  // Doubling offers only exist right after the matching claim, in memory.

  int used(AdOffer offer) => adsToday[offer] ?? 0;

  /// The day's limit: the live document may move it (tools/ops.py).
  static int limit(AdOffer offer) =>
      Ops.instance.live.ads[offer.name] ?? adOfferLimits[offer]!;
  int left(AdOffer offer) => math.max(0, limit(offer) - used(offer));
  bool adPassActive(DateTime now) =>
      now.toUtc().millisecondsSinceEpoch < adPassUntil;
  bool monthlyActive(DateTime now) =>
      now.toUtc().millisecondsSinceEpoch < monthlyUntil;
  int daysLeft(int until, DateTime now) => math.max(
    0,
    ((until - now.toUtc().millisecondsSinceEpoch) / 86400000).ceil(),
  );

  bool advance(String today) {
    if (day == today) return false;
    day = today;
    adsToday.clear();
    return true;
  }

  bool owns(ShopItem item) => switch (item) {
    ShopItem.starter => starterGranted,
    ShopItem.growthFund => fundOwned,
    ShopItem.supporter => supporterOwned,
    _ => false,
  };

  Map<String, dynamic> toJson() => {
    'day': day,
    'monthlyDay': monthlyDay,
    'binding': binding,
    'ads': {for (final e in adsToday.entries) e.key.name: e.value},
    'adPassUntil': adPassUntil,
    'monthlyUntil': monthlyUntil,
    'starterGranted': starterGranted,
    'fundOwned': fundOwned,
    'supporterOwned': supporterOwned,
    'fundClaims': fundClaims.toList(),
    'tokens': tokens,
    'bonusRuns': bonusRuns,
  };

  static ShopLedger restore(Object? raw) {
    final l = ShopLedger();
    if (raw is! Map) return l;
    String text(Object? v, int max) => v is String && v.length <= max ? v : '';
    int time(Object? v) =>
        v is num && v.isFinite ? v.toInt().clamp(0, 8640000000000000) : 0;
    l.day = text(raw['day'], 10);
    l.monthlyDay = text(raw['monthlyDay'], 10);
    l.binding = text(raw['binding'], 64);
    final ads = raw['ads'];
    if (ads is Map) {
      for (final offer in AdOffer.values) {
        final v = ads[offer.name];
        if (v is int) l.adsToday[offer] = v.clamp(0, 10);
      }
    }
    l.adPassUntil = time(raw['adPassUntil']);
    l.monthlyUntil = time(raw['monthlyUntil']);
    l.starterGranted = raw['starterGranted'] == true;
    l.fundOwned = raw['fundOwned'] == true;
    l.supporterOwned = raw['supporterOwned'] == true;
    if (raw['fundClaims'] is List) {
      l.fundClaims = (raw['fundClaims'] as List)
          .whereType<int>()
          .where((w) => w >= 0 && w < 10)
          .toSet();
    }
    List<String> strings(Object? v) => v is List
        ? v.whereType<String>().where((s) => s.length <= 100).take(100).toList()
        : [];
    l.tokens = strings(raw['tokens']);
    l.bonusRuns = strings(raw['bonusRuns']).take(20).toList();
    return l;
  }
}

/// Grants for ads and purchases. The ledger decides; this only pays.
mixin ShopSystems on ContentSystems {
  ShopLedger shop = ShopLedger();
  PartKit get kit;
  Set<int> get clearedStages;
  NineLives get lives;
  int get lifeClock;

  @override
  bool refreshContentClock(DateTime now) {
    final changed = super.refreshContentClock(now);
    final reset = shop.advance(dayKey);
    return changed || reset;
  }

  @override
  Map<String, dynamic> contentSnapshot() => {
    ...super.contentSnapshot(),
    'shop': shop.toJson(),
  };

  @override
  void restoreContent(Map<String, dynamic> root) {
    super.restoreContent(root);
    final raw = root['content'];
    shop = ShopLedger.restore(raw is Map ? raw['shop'] : null);
  }

  void _pay(FleetReward r) {
    credits = (credits + r.credits).clamp(0, 9999999);
    blueprints = (blueprints + r.plans).clamp(0, 999999);
    gearKeys = (gearKeys + r.gearKeys).clamp(0, 99999);
    collections.keys = (collections.keys + r.collectionKeys).clamp(0, 99999);
    for (final (piece, n) in r.pieces) {
      for (var i = 0; i < n; i++) {
        kit.give(piece.kind, piece.grade);
      }
    }
    lastLoot = r.summary;
  }

  int dayPartsLeft(DayPart part) =>
      math.max(0, DayPart.daily - (shopCounts[part.name] ?? 0));

  /// Sells [part] as it lies on the counter; past midnight another one does.
  bool buyDayPart(DayPart part) {
    final seen = dayKey;
    refreshContentClock(DateTime.now());
    if (dayKey != seen) {
      contentChanged();
      return false;
    }
    if (credits < part.price || !developerMode && dayPartsLeft(part) <= 0) {
      return false;
    }
    credits -= part.price;
    shopCounts[part.name] = (shopCounts[part.name] ?? 0) + 1;
    _pay(FleetReward(parts: {part.on(dayKey).id: 1}));
    contentChanged();
    return true;
  }

  /// Run bonus is half the run's 츄르, at least 10.
  static int runBonus(int runCredits) => math.max(10, (runCredits + 1) ~/ 2);

  bool canOffer(AdOffer offer, {String? runId, int runCredits = 0}) {
    refreshContentClock(DateTime.now());
    if (shop.left(offer) <= 0) return false;
    return switch (offer) {
      AdOffer.runBonus =>
        runId != null && runCredits > 0 && !shop.bonusRuns.contains(runId),
      AdOffer.supplyBox => true,
      AdOffer.life => lives.count(lifeClock) < NineLives.most,
    };
  }

  /// Pays one watched (or ad-pass) offer. Returns false if it is not open.
  bool grantAdOffer(AdOffer offer, {String? runId, int runCredits = 0}) {
    if (!canOffer(offer, runId: runId, runCredits: runCredits)) return false;
    switch (offer) {
      case AdOffer.runBonus:
        _pay(FleetReward(credits: runBonus(runCredits)));
        shop.bonusRuns = [runId!, ...shop.bonusRuns].take(20).toList();
      case AdOffer.supplyBox:
        _pay(supplyBoxReward);
      case AdOffer.life:
        lives.giveBack(lifeClock);
        lastLoot = '목숨 1';
    }
    shop.adsToday[offer] = shop.used(offer) + 1;
    contentChanged();
    return true;
  }

  bool worldCleared(int world) =>
      List.generate(10, (s) => world * 10 + s).every(clearedStages.contains);

  /// Applies a confirmed Play purchase once per token. Returns true when this
  /// call changed the save (false for a token already applied).
  bool applyPurchase(ShopItem item, String tokenHash, DateTime now) {
    if (shop.tokens.contains(tokenHash)) return false;
    final at = now.toUtc().millisecondsSinceEpoch;
    switch (item) {
      case ShopItem.starter:
        if (!shop.starterGranted) _pay(starterReward);
        shop.starterGranted = true;
      case ShopItem.growthFund:
        shop.fundOwned = true;
        lastLoot = '수호 성장 기금 활성';
      case ShopItem.supporter:
        shop.supporterOwned = true;
        lastLoot = '후원 외형 보유';
      case ShopItem.monthly:
        _pay(monthlyFirstReward);
        shop.monthlyUntil =
            math.max(shop.monthlyUntil, at) + _day.inMilliseconds;
      case ShopItem.adPass:
        shop.adPassUntil = math.max(shop.adPassUntil, at) + _day.inMilliseconds;
        lastLoot = '광고 패스 30일 추가';
    }
    shop.tokens = [tokenHash, ...shop.tokens].take(100).toList();
    contentChanged();
    return true;
  }

  bool get monthlyReady {
    final now = DateTime.now();
    refreshContentClock(now);
    return shop.monthlyActive(now) && shop.monthlyDay != dayKey;
  }

  bool claimMonthly() {
    if (!monthlyReady) return false;
    shop.monthlyDay = dayKey;
    _pay(monthlyDailyReward);
    contentChanged();
    return true;
  }

  bool fundReady(int world) =>
      shop.fundOwned &&
      world >= 0 &&
      world < 10 &&
      !shop.fundClaims.contains(world) &&
      worldCleared(world);

  int get fundAttention => List.generate(10, (w) => w).where(fundReady).length;

  bool claimFund(int world) {
    if (!fundReady(world)) return false;
    shop.fundClaims.add(world);
    _pay(fundRewards[world]);
    contentChanged();
    return true;
  }
}
