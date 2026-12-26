// Plays the rebuild trial with simple bots: dart run tools/rebuild_sim.dart
// A bot is no judge of fun; it only shows broken numbers and stuck runs.
import 'dart:math' as math;

import '../lib/rebuild/rules.dart';
import '../lib/rebuild/trial.dart';

double d(double a, double b, double c, double e) =>
    math.sqrt((a - c) * (a - c) + (b - e) * (b - e));

Trial play(int seed, {required double skill, required bool pounce, required bool chase, bool merge = true}) {
  final t = Trial(seed: seed), r = math.Random(seed * 7 + 1);
  var lag = 0.0, tx = 67.0, ty = 210.0, up = 0.0;
  const dt = 1 / 60;
  for (var i = 0; i < 60 * 900; i++) {
    t.takeCues();
    if (t.phase == Phase.won || t.phase == Phase.lost) break;
    if (t.phase == Phase.picking && t.phaseTime > .5) {
      final m = t.cards.where((c) => c.kind == CardKind.merge).toList();
      t.choose(merge && m.isNotEmpty ? m.first : t.cards[r.nextInt(t.cards.length)]);
    }
    if (t.phase == Phase.fight) {
      lag -= dt;
      if (lag <= 0) {
        lag = .3 - .22 * skill;
        final falling = t.things.where((k) => k.at == 'falling').toList();
        Foe? aim;
        var best = 1e9;
        for (final f in t.foes) {
          if (f.y < 0) continue;
          var v = (f.x - t.x).abs() + (f.kind == FoeKind.dust ? 30 : 0);
          if (chase && f.kind == FoeKind.thief) v -= 200;
          if (v < best) { best = v; aim = f; }
        }
        var gx = aim?.x ?? 67.0, gy = 205.0;
        if (aim != null && aim.kind == FoeKind.thief) gy = math.min(250, aim.y + 45);
        if (chase && falling.isNotEmpty) { gx = falling.first.x; gy = falling.first.y + 4; }
        // Look for a safer place near the wanted one.
        var cost = 1e9;
        for (var a = 0; a < 26; a++) {
          final px = (a == 0 ? t.x : t.x + (r.nextDouble() - .5) * 90).clamp(10.0, 125.0);
          final py = (a == 0 ? t.y : t.y + (r.nextDouble() - .5) * 70).clamp(60.0, 270.0);
          var c = (px - gx).abs() * 1.0 + (py - gy).abs() * .5;
          for (final b in t.dangers) {
            for (final s in const [.1, .3, .5]) {
              final q = d(b.x + b.vx * s, b.y + b.vy * s, px, py);
              if (q < 12) c += (12 - q) * 40 * skill;
            }
          }
          for (final b in t.yarns) {
            if (b.back) continue;
            for (final s in const [.1, .4]) {
              final q = d(b.x + b.vx * s, b.y + b.vy * s, px, py);
              if (q < 16) c += (16 - q) * 40 * skill;
            }
          }
          for (final f in t.foes) {
            final q = d(f.x, f.y + 6, px, py);
            if (q < f.radius + 12) c += 400 * skill;
          }
          if (t.laneWarn > 0 || t.laneOn > 0) { if ((px - t.laneX).abs() < 18) c += 900 * skill; }
          if (c < cost) { cost = c; tx = px; ty = py; }
        }
        if (pounce && t.pounce >= 1 && up <= 0) {
          YarnBall? y;
          for (final b in t.yarns) { if (!b.back && d(b.x, b.y, t.x, t.y) < 45) y = b; }
          if (y != null) { t.release(); up = .15; tx = y.x + (y.x - t.x) * .4; ty = y.y + (y.y - t.y) * .4; }
        }
      }
      if (up > 0) { up -= dt; if (up <= 0) t.press(tx, ty); }
      else if (!t.holding) { t.press(tx, ty); } else { t.drag(tx, ty); }
    }
    t.step(dt);
  }
  return t;
}

void main() {
  for (final (name, skill, pounce, chase, merge) in const [
    ('서툰', .25, false, false, true), ('보통', .6, true, true, true), ('능숙', 1.0, true, true, true),
    ('능숙·도둑무시', 1.0, true, false, true), ('능숙·융합안함', 1.0, true, true, false),
  ]) {
    final runs = [for (var s = 1; s <= 40; s++) play(s, skill: skill, pounce: pounce, chase: chase, merge: merge)];
    double avg(num Function(Trial) f, [bool Function(Trial)? w]) {
      final q = runs.where(w ?? (_) => true); return q.isEmpty ? -1 : q.map(f).reduce((a, b) => a + b) / q.length;
    }
    bool won(Trial t) => t.phase == Phase.won;
    print('$name 승 ${runs.where(won).length}/40 중단 ${runs.where((t) => t.phase != Phase.won && t.phase != Phase.lost).length} '
      '파도 ${avg((t) => t.wave).toStringAsFixed(1)} 시간 ${avg((t) => t.record.seconds, won).toStringAsFixed(0)} 보스 ${avg((t) => t.record.bossSeconds, won).toStringAsFixed(0)} '
      '맞음 ${avg((t) => t.record.hits).toStringAsFixed(1)} 도난 ${avg((t) => t.record.stolen).toStringAsFixed(1)} 집힘 ${avg((t) => t.record.grabbed).toStringAsFixed(1)} 받음 ${avg((t) => t.record.caught).toStringAsFixed(1)} '
      '융합 ${avg((t) => t.record.mergedAt, (t) => t.record.mergedAt >= 0).toStringAsFixed(1)} (${runs.where((t) => t.record.mergedAt >= 0).length}) 별 ${avg((t) => t.stars, won).toStringAsFixed(1)} 쳐냄 ${avg((t) => t.record.bats).toStringAsFixed(1)} 사료 ${avg((t) => t.kibble).toStringAsFixed(0)}');
  }
}
