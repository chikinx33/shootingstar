import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cryptography/cryptography.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_version.dart';
import '../data/cloud_sync.dart';
import '../data/profile.dart';
import '../data/shop_ledger.dart';
import 'commerce_config.dart';
import 'ops.dart';
import 'telemetry.dart';
import 'commerce_platform.dart';
import 'commerce_platform_stub.dart'
    if (dart.library.io) 'commerce_platform_android.dart';

/// Rewarded ads and store products without a game account (v12.13.0).
/// Ads pay locally after a completed view; purchases pay only after the
/// server confirms the store receipt, and each receipt pays once per save.
class CommerceController extends ChangeNotifier with WidgetsBindingObserver {
  CommerceController(this.profile, this.online, {CommercePlatform? platform})
    : platform = platform ?? createCommercePlatform() {
    profile.commerce = this;
  }
  final Profile profile;
  final CloudSync online;
  final CommercePlatform platform;
  StreamSubscription<StorePurchase>? _purchases;
  SharedPreferences? _prefs;
  bool _disposed = false, _restoring = false;
  bool busy = false, cosmeticSelected = false;
  Map<String, StoreProduct> products = {};
  String status = '';

  ShopLedger get _shop => profile.shop;
  bool get billingReady => platform.supported && products.isNotEmpty;

  /// Whether [item] belongs on the shop's counter: something the store sells
  /// right now, or something bought before that still gives.
  bool onCounter(ShopItem item) =>
      platform.supported &&
      (product(item) != null ||
          _shop.owns(item) ||
          item == ShopItem.monthly && _shop.monthlyActive(DateTime.now()) ||
          item == ShopItem.adPass && adPassActive);
  bool get adsConfigured =>
      platform.adsSupported && CommerceConfig.rewardedUnit.isNotEmpty;
  bool get privacyRequired => platform.adsSupported && platform.privacyRequired;
  bool get adPassActive => _shop.adPassActive(DateTime.now());

  /// Whether [offer] is handed over without its video.
  bool skipsAd(AdOffer offer) => adPassActive && adPassOffers.contains(offer);
  bool get cosmeticActive => _shop.supporterOwned && cosmeticSelected;

  /// Whether the offer button can be pressed right now.
  bool canWatch(AdOffer offer, {String? runId, int runCredits = 0}) =>
      !busy &&
      !profile.developerMode &&
      (skipsAd(offer) || adsConfigured) &&
      profile.canOffer(offer, runId: runId, runCredits: runCredits);

  /// Whether the offer is worth showing at all (greyed out when not ready).
  bool offerVisible(AdOffer offer) =>
      !profile.developerMode && (skipsAd(offer) || platform.adsSupported);

  StoreProduct? product(ShopItem item) => products[shopProducts[item]!.id];
  bool canBuy(ShopItem item) =>
      !busy &&
      !profile.developerMode &&
      product(item) != null &&
      !_shop.owns(item);

