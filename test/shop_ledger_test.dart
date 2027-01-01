import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/data/shop_ledger.dart';

void main() {
  Future<Profile> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return Profile.load();
  }

  test('run bonus pays half the run once per run, three a day', () async {
    final p = await fresh();
    expect(ShopSystems.runBonus(257), 129);
    expect(ShopSystems.runBonus(5), 10);
    final start = p.credits;
    expect(
      p.grantAdOffer(AdOffer.runBonus, runId: 'a', runCredits: 200),
      isTrue,
    );
    expect(p.credits, start + 100);
    expect(p.canOffer(AdOffer.runBonus, runId: 'a', runCredits: 200), isFalse);
    expect(
      p.grantAdOffer(AdOffer.runBonus, runId: 'b', runCredits: 200),
      isTrue,
    );
    expect(
      p.grantAdOffer(AdOffer.runBonus, runId: 'c', runCredits: 200),
      isTrue,
    );
    expect(p.shop.left(AdOffer.runBonus), 0);
    expect(
      p.grantAdOffer(AdOffer.runBonus, runId: 'd', runCredits: 200),
      isFalse,
    );
    // a zero-reward run never offers
    expect(p.canOffer(AdOffer.runBonus, runId: 'e'), isFalse);
  });

  test(
    'purchases apply once per token and survive a save round trip',
    () async {
      final p = await fresh();
      final now = DateTime.utc(2026, 10, 26);
      final credits = p.credits;
      expect(p.applyPurchase(ShopItem.starter, 'tok1', now), isTrue);
      expect(p.applyPurchase(ShopItem.starter, 'tok1', now), isFalse);
      expect(p.credits, credits + 1000);
      expect(p.kit.bag['vulcan@3'], 1);
      // a restored one-time item on another token pays its goods only once
      expect(p.applyPurchase(ShopItem.starter, 'tok2', now), isTrue);
      expect(p.credits, credits + 1000);
      expect(p.kit.bag['vulcan@3'], 1);

      expect(p.applyPurchase(ShopItem.adPass, 'pass1', now), isTrue);
      expect(p.applyPurchase(ShopItem.adPass, 'pass2', now), isTrue);
      expect(p.shop.daysLeft(p.shop.adPassUntil, now), 60);
      expect(p.applyPurchase(ShopItem.supporter, 'frame', now), isTrue);

      final copy = Profile.presentationCopy(p);
      final restored = ShopLedger.restore(
        jsonDecode(jsonEncode(p.shop.toJson())),
      );
      expect(restored.starterGranted, isTrue);
      expect(restored.supporterOwned, isTrue);
      expect(restored.adPassUntil, p.shop.adPassUntil);
      expect(restored.tokens, containsAll(['tok1', 'tok2', 'pass1', 'frame']));
      expect(copy, isNotNull);
    },
  );

  test(
    'monthly pays daily while active; the fund pays per world kept',
    () async {
      final p = await fresh();
      expect(p.claimMonthly(), isFalse);
      p.applyPurchase(ShopItem.monthly, 'm1', DateTime.now());
      expect(p.kit.bag['repair@2'], 1);
      final credits = p.credits;
      expect(p.claimMonthly(), isTrue);
      expect(p.credits, credits + 300);
      expect(p.claimMonthly(), isFalse, reason: 'once a day');

      p.applyPurchase(ShopItem.growthFund, 'f1', DateTime.now());
      expect(p.fundAttention, 0);
      p.clearedStages.addAll(List.generate(10, (s) => 40 + s));
      expect(p.fundReady(4), isTrue);
      final gear = p.kit.owned;
      expect(p.claimFund(4), isTrue);
      expect(p.kit.owned, gear + 1);
      expect(p.kit.bag['fish@3'], 1);
      expect(p.claimFund(4), isFalse);
      p.clearedStages.addAll(List.generate(10, (s) => s));
      expect(p.claimFund(0), isTrue);
      expect(p.kit.bag['fish@2'], 2);
    },
  );

  // Brazil, Australia and PEGI rate games by this; the answers in the
  // stores' forms say "no paid random items".
  test('no money leads to the random box', () async {
    for (final gift in [
      starterReward,
      monthlyFirstReward,
      monthlyDailyReward,
      ...fundRewards,
    ]) {
      expect(gift.plans + gift.gearKeys + gift.collectionKeys, 0);
      for (final id in gift.parts.keys) {
        expect(KitPiece.of(id), isNotNull, reason: id);
      }
    }
    expect(fundRewards, hasLength(10));
    expect(adPassOffers, isNot(contains(AdOffer.supplyBox)));

    final p = await fresh();
    p.credits = 9999999;
    final dust = p.blueprints, keys = p.gearKeys;
    for (final item in ShopItem.values) {
      p.applyPurchase(item, item.name, DateTime.now());
    }
    p.clearedStages.addAll(List.generate(100, (s) => s));
    p.claimMonthly();
    for (var w = 0; w < 10; w++) {
      expect(p.claimFund(w), isTrue);
    }
    for (final part in DayPart.values) {
      expect(p.buyDayPart(part), isTrue);
    }
    expect((p.blueprints, p.gearKeys), (dust, keys));
  });

  test("today's parts change with the day and sell three a day", () async {
    final seen = {for (final part in DayPart.values) part: <String>{}};
    for (var d = 1; d <= KitKind.all.length; d++) {
      final day = '2027-01-${'$d'.padLeft(2, '0')}';
      final fine = DayPart.fine.on(day), rare = DayPart.rare.on(day);
      expect((fine.grade, rare.grade), (1, 2));
      expect(fine.place, isNot(rare.place));
      expect(DayPart.rare.on(day), rare);
      seen[DayPart.fine]!.add(fine.kind.id);
      seen[DayPart.rare]!.add(rare.kind.id);
    }
    for (final kinds in seen.values) {
      expect(kinds, hasLength(KitKind.all.length));
    }

    final p = await fresh();
    p.refreshContentClock(DateTime.now());
    p.credits = 199;
    expect(p.buyDayPart(DayPart.rare), isFalse, reason: 'too dear');
    p.credits = 1000;
    final piece = DayPart.rare.on(p.dayKey);
    for (var i = 1; i <= 3; i++) {
      expect(p.buyDayPart(DayPart.rare), isTrue);
      expect(p.kit.count(piece), i);
    }
    expect(p.credits, 400);
    expect(p.buyDayPart(DayPart.rare), isFalse, reason: 'three a day');
    expect(p.dayPartsLeft(DayPart.fine), 3);

    // past midnight the counter shows another part: nothing is sold unseen
    p.dayKey = '2026-12-30';
    expect(p.buyDayPart(DayPart.fine), isFalse);
    expect(p.credits, 400);
  });
}
