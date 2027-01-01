import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Apple's question about tracking, once, before the first ad is asked for.
/// Google's consent step may have asked already; iOS then answers at once.
/// Whatever the answer, the game, the ads and the rewards stay the same.
///
/// iOS shows the question only over a game that is in front and otherwise
/// answers "not determined" (0): it is asked again when the game is back.
Future<void> askTracking({
  Future<int?> Function()? ask,
  Duration settle = const Duration(milliseconds: 600),
}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
  ask ??= () =>
      const MethodChannel('shootingstar/tracking')
          .invokeMethod<int>('askTracking');
  try {
    for (var i = 0; i < 3; i++) {
      await _inFront();
      await Future<void>.delayed(settle);
      if (await ask() != 0) return;
    }
  } catch (e) {
    // Never asked: ads go on without the device's advertising ID.
    debugPrint('tracking: $e');
  }
}

Future<void> _inFront() async {
  final state = WidgetsBinding.instance.lifecycleState;
  if (state == null || state == AppLifecycleState.resumed) return;
  final back = Completer<void>();
  final life = AppLifecycleListener(
    onResume: () {
      if (!back.isCompleted) back.complete();
    },
  );
  await back.future;
  life.dispose();
}
