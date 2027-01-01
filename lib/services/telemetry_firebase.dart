import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

bool _on = false;

/// Whether the records may go; null: not known yet, and they wait in [_held].
bool? _allowed;
final _held = <(String, Map<String, Object>)>[];

/// Works only with the project's own file built in, which stays out of git:
/// `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`.
/// Without it this throws and nothing is ever sent.
Future<void> start() async {
  if (!kReleaseMode || !(Platform.isAndroid || Platform.isIOS)) return;
  await Firebase.initializeApp();
  _on = true;
  if (_allowed case final yes?) allow(yes);
}

/// The platforms start with collection off (AndroidManifest.xml, Info.plist);
/// only this turns it on.
void allow(bool yes) {
  _allowed = yes;
  if (!_on) return;
  final waiting = [..._held];
  _held.clear();
  unawaited(
    () async {
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(yes);
      if (!yes) return;
      for (final (name, params) in waiting) {
        event(name, params);
      }
    }().catchError((Object _) {}),
  );
}

void event(String name, Map<String, Object> params) {
  if (!_on) return;
  if (_allowed == null && _held.length < 50) _held.add((name, params));
  if (_allowed != true) return;
  unawaited(
    FirebaseAnalytics.instance
        .logEvent(name: name, parameters: params.isEmpty ? null : params)
        .catchError((Object _) {}),
  );
}
