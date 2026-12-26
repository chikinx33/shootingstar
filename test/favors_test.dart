import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/day_favors.dart';
import 'package:shootingstar/data/old_debts.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/ui/favor_board.dart';
import 'package:shootingstar/ui/kraft.dart';

DayFavors board(List<Favor> today) => DayFavors()
  ..day = '2026-12-27'
  ..today = today;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every morning brings three favours, one of them at home', () {
    final seen = <Favor>{};
    for (var d = 1; d <= 28; d++) {
      final day = '2027-01-${'$d'.padLeft(2, '0')}';
      final a = DayFavors()..advance(day, night: true, merge: true);
      final b = DayFavors()..advance(day, night: true, merge: true);
      expect(a.today, b.today, reason: 'the same day asks the same');
      expect(a.today.toSet(), hasLength(3));
      expect(a.today.where((f) => f.home), hasLength(1));
      seen.addAll(a.today);
      final early = DayFavors()..advance(day);
      expect(early.today, isNot(contains(Favor.night)));
      expect(early.today, isNot(contains(Favor.merge)));
    }
    expect(seen, Favor.values.toSet());
  });

  test('a done favour pays once, all three add the key', () {
    final b = board([Favor.win, Favor.things, Favor.box]);
    expect(b.pay(), isNull);
    b.count(Favor.win);
    b.count(Favor.boss, 5); // nobody asked
    expect(b.waiting, 1);
    expect(b.pay()!.credits, DayFavors.each.credits);
    expect(b.pay(), isNull);
    b.count(Favor.things, 3);
    expect(b.waiting, 0);
    b.count(Favor.things, 3);
    b.count(Favor.box);
    expect(b.done, [1, 5, 1]);
    final rest = b.pay()!;
    expect(rest.credits, DayFavors.each.credits * 2);
    expect(rest.gearKeys, DayFavors.all.gearKeys);
    expect(b.complete, isTrue);
    expect(b.pay(), isNull);
  });

  test('a broken save starts an empty board', () {
    for (final raw in [
      null,
      7,
      {'day': 3},
      {
        'day': '2026-12-27',
        'today': ['win'],
      },
      {
        'day': '2026-12-27',
        'today': ['win', 'win', 'box'],
      },
      {
        'day': '2026-12-27',
        'today': ['win', 'what', 'box'],
      },
    ]) {
      expect(DayFavors.restore(raw).today, isEmpty);
    }
    final back = DayFavors.restore(
      jsonDecode(
        jsonEncode({
          'day': '2026-12-27',
          'today': ['win', 'things', 'box'],
          'done': [9, -4, 'x'],
          'paid': [true],
        }),
      ),
    );
    expect(back.done, [1, 0, 0]);
    expect(back.paid, [true, false, false]);
  });

  test('a flight counts for the board and is saved with it', () async {
    final p = await Profile.load();
    expect(p.favorsOpen, isFalse);
    p.favors.today = [Favor.whole, Favor.chase, Favor.pounce];
    p.completeRun(
      victory: true,
      stageIndex: 0,
      kills: 60,
      level: 3,
      seconds: 200,
      training: false,
      runId: 'a',
      kept: 7,
      pounces: 12,
    );
    expect(p.favors.done, [1, 60, 12]);
    expect(p.favorsOpen, isTrue);
    final churu = p.credits;
    expect(p.takeFavors(), isTrue);
    expect(p.credits - churu, DayFavors.each.credits);
    expect(p.takeFavors(), isFalse);
    await p.save();
    final q = await Profile.load();
    expect(q.favors.today, p.favors.today);
    expect(q.favors.paid, [true, false, false]);
    p.dispose();
    q.dispose();
  });

  test('what yesterday owed comes by mail, once', () async {
    final p = await Profile.load();
    p.favors
      ..day = '2020-01-01'
      ..today = [Favor.win, Favor.chase, Favor.box]
      ..done = [1, 4, 0]
      ..paid = [false, false, false];
    final before = p.letters.length;
    p.refreshContentClock(DateTime.now());
    expect(p.favors.day, p.dayKey);
    expect(p.letters.length, before + 1);
    p.refreshContentClock(DateTime.now());
    expect(p.letters.length, before + 1);
    final churu = p.credits, id = p.letters.first.id;
    expect(p.openMail([id]), isTrue);
    expect(p.credits - churu, DayFavors.each.credits);
    expect(p.openMail([id]), isFalse);
    p.dispose();
  });

  test('a guarded house writes, and its letter opens once', () async {
    final p = await Profile.load();
    final first = houseLetters.first;
    expect(p.letters.where((m) => m.id.startsWith('house-')), isEmpty);
    p.clearedStages.add(first.stage);
    final letter = p.letters.singleWhere((m) => m.id.startsWith('house-'));
    expect(letter.title, first.from);
    final churu = p.credits;
    expect(p.openMail([letter.id]), isTrue);
    expect(p.credits - churu, first.gift.credits);
    expect(p.openMail([letter.id]), isFalse);
    await p.save();
    final q = await Profile.load();
    expect(q.openedLetters, {first.stage});
    expect(q.letters.where((m) => m.id.startsWith('house-')), isEmpty);
    p.dispose();
    q.dispose();
  });

  test('an old save gets everything it had not taken in one letter', () async {
    final fresh = Profile.freshProgress();
    expect(oldDebts(fresh).summary, isEmpty);
    final old = Profile.freshProgress()
      ..remove('favors')
      ..remove('openedLetters')
      ..['runs'] = 5
      ..['totalKills'] = 400
      ..['clearedStages'] = [0, 1]
      ..['quests'] = {'storyStep': 1, 'gearUpgrades': 0, 'bosses': 2};
    (old['content'] as Map)['seasonXp'] = 250;
    (old['content'] as Map)['seasonClaims'] = [1];
    final owed = oldDebts(old);
    expect(owed.credits, greaterThan(300));
    expect(owed.gearKeys, greaterThan(0));
    final p = await Profile.load();
    await p.replaceProgress(old);
    final letter = p.letters.singleWhere((m) => m.id == 'old-debts');
    expect(letter.credits, owed.credits);
    final churu = p.credits;
    expect(p.openMail(['old-debts']), isTrue);
    expect(p.credits - churu, owed.credits);
    await p.save();
    final q = await Profile.load();
    expect(q.letters.where((m) => m.id == 'old-debts'), isEmpty);
    p.dispose();
    q.dispose();
  });

  Future<Profile> open(
    WidgetTester t,
    void Function(BuildContext, Profile) go,
  ) async {
    t.view.physicalSize = const Size(360, 639);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final p = (await t.runAsync(Profile.load))!;
    p.soundEnabled = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => go(c, p),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    return p;
  }

  Future<void> wait(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('the board has one button and it knows the way', (t) async {
    var flown = 0, home = 0;
    final p = await open(
      t,
      (c, p) => showFavors(c, p, onFly: () => flown++, onHangar: () => home++),
    );
    p.favors
      ..day = p.dayKey
      ..today = [Favor.win, Favor.things, Favor.box]
      ..done = [1, 5, 0]
      ..paid = [false, false, false];
    await t.tap(find.text('open'));
    await wait(t);
    expect(find.byType(CheeseButton), findsOneWidget);
    expect(find.text('받기'), findsOneWidget);
    final churu = p.credits;
    await t.tap(find.byKey(const Key('favor-action')));
    await wait(t);
    expect(p.credits - churu, 160);
    expect(find.text('격납고로'), findsOneWidget);
    await t.tap(find.byKey(const Key('favor-action')));
    await wait(t);
    expect((flown, home), (0, 1));
    p.favors.done = [0, 0, 0];
    p.favors.paid = [false, false, false];
    await t.tap(find.text('open'));
    await wait(t);
    await t.tap(find.text('지키러 가기'));
    await wait(t);
    expect((flown, home), (1, 1));
    expect(find.byType(FavorBoard), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    p.dispose();
  });

  testWidgets('letters open one by one or all at once', (t) async {
    final p = await open(t, showMailbox);
    p.clearedStages.addAll([for (var i = 0; i < 50; i++) i]);
    final all = p.letters.length;
    await t.tap(find.text('open'));
    await wait(t);
    await t.tap(find.byKey(const ValueKey('mail-house-1')));
    await wait(t);
    expect(p.openedLetters, {1});
    await t.tap(find.byKey(const Key('mail-all')));
    await wait(t);
    expect(p.letters, isEmpty);
    expect(p.openedLetters, hasLength(all));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    p.dispose();
  });
}
