import 'dart:async';
import 'dart:convert';

enum StorePurchaseStatus { pending, purchased, restored, cancelled, failed }

class StorePurchase {
  const StorePurchase(
    this.productId,
    this.token,
    this.status, {
    this.handle,
    this.binding = '',
    this.key = '',
  });
  final String productId, token;
  final StorePurchaseStatus status;
  final Object? handle;

  /// The obfuscated id the purchase was made with (this save's binding).
  final String binding;

  /// What names the purchase for good. Apple signs a new [token] every time it
  /// hands out the same purchase, so there it is the transaction id.
  final String key;
}

class StoreProduct {
  const StoreProduct(this.id, this.price);
  final String id, price;
}

enum RewardAdOutcome { completed, closed, unavailable, failed }

abstract class CommercePlatform {
  /// Store purchases (Google Play and the App Store).
  bool get supported;

  /// The store's name for our server: 'google' or 'apple'.
  String get store;

  /// Rewarded ads (Android and iOS).
  bool get adsSupported;
  Stream<StorePurchase> get purchases;
  bool get privacyRequired;
  Future<Map<String, StoreProduct>> products(Set<String> ids);
  Future<void> buy(
    StoreProduct product, {
    required bool consumable,
    required String binding,
  });

  /// Hands over every purchase the store still knows. [ask] is the player's own
  /// press: only then may the store show its sign-in.
  Future<void> restore({bool ask = false});

  /// Finishes a confirmed purchase: consumables are consumed so they can be
  /// bought again, one-time items are acknowledged.
  Future<void> complete(StorePurchase purchase, {required bool consume});
  Future<bool> prepareAds();

  /// Whether play statistics may go without asking first, learnt without
  /// showing anything; null when it could not be learnt.
  Future<bool?> statsAllowed();
  Future<void> privacyOptions();
  Future<RewardAdOutcome> rewardAd(String unitId);
  void dispose();
}

/// The lasting name of an App Store purchase, from the transaction's own JSON.
/// Restoring gives a new id but keeps the original one.
String appleKey(String json, String id) {
  try {
    final value = jsonDecode(json);
    if (value is Map && value['originalTransactionId'] != null) {
      return 'apple:${value['originalTransactionId']}';
    }
  } on FormatException {
    // The plain id below still names it.
  }
  return id.isEmpty ? '' : 'apple:$id';
}

/// StoreKit takes the buyer's tag only as a UUID; ours is 32 hex digits.
String? uuidOf(String binding) => RegExp(r'^[0-9a-f]{32}$').hasMatch(binding)
    ? [
        binding.substring(0, 8),
        binding.substring(8, 12),
        binding.substring(12, 16),
        binding.substring(16, 20),
        binding.substring(20),
      ].join('-')
    : null;
