import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_version.dart';

/// Asks each store itself whether it has a newer version, so nothing has to
/// be announced by hand (docs/STORE_RELEASE_CHECKLIST.md, '업데이트 알림'):
/// Google Play in-app updates, Apple's public lookup, and for the web the
/// deployed version.json.
class UpdateService {
  static const package = 'com.raviok.purrtectors';
  static const privacyUrl = 'https://purrtectors.chikinx1.workers.dev/privacy';

  AppUpdateInfo? _play;
  String? _applePage;

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get _ios =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<bool> available() async {
    try {
      if (kIsWeb) {
        final here = Uri.base.resolve(
          'version.json?at=${DateTime.now().millisecondsSinceEpoch}',
        );
        final r = await http.get(here).timeout(const Duration(seconds: 8));
        if (r.statusCode != 200) return false;
        return newerBuild((jsonDecode(r.body) as Map)['build_number']);
      }
      if (_android) {
        final info = _play = await InAppUpdate.checkForUpdate();
        return info.updateAvailability == UpdateAvailability.updateAvailable ||
            info.updateAvailability ==
                UpdateAvailability.developerTriggeredUpdateInProgress;
      }
      if (_ios) {
        final r = await http
            .get(Uri.parse('https://itunes.apple.com/lookup?bundleId=$package'))
            .timeout(const Duration(seconds: 8));
        final results = (jsonDecode(r.body) as Map)['results'];
        if (results is! List || results.isEmpty) return false;
        final app = results.first as Map;
        _applePage = app['trackViewUrl'] as String?;
        return newerVersion('${app['version']}', AppVersion.name);
      }
    } catch (_) {
      // Not installed from a store, or offline: nothing to announce.
    }
    return false;
  }

  @visibleForTesting
  static bool newerBuild(Object? build) =>
      (int.tryParse('$build') ?? 0) > int.parse(AppVersion.build);

  /// By numbers, every place of them however many there are: 15.9.0 is older
  /// than 15.10.0, and 15.20.2 than 15.20.2.1. What follows a + is the build.
  @visibleForTesting
  static bool newerVersion(String store, String here) {
    List<int> parts(String v) => [
      for (final n in RegExp(r'\d+').allMatches(v.split('+').first))
        int.parse(n[0]!),
    ];
    final a = parts(store), b = parts(here);
    for (var i = 0; i < a.length || i < b.length; i++) {
      final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  Future<void> update() async {
    if (kIsWeb) {
      // another address, or the browser would keep the page it has
      await launchUrl(
        Uri.base.replace(
          queryParameters: {'v': '${DateTime.now().millisecondsSinceEpoch}'},
        ),
        webOnlyWindowName: '_self',
      );
      return;
    }
    if (_play?.immediateUpdateAllowed == true) {
      try {
        final result = await InAppUpdate.performImmediateUpdate();
        if (result != AppUpdateResult.inAppUpdateFailed) return;
      } catch (_) {}
    }
    if (_ios) {
      final page = _applePage;
      if (page != null) await open(page);
      return;
    }
    if (!await open('market://details?id=$package')) {
      await open('https://play.google.com/store/apps/details?id=$package');
    }
  }

  static Future<bool> open(String url) async {
    try {
      return await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
