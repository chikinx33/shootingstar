import 'package:flutter/foundation.dart';

import 'telemetry_stub.dart'
    if (dart.library.io) 'telemetry_firebase.dart'
    as sink;

/// The few play events Google Analytics gets on phones, next to the game's
/// own records ([Ops]). Without the Firebase project's file, on the web and
/// outside release builds nothing is sent. Never delays or breaks play.
///
/// Firebase drops its own names without a word (`ad_reward`, `ad_click`,
/// `ad_impression`, `in_app_purchase`, `session_start`...), so these are the
/// only ones in use (test/telemetry_test.dart).
abstract final class Telemetry {
  static const names = {
    'flight_start',
    'flight_end',
    'ad_watched',
    'goods_bought',
  };

  /// What a test listens with.
  @visibleForTesting
  static void Function(String name, Map<String, Object> params)? listener;

  static Future<void> start() async {
    try {
      await sink.start();
    } catch (e) {
      debugPrint('telemetry off: $e');
    }
  }

  /// Where the law asks for a choice first (Europe and the like) the records
  /// never go; until this is known they wait.
  static void allow(bool yes) => sink.allow(yes);

  /// [params] hold words and numbers only.
  static void event(String name, [Map<String, Object> params = const {}]) {
    assert(names.contains(name), name);
    listener?.call(name, params);
    sink.event(name, params);
  }
}
