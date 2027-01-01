import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import 'commerce_config.dart';
import 'commerce_platform.dart';
import 'tracking.dart';

CommercePlatform createCommercePlatform() => _StoreCommerce();

/// Google Play on Android, StoreKit 2 on the iPhone.
class _StoreCommerce implements CommercePlatform {
  final _events = StreamController<StorePurchase>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final _details = <String, ProductDetails>{};
  bool _adsReady = false, _privacyRequired = false;
  bool _consentChecked = false;
  Future<bool>? _consentRequest;
  Future<void>? _consentUpdate;
  @override
  bool get supported => Platform.isAndroid || Platform.isIOS;
  @override
  String get store => Platform.isIOS ? 'apple' : 'google';
  @override
  bool get adsSupported => Platform.isAndroid || Platform.isIOS;
  @override
  bool get privacyRequired => _privacyRequired;
  @override
  Stream<StorePurchase> get purchases => _events.stream;

  void _listen() {
    if (!supported || _subscription != null) return;
    _subscription = InAppPurchase.instance.purchaseStream.listen(
      (updates) {
        for (final purchase in updates) {
          _events.add(
            StorePurchase(
              purchase.productID,
              purchase.verificationData.serverVerificationData,
              switch (purchase.status) {
                PurchaseStatus.pending => StorePurchaseStatus.pending,
                PurchaseStatus.purchased => StorePurchaseStatus.purchased,
                PurchaseStatus.restored => StorePurchaseStatus.restored,
                PurchaseStatus.canceled => StorePurchaseStatus.cancelled,
                PurchaseStatus.error => StorePurchaseStatus.failed,
              },
              handle: purchase,
              binding: purchase is GooglePlayPurchaseDetails
                  ? purchase.billingClientPurchase.obfuscatedAccountId ?? ''
                  : '',
              key: Platform.isIOS
                  ? appleKey(
                      purchase.verificationData.localVerificationData,
                      purchase.purchaseID ?? '',
                    )
                  : '',
            ),
          );
        }
      },
      onError: (Object _) {
        _events.add(const StorePurchase('', '', StorePurchaseStatus.failed));
      },
    );
  }

  @override
  Future<Map<String, StoreProduct>> products(Set<String> ids) async {
    if (!supported) return {};
    _listen();
    if (!await InAppPurchase.instance.isAvailable()) return {};
    final response = await InAppPurchase.instance.queryProductDetails(ids);
    if (response.error != null) return {};
    final found = <String, StoreProduct>{};
    for (final d in response.productDetails) {
      if (!ids.contains(d.id)) continue;
      _details[d.id] = d;
      found[d.id] = StoreProduct(d.id, d.price);
    }
    return found;
  }

