import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/contest.dart';
import 'package:shootingstar/data/fleet_journal.dart' show FleetReward;
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/data/round_book.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/round_screen.dart';

Future<Profile> fresh({int houses = 5}) async {
  SharedPreferences.setMockInitialValues({});
  final p = await Profile.load();
  p.onboarded = true;
  for (var i = 0; i < houses; i++) {
    p.clearedStages.add(i);
  }
  return p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a round begins on Monday in Seoul', () {
    // Sunday 23:59 and Monday 00:00, Korean time
    expect(RoundBook.roundOf(DateTime.utc(2026, 12, 27, 14, 59)), '2026-12-21');
    expect(RoundBook.roundOf(DateTime.utc(2026, 12, 27, 15)), '2026-12-28');
    expect(RoundBook.seedOf('2026-12-28'), RoundBook.seedOf('2026-12-21') + 1);
  });

  test('each prize is paid once a round', () {
    final book = RoundBook.hours()..turn('2026-12-21');
    expect(book.next!.goal, 5);
    expect(book.add(4, seconds: 50, hull: 1), isEmpty);
    expect(
      [for (final p in book.add(11, seconds: 200, hull: 2)) p.goal],
      [5, 10],
    );
    expect(book.add(11, seconds: 90, hull: 0), isEmpty);
    expect((book.best, book.seconds, book.hull), (11, 200, 2));
    expect([for (final p in book.add(15, seconds: 300, hull: 0)) p.goal], [15]);
    expect(book.turn('2026-12-21'), isFalse);
    expect(book.turn('2026-12-28'), isTrue);
    expect((book.best, book.record, book.next!.goal), (0, 15, 5));
    final again = RoundBook.hours()..restore(book.toJson());
    expect(again.toJson(), book.toJson());
    expect((RoundBook.hours()..restore('nonsense')).best, 0);
  });

  test('a night costs no life, guards no house and pays once', () async {
    final p = await fresh();
    expect(p.hoursOpen, isTrue);
    expect((await fresh(houses: 4)).hoursOpen, isFalse);
    final lives = p.livesLeft, churu = p.credits, dust = p.blueprints;
    final round = p.page(p.hours).round;
    final cleared = p.clearedStages.length;
    FleetReward fly(String id, int score, {String? of}) => p.finishRound(
      p.hours,
      runId: id,
      round: of ?? round,
      score: score,
      seconds: 100,
      kills: 30,
    );
    fly('a', 12);
    expect(p.credits, churu + 200);
    expect(p.blueprints, dust + 5);
    fly('a', 40);
    expect(p.hours.best, 12);
    fly('b', 12);
    expect(p.credits, churu + 200);
    // begun last week, ended this week
    fly('c', 40, of: '2000-01-03');
    expect(p.hours.best, 12);
    expect(p.livesLeft, lives);
    expect(p.clearedStages.length, cleared);
  });

  testWidgets('the clock leads to the night and the night tells its score', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 720) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    late Profile p;
    await t.runAsync(() async {
      final font = FontLoader('Mulmaru')
        ..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'));
      await font.load();
      p = await fresh(houses: 4);
    });
    await t.pumpWidget(ShootingstarApp(profile: p));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('lobby-hours')), findsNothing);
    p.clearedStages.add(4);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(ShootingstarApp(key: UniqueKey(), profile: p));
    await t.pumpAndSettle();
    final clock = t.getSize(find.byKey(const Key('lobby-hours')));
    expect(clock.shortestSide, greaterThanOrEqualTo(48));
    await t.tap(find.byKey(const Key('lobby-hours')));
    await t.pumpAndSettle();
    expect(find.byType(RoundScreen), findsOneWidget);
    // no lives are needed at three in the morning
    p.lives.fullAt = p.lifeClock + 30 * 24 * 3600 * 1000;
    expect(p.livesLeft, 0);
    await t.tap(find.byKey(const Key('round-fly')));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final battle = t.widget<BattleScreen>(find.byType(BattleScreen));
    expect(battle.sortie, Sortie.hours);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  test('the giant comes on Saturday and Sunday, after eight houses', () async {
    final few = await fresh(houses: 7);
    expect(few.giantOpen(DateTime.utc(2026, 12, 26)), isFalse);
    final p = await fresh(houses: 8);
    // Friday 23:59, Saturday 00:00, Sunday 23:59, Monday 00:00 in Seoul
    expect(p.giantOpen(DateTime.utc(2026, 12, 25, 14, 59)), isFalse);
    expect(p.giantOpen(DateTime.utc(2026, 12, 25, 15)), isTrue);
    expect(p.giantOpen(DateTime.utc(2026, 12, 27, 14, 59)), isTrue);
    expect(p.giantOpen(DateTime.utc(2026, 12, 27, 15)), isFalse);

    final churu = p.credits, dust = p.blueprints, lives = p.livesLeft;
    p.finishRound(
      p.page(p.giant),
      runId: 'g',
      round: p.giant.round,
      score: 22500,
      seconds: 100,
      kills: 0,
    );
    expect(p.credits, churu + 300);
    expect(p.blueprints, dust + 5);
    expect(p.livesLeft, lives);
    expect((p.giant.best, p.hours.best), (22500, 0));
    await p.save();
    final again = await Profile.load();
    expect(again.giant.best, 22500);
  });

  testWidgets('the poster page flies the giant', (t) async {
    t.view.physicalSize = const Size(360, 639) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    late Profile p;
    await t.runAsync(() async => p = await fresh(houses: 8));
    p.page(p.giant).best = 23000;
    var flown = false;
    await t.pumpWidget(
      MaterialApp(
        home: RoundScreen(
          profile: p,
          giant: true,
          contest: Contest(null),
          onFly: () async => flown = true,
        ),
      ),
    );
    await t.pump();
    expect(find.text('23,000'), findsOneWidget);
    expect(find.text('35,000만큼 혼내면'), findsOneWidget);
    await t.tap(find.byKey(const Key('round-fly')));
    await t.pump();
    expect(flown, isTrue);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a guest sees the first three and the way in', (t) async {
    late Profile p;
    await t.runAsync(() async => p = await fresh());
    var asked = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 317,
            height: RoundPaper.high,
            child: RoundPaper(
              book: p.hours,
              contest: Contest(null)
                ..table = ContestTable.of({
                  'top': [
                    for (var i = 0; i < 5; i++)
                      {'name': 'cat$i', 'score': 50 - i, 'hull': i},
                  ],
                  'place': 0,
                  'count': 5,
                }),
              onAccount: () => asked = true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('cat2'), findsOneWidget);
    expect(find.text('cat3'), findsNothing);
    await t.tap(find.byKey(const Key('round-account')));
    expect(asked, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('the paper shows the first five and oneself', (t) async {
    late Profile p;
    await t.runAsync(() async => p = await fresh());
    p.page(p.hours).best = 9;
    final contest = Contest(null)
      ..table = ContestTable.of({
        'top': [
          for (var i = 0; i < 10; i++)
            {
              'name': i == 1 ? '골목대장' : 'cat$i',
              'score': 50 - i,
              'hull': i,
              'me': false,
            },
        ],
        'place': 31,
        'count': 40,
      });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 317,
            height: RoundPaper.high,
            child: RoundPaper(
              book: p.hours,
              contest: contest,
              onAccount: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('cat4'), findsOneWidget);
    expect(find.text('cat5'), findsNothing);
    expect(find.text('골목대장'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    contest.dispose();
  });
}
