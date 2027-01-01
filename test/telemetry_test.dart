import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/services/telemetry.dart';

/// Firebase keeps these for itself and drops them without a word.
const taken = {
  'ad_activeview', 'ad_click', 'ad_exposure', 'ad_impression', 'ad_query', //
  'ad_reward', 'adunit_exposure', 'app_background', 'app_clear_data',
  'app_exception', 'app_remove', 'app_store_refund',
  'app_store_subscription_cancel', 'app_store_subscription_convert',
  'app_store_subscription_renew', 'app_update', 'app_upgrade',
  'dynamic_link_app_open', 'dynamic_link_app_update',
  'dynamic_link_first_open', 'error', 'firebase_campaign', 'first_open',
  'first_visit', 'in_app_purchase', 'notification_dismiss',
  'notification_foreground', 'notification_open', 'notification_receive',
  'os_update', 'screen_view', 'session_start', 'session_start_with_rollout',
  'user_engagement',
};

void main() {
  test('no event uses a name Firebase keeps for itself', () {
    for (final name in Telemetry.names) {
      expect(taken, isNot(contains(name)));
      expect(name, matches(RegExp(r'^[a-z][a-z0-9_]{0,39}$')));
      expect(name, isNot(matches(RegExp('^(firebase_|google_|ga_)'))));
    }
  });

  test('collection starts off, and the project files stay out of git', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      manifest,
      contains(
        'android:name="firebase_analytics_collection_enabled" '
        'android:value="false"',
      ),
    );
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      matches(
        RegExp(r'FIREBASE_ANALYTICS_COLLECTION_ENABLED</key>\s*<false/>'),
      ),
    );
    final ignored = File('.gitignore').readAsLinesSync();
    expect(
      ignored,
      containsAll([
        '/android/app/google-services.json',
        '/ios/Runner/GoogleService-Info.plist',
      ]),
    );
  });
}