  @override
  Future<void> buy(
    StoreProduct product, {
    required bool consumable,
    required String binding,
  }) async {
    final details = _details[product.id];
    if (!supported || details == null) {
      throw StateError('상품을 다시 확인하세요.');
    }
    final param = PurchaseParam(
      productDetails: details,
      applicationUserName: binding,
    );
    if (Platform.isIOS) {
      // The App Store keeps the purchase open until complete() finishes it.
      final started = await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: details,
          applicationUserName: uuidOf(binding),
        ),
      );
      if (!started) throw StateError('구매 화면을 열지 못했습니다.');
      return;
    }
    // Consumables are consumed only after the save has the reward.
    final started = consumable
        ? await InAppPurchase.instance.buyConsumable(
            purchaseParam: param,
            autoConsume: false,
          )
        : await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    if (!started) throw StateError('구매 화면을 열지 못했습니다.');
  }

  @override
  Future<void> restore({bool ask = false}) async {
    if (!supported) return;
    _listen();
    if (Platform.isIOS) {
      if (ask) await AppStore().sync();
      // Paid for, but not finished here: 30-day goods are only in this list.
      for (final t in await SK2Transaction.unfinishedTransactions()) {
        _events.add(
          StorePurchase(
            t.productId,
            t.receiptData ?? '',
            StorePurchaseStatus.purchased,
            handle: t.id,
            key: 'apple:${t.originalId}',
          ),
        );
      }
    }
    await InAppPurchase.instance.restorePurchases();
  }

  @override
  Future<void> complete(StorePurchase purchase, {required bool consume}) async {
    final handle = purchase.handle;
    if (Platform.isIOS) {
      final id = int.tryParse(
        handle is PurchaseDetails ? handle.purchaseID ?? '' : '$handle',
      );
      if (id != null) await SK2Transaction.finish(id);
      return;
    }
    if (handle is! PurchaseDetails) return;
    if (consume) {
      await InAppPurchase.instance
          .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
          .consumePurchase(handle);
    } else if (handle.pendingCompletePurchase) {
      await InAppPurchase.instance.completePurchase(handle);
    }
  }

  @override
  Future<bool> prepareAds() async {
    if (_consentChecked) return ConsentInformation.instance.canRequestAds();
    return _consentRequest ??= _prepareAds().whenComplete(
      () => _consentRequest = null,
    );
  }

  Future<bool> _prepareAds() async {
    if (!adsSupported) return false;
    // Without an app ID in the manifest the SDK stays uninitialized. On iOS
    // Info.plist always carries GADApplicationIdentifier (xcconfig).
    if (Platform.isAndroid) {
      final configured = await const MethodChannel(
        'shootingstar/commerce_config',
      ).invokeMethod<String>('admobAppId');
      if (configured == null || configured.isEmpty) return false;
    }
    // One question to the consent service at a time.
    await _consentUpdate;
    final consent = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((error) {
            if (!consent.isCompleted) consent.complete(error == null);
          });
        } catch (_) {
          if (!consent.isCompleted) consent.complete(false);
        }
      },
      (_) {
        if (!consent.isCompleted) consent.complete(false);
      },
    );
    final answered = await consent.future.timeout(
      const Duration(seconds: 90),
      onTimeout: () => false,
    );
    // iPhone only, and also when Google's consent step failed.
    await askTracking();
    if (!answered) return false;
    _privacyRequired =
        await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    if (!await ConsentInformation.instance.canRequestAds()) return false;
    if (!_adsReady) {
      await MobileAds.instance.initialize();
      _adsReady = true;
    }
    _consentChecked = true;
    _unit = CommerceConfig.rewardedUnit;
    unawaited(_load());
    return true;
  }

  @override
  Future<bool?> statsAllowed() async {
    if (!adsSupported) return null;
    final done = Completer<void>();
    _consentUpdate = done.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () {},
    );
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      finish,
      (_) => finish(),
    );
    await _consentUpdate;
    // Offline, the answer of an earlier day still stands.
    final status = await ConsentInformation.instance.getConsentStatus();
    return status == ConsentStatus.unknown
        ? null
        : status == ConsentStatus.notRequired;
  }

  @override
  Future<void> privacyOptions() async {
    final done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((error) {
      if (error == null) {
        done.complete();
      } else {
        done.completeError(StateError('광고 개인정보 선택을 열지 못했습니다.'));
      }
    });
    await done.future;
  }

  @override
  Future<RewardAdOutcome> rewardAd(String unitId) async {
    if (!_adsReady || !await ConsentInformation.instance.canRequestAds()) {
      return RewardAdOutcome.unavailable;
    }
    _unit = unitId;
    var ad = _take();
    if (ad == null) {
      await (_loading ?? _load()).timeout(wait, onTimeout: () {});
      ad = _take();
    }
    if (ad == null) return RewardAdOutcome.unavailable;
    final dismissed = Completer<RewardAdOutcome>();
    var earned = false;
    try {
      ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
        onAdDismissedFullScreenContent: (_) {
          if (!dismissed.isCompleted) {
            dismissed.complete(
              earned ? RewardAdOutcome.completed : RewardAdOutcome.closed,
            );
          }
        },
        onAdFailedToShowFullScreenContent: (_, _) {
          if (!dismissed.isCompleted) {
            dismissed.complete(RewardAdOutcome.failed);
          }
        },
      );
      await ad.show(
        onUserEarnedReward: (_, _) {
          earned = true;
        },
      );
      return await dismissed.future.timeout(
        const Duration(minutes: 10),
        onTimeout: () => RewardAdOutcome.failed,
      );
    } finally {
      await ad.dispose();
      unawaited(_load()); // the next one waits ready
    }
  }

  // One ad is kept loaded, so a press shows it at once. The SDK drops ads
  // after an hour; ours go a little earlier. A failed load is asked again at
  // growing intervals.
  static const wait = Duration(seconds: 15), _age = Duration(minutes: 55);
  static const _again = [5, 15, 60, 300];
  String _unit = '';
  RewardedAd? _ad;
  DateTime? _adAt;
  Future<void>? _loading;
  Timer? _retry;
  int _failed = 0;

  RewardedAd? _take() {
    final ad = _ad, at = _adAt;
    _ad = null;
    if (ad == null || DateTime.now().difference(at!) < _age) return ad;
    ad.dispose();
    return null;
  }

  Future<void> _load() => _loading ??= () async {
    final done = Completer<void>();
    try {
      _retry?.cancel();
      if (_ad != null ||
          _unit.isEmpty ||
          !await ConsentInformation.instance.canRequestAds()) {
        return;
      }
      await RewardedAd.load(
        adUnitId: _unit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _failed = 0;
            _ad = ad;
            _adAt = DateTime.now();
            if (!done.isCompleted) done.complete();
          },
          onAdFailedToLoad: (_) {
            final rest = _again[_failed.clamp(0, _again.length - 1)];
            _failed++;
            _retry = Timer(Duration(seconds: rest), _load);
            if (!done.isCompleted) done.complete();
          },
        ),
      );
      await done.future.timeout(const Duration(seconds: 60), onTimeout: () {});
    } catch (_) {
      // The next press or the timer asks again.
    }
  }().whenComplete(() => _loading = null);

  @override
  void dispose() {
    _subscription?.cancel();
    _retry?.cancel();
    _ad?.dispose();
    _events.close();
  }
}
