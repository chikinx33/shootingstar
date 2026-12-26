// Plays the rebuild trial on its real screen and saves the moments worth
// looking at: flutter test tools/qa/rebuild_shots.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Card;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/rebuild/rules.dart';
import 'package:shootingstar/rebuild/trial.dart';
import 'package:shootingstar/rebuild/trial_screen.dart';

const out = '.local/rebuild_ui/_shots';

void main() {
  testWidgets('moments', (tester) async {
    tester.view.physicalSize = const Size(405, 877);
    tester.view.devicePixelRatio = 1;
    await tester.runAsync(() async {
      final font = FontLoader('Mulmaru')..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'));
      await font.load();
    });
    late TrialScreenState state;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: TrialScreen(seed: int.parse(Platform.environment['SEED'] ?? '5'))));
      state = tester.state<TrialScreenState>(find.byType(TrialScreen));
      for (var i = 0; state.art == null && i < 400; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(state.art, isNotNull);
    await tester.pump();
    Directory(out).createSync(recursive: true);

    final strips = <String, List<ui.Image>>{};
    Future<void> snap(String name) async {
      final t = state.trial!, h = t.height.toInt() * 2;
      final r = ui.PictureRecorder();
      state.painter!.paint(Canvas(r));
      final p = r.endRecording();
      strips.putIfAbsent(name, () => []).add(p.toImageSync(270, h));
    }

    // Watched moments: [name] is shot [n] times, [gap] frames apart.
    final wait = <String, (int, int, int)>{};
    void watch(String name, bool now, int n, int gap) {
      if (now && !wait.containsKey(name)) wait[name] = (n, gap, 0);
    }

    final random = math.Random(2);
    var tx = 67.0, ty = 205.0, up = 0;
    var frames = 0;
    for (; frames < 60 * 420; frames++) {
      final t = state.trial!, p = state.painter!;
      if (t.phase == Phase.won || t.phase == Phase.lost) {
        if (t.phaseTime > 3.2) break;
      }
      // A plain pilot: line up, dodge a little, bat yarn, fetch falling things.
      if (t.phase == Phase.fight && frames % 6 == 0 && up == 0) {
        Foe? aim;
        for (final f in t.foes) {
          if (f.y > 0 && (aim == null || f.kind == FoeKind.thief || f.y > aim.y)) aim = f;
        }
        final fall = t.things.where((k) => k.at == 'falling');
        var gx = fall.isNotEmpty ? fall.first.x : (aim?.x ?? 67.0), gy = fall.isNotEmpty ? fall.first.y : 208.0;
        var best = 1e9;
        for (var i = 0; i < 30; i++) {
          final x = (i == 0 ? gx : t.x + random.nextDouble() * 80 - 40).clamp(10.0, 125.0), y = (i == 0 ? gy : t.y + random.nextDouble() * 60 - 30).clamp(120.0, 270.0);
          var c = (x - gx).abs() + (y - gy).abs() * .5;
          for (final b in [for (final b in t.dangers) (b.x, b.y, b.vx, b.vy), for (final b in t.yarns) if (!b.back) (b.x, b.y, b.vx, b.vy)]) {
            for (final s in const [.1, .3, .5]) {
              final q = math.sqrt(math.pow(b.$1 + b.$3 * s - x, 2) + math.pow(b.$2 + b.$4 * s - y, 2));
              if (q < 16) c += (16 - q) * 40;
            }
          }
          for (final f in t.foes) {
            if (math.sqrt(math.pow(f.x - x, 2) + math.pow(f.y - y, 2)) < f.radius + 14) c += 500;
          }
          if ((t.laneWarn > 0 || t.laneOn > 0) && (x - t.laneX).abs() < 18) c += 900;
          if (c < best) { best = c; tx = x; ty = y; }
        }
        for (final b in t.yarns) {
          if (!b.back && t.pounce >= 1 && math.sqrt(math.pow(b.x - t.x, 2) + math.pow(b.y - t.y, 2)) < 48) {
            tx = b.x + (b.x - t.x) * .4; ty = b.y + (b.y - t.y) * .4; up = 10;
          }
        }
        if (up > 0) { t.release(); } else { t.holding ? t.drag(tx, ty) : t.press(tx, ty); }
      } else if (up > 0 && --up == 0) {
        t.press(tx, ty);
      }
      if (t.phase == Phase.picking) {
        final m = [for (final c in t.cards) if (c.kind == CardKind.merge) c];
        final pick = m.isNotEmpty ? m.first : t.cards[(t.wave + t.picks) % t.cards.length];
        watch('card-${pick.kind.name}', t.phaseTime > .8, 2, 30);
        if (t.phaseTime > .9) p.held = pick;
        if (t.phaseTime > 1.6) { p.held = null; t.choose(pick); }
      }
      watch('0-intro', t.phaseTime > .5 && t.phase == Phase.intro, 6, 18);
      watch('1-wave', t.wave == 1 && t.phase == Phase.fight && t.foes.length > 2, 4, 40);
      watch('2-crouch', t.crouching && t.yarns.isNotEmpty, 8, 3);
      watch('3-thief', t.foes.any((f) => f.kind == FoeKind.thief && f.state == 1), 6, 24);
      watch('4-falling', t.things.any((k) => k.at == 'falling'), 5, 22);
      if (t.phase == Phase.merging) watch('5-join-${t.chosen!.kind.name}', true, 8, t.chosen!.kind == CardKind.merge ? 14 : 8);
      watch('6-merged', t.parts.any((q) => q.merged) && t.phase == Phase.fight && t.foes.length > 2, 4, 30);
      watch('7-boss', t.phase == Phase.bossIntro, 5, 20);
      watch('8-bossfight', t.boss != null && t.phase == Phase.fight, 6, 150);
      watch('8-jet', t.laneWarn > 0, 4, 22);
      watch('8-bossdown', t.phase == Phase.won, 6, 12);
      watch('9-end', (t.phase == Phase.won || t.phase == Phase.lost) && t.phaseTime > 1.1, 4, 28);
      for (final k in wait.keys.toList()) {
        final (n, gap, at) = wait[k]!;
        if (n == 0) continue;
        if (at == 0) await snap(k);
        wait[k] = at == 0 ? (n - 1, gap, gap - 1) : (n, gap, at - 1);
      }
      state.advance(1 / 60);
    }
    final t = state.trial!, r = t.record;
    // ignore: avoid_print
    print('end ${t.phase} wave ${t.wave} ${r.seconds.toInt()}s hits ${r.hits} bats ${r.bats} caught ${r.caught}/${r.grabbed}');
    for (final e in strips.entries) {
      final w = e.value.length * 276, h = e.value.first.height;
      final rec = ui.PictureRecorder(), c = Canvas(rec);
      for (final (i, image) in e.value.indexed) {
        c.drawImage(image, Offset(i * 276, 0), Paint());
      }
      await tester.runAsync(() async {
        final data = await (await rec.endRecording().toImage(w, h)).toByteData(format: ui.ImageByteFormat.png);
        File('$out/${e.key}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 3)));
}