  Future<void> initialize() async {
    if (profile.developerMode) return;
    _prefs = await SharedPreferences.getInstance();
    cosmeticSelected = _prefs?.getBool('commerce.cosmetic') ?? false;
    if (_shop.binding.isEmpty) {
      final r = math.Random.secure();
      _shop.binding = List.generate(
        16,
        (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      profile.contentChanged();
    }
    _purchases = platform.purchases.listen(_purchase);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_learnStats());
    unawaited(refresh());
  }

  Future<void> _learnStats() async {
    try {
      final free = await platform.statsAllowed();
      if (free != null) Telemetry.allow(free);
    } catch (_) {
      // Not known this time: nothing goes.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    if (_disposed || !(platform.supported || platform.adsSupported)) return;
    try {
      if (platform.supported) {
        // Our server is the switch: while it can not confirm a receipt,
        // nothing is sold.
        final open = await online.api.post('shop/state', {
          'build': int.parse(AppVersion.build),
        });
        final selling = open[platform.store] == true;
        products = selling
            ? await platform.products({
                for (final p in shopProducts.values) p.id,
              })
            : {};
        // Goods taken off the counter still go to whoever paid for them.
        if (selling) await restore(quiet: true);
      }
      // The consent form (EEA/UK) appears once in the lobby, not mid-offer,
      // and never before the first flight.
      if (adsConfigured && !online.inBattle && profile.runs > 0) {
        unawaited(platform.prepareAds());
      }
    } catch (_) {
      // Offline for a moment: what was on the counter stays there.
    }
    _notify();
  }

  Future<void> restore({bool quiet = false}) async {
    if (_restoring || !platform.supported) return;
    _restoring = true;
    try {
      await platform.restore(ask: !quiet);
      if (!quiet) status = '구매 내역을 확인했습니다.';
    } catch (_) {
      if (!quiet) status = '구매 내역을 확인하지 못했습니다. 잠시 후 다시 시도하세요.';
    } finally {
      _restoring = false;
      _notify();
    }
  }

  /// Shows a rewarded ad (or skips it with the ad pass) and pays [offer].
  Future<bool> watch(AdOffer offer, {String? runId, int runCredits = 0}) async {
    if (!canWatch(offer, runId: runId, runCredits: runCredits)) return false;
    busy = true;
    _notify();
    final skipped = skipsAd(offer);
    try {
      if (!skipped) {
        if (!await platform.prepareAds()) {
          Ops.instance.event('ad_result', value: -1, label: offer.name);
          status = '지금은 광고를 볼 수 없습니다. 기본 보상은 그대로입니다.';
          return false;
        }
        final result = await platform.rewardAd(CommerceConfig.rewardedUnit);
        if (result != RewardAdOutcome.completed) {
          Ops.instance.event(
            'ad_result',
            value: result == RewardAdOutcome.closed ? 0 : -1,
            label: offer.name,
          );
          status = result == RewardAdOutcome.closed
              ? '광고를 끝까지 보지 않아 추가 보상이 없습니다.'
              : '지금 볼 수 있는 광고가 없습니다. 기본 보상은 그대로입니다.';
          return false;
        }
      }
      final ok = profile.grantAdOffer(
        offer,
        runId: runId,
        runCredits: runCredits,
      );
      if (ok) Ops.instance.event('ad_result', value: 1, label: offer.name);
      if (ok && !skipped) Telemetry.event('ad_watched', {'place': offer.name});
      status = ok ? '추가 보상 지급 · ${profile.lastLoot}' : '이미 받은 보상입니다.';
      return ok;
    } catch (_) {
      status = '광고를 마치지 못했습니다. 기본 보상은 그대로입니다.';
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> buy(ShopItem item) async {
    if (!canBuy(item) || online.inBattle) return;
    busy = true;
    status = '결제 화면을 여는 중';
    Ops.instance.event('buy_try', label: item.name);
    _notify();
    try {
      await platform.buy(
        product(item)!,
        consumable: shopProducts[item]!.consumable,
        binding: _shop.binding,
      );
    } catch (_) {
      busy = false;
      status = '구매를 시작하지 못했습니다. 잠시 후 다시 시도하세요.';
      // The App Store refuses a second purchase while the first one is still
      // open: hand that one over instead.
      unawaited(restore(quiet: true));
    }
    _notify();
  }

  static Future<String> _hash(String token) async {
    final digest = await Sha256().hash(utf8.encode(token));
    return digest.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .substring(0, 40);
  }

  Future<void> _purchase(StorePurchase purchase) async {
    if (_disposed || profile.developerMode) return;
    switch (purchase.status) {
      case StorePurchaseStatus.pending:
        busy = false;
        status = '결제 승인 대기 · 승인되면 자동으로 지급됩니다.';
        _notify();
        return;
      case StorePurchaseStatus.cancelled:
      case StorePurchaseStatus.failed:
        busy = false;
        Ops.instance.event(
          'buy_result',
          value: purchase.status == StorePurchaseStatus.cancelled ? 0 : -1,
          label: shopItemOf(purchase.productId)?.name ?? '',
        );
        status = purchase.status == StorePurchaseStatus.cancelled
            ? '구매를 취소했습니다.'
            : '구매를 마치지 못했습니다. 결제되었다면 다음 실행 때 자동으로 지급됩니다.';
        _notify();
        return;
      case StorePurchaseStatus.purchased:
      case StorePurchaseStatus.restored:
        break;
    }
    final item = shopItemOf(purchase.productId);
    if (item == null || purchase.token.isEmpty) return;
    final consumable = shopProducts[item]!.consumable;
    try {
      final hash = await _hash(
        purchase.key.isEmpty ? purchase.token : purchase.key,
      );
      final applied = profile.shop.tokens.contains(hash);
      if (!applied) {
        final value = await online.api.post('shop/verify', {
          'productId': purchase.productId,
          'token': purchase.token,
          'store': platform.store,
        });
        if (value['state'] != 'purchased') {
          status = value['state'] == 'pending'
              ? '결제 승인 대기 · 승인되면 자동으로 지급됩니다.'
              : '확인되지 않은 구매입니다. 지급하지 않았습니다.';
          return;
        }
        // Two copies of one purchase may arrive together; only one pays.
        if (profile.applyPurchase(item, hash, DateTime.now())) {
          Ops.instance.event('buy_result', value: 1, label: item.name);
          Telemetry.event('goods_bought', {'item': item.name});
        }
      }
      // A redelivered token may only be in memory after a failed write.
      await profile.save();
      if (profile.saveError != null) {
        status = '구매 보상을 저장하지 못했습니다. 다음 실행 때 다시 지급합니다.';
        return;
      }
      status = '${shopProducts[item]!.title} 지급 완료';
      await platform.complete(purchase, consume: consumable);
    } catch (_) {
      status = '구매 확인을 마치지 못했습니다. 다음 실행 때 다시 확인합니다.';
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> selectCosmetic(bool value) async {
    if (!_shop.supporterOwned || profile.developerMode) return;
    cosmeticSelected = value;
    await _prefs?.setBool('commerce.cosmetic', value);
    _notify();
  }

  Future<void> showPrivacy() async {
    try {
      await platform.privacyOptions();
    } catch (_) {
      status = '광고 개인정보 선택을 열지 못했습니다.';
    }
    _notify();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) unawaited(refresh());
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _purchases?.cancel();
    platform.dispose();
    super.dispose();
  }
}
