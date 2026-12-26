import 'dart:ui' show Offset;

import 'engine.dart';

enum FlightLesson {
  hold,
  release,
  pounce,
  move,
  collect,
  draft,
  ultimate,
  complete,
}

/// Observes actual actions; never grants XP, weapons, damage or tutorial rewards.
class FlightCoach {
  FlightLesson lesson = FlightLesson.hold;
  double held = 0, moved = 0, waited = 0;
  bool selected = false;
  Offset? _lastSteer;

  /// Touch steering moves the craft through `steerTarget`, not `input`
  /// (that is the keyboard/stick), so a finger that slides counts as moving.
  bool _steering(GameEngine game, bool pressed) {
    final steer = game.steerTarget;
    final last = _lastSteer;
    _lastSteer = pressed ? steer : null;
    return pressed &&
        steer != null &&
        last != null &&
        (steer - last).distance > .5;
  }

  void observe(GameEngine game, double dt, {required bool pressed}) {
    if (game.paused ||
        game.finished ||
        game.choices.isNotEmpty ||
        game.resolvingBoss) {
      return;
    }
    final steering = _steering(game, pressed);
    if (lesson == FlightLesson.hold && pressed) {
      held += dt;
      if (held >= .7) lesson = FlightLesson.release;
    } else if (lesson == FlightLesson.release && !pressed) {
      lesson = FlightLesson.pounce;
    } else if (lesson == FlightLesson.pounce) {
      // whoever would rather just fly is not kept waiting
      if (pressed) waited += dt;
      if (game.pouncesMade > 0 || waited >= 12) lesson = FlightLesson.move;
    } else if (lesson == FlightLesson.move &&
        (game.input.distance > .1 || steering)) {
      moved += dt;
      if (moved >= .5) lesson = FlightLesson.collect;
    } else if (lesson == FlightLesson.collect &&
        (game.level > 1 ||
            game.mainRate + game.mainPower + game.mainCount > 0)) {
      lesson = selected ? FlightLesson.ultimate : FlightLesson.draft;
    } else if (lesson == FlightLesson.draft && selected) {
      lesson = FlightLesson.ultimate;
    } else if (lesson == FlightLesson.ultimate &&
        (!game.hasCommonUltimate || game.ultimateRemaining > 0)) {
      lesson = FlightLesson.complete;
    }
  }

  /// v12.20 F1 (user 2026-12-11: the first five minutes): one short line
  /// over the battlefield in place of the text guide. Bosses bring their own
  /// warnings, so the coach stays quiet then.
  String hint(GameEngine game) {
    if (game.boss != null || game.bossWarning || game.bossIncoming) return '';
    return switch (lesson) {
      FlightLesson.hold => '누른 채 끌면 날아요!',
      FlightLesson.release => '손을 떼면 웅크린다냥!',
      FlightLesson.pounce => '이때 다른 곳을 콕! 덮친다냥!',
      FlightLesson.move => '다시 눌러 초록 보석 쪽으로!',
      FlightLesson.collect => '보석을 모으면 레벨업!',
      FlightLesson.draft => '카드 하나로 기체를 키워요',
      FlightLesson.ultimate =>
        game.ultimateReady ? '항성포 충전 완료! 기체 옆 버튼을 눌러요' : '',
      FlightLesson.complete => '',
    };
  }
}
