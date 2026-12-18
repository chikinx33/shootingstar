import 'package:flutter/foundation.dart';

/// Public store/ad identifiers. AdMob IDs are not secrets; the AdMob app IDs
/// themselves are set in android/gradle.properties (admobAppId) and
/// ios/Flutter/Release.xcconfig (SS_ADMOB_APP_ID).
class CommerceConfig {
  /// AdMob app "Purrtectors: Cat Sky Squad" (Android), rewarded_bonus.
  static const releaseRewardedUnit = 'ca-app-pub-1789414876927818/3867676865';

  /// AdMob iOS app, rewarded unit.
  static const releaseRewardedUnitIos =
      'ca-app-pub-1789414876927818/1088672497';

  /// Google's published test units; debug builds only.
  static const _testRewardedUnit = 'ca-app-pub-3940256099942544/5224354917';
  static const _testRewardedUnitIos = 'ca-app-pub-3940256099942544/1712485313';

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  static String get rewardedUnit => kReleaseMode
      ? (_ios ? releaseRewardedUnitIos : releaseRewardedUnit)
      : (_ios ? _testRewardedUnitIos : _testRewardedUnit);
}
