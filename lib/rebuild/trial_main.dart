import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dots.dart';
import 'trial_screen.dart';

/// Stage 1 of docs/REBUILD_DESIGN.md: one house to judge the feel by. It is a
/// program of its own and shares nothing with the game in lib/main.dart.
///
///   flutter build web -t lib/rebuild/trial_main.dart -o build/rebuild_trial
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '수호묘 특공대 손맛 시험판',
      home: Scaffold(backgroundColor: Kraft.shade, body: TrialScreen()),
    ),
  );
}
