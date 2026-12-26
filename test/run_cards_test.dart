import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';

import 'dot_screen_test.dart' show DotTestBinding, smoothDots;
import 'foes_test.dart' show bring, house, kept, quiet;

/// The cards of a flight and the box they are picked from
/// (docs/REBUILD_DESIGN.md, chapters 6 and 13.5).
void main() {
  DotTestBinding();
  setUp(kept.clear);
  final shots = Platform.environment['PIXEL_SHOTS'];

  Future<GameEngine> flight({int stage = 1, bool night = false}) async =>
      (await house(stage, night: night))
        ..startDisassembled()
        ..developerInvincible = true;

  RunPart part(GameEngine g, RunKind kind, [List<RunMod> mods = const []]) {
    final p = RunPart(kind)..mods.addAll(mods);
    g.deck!.parts.add(p);
    return p;
  }

  void show(GameEngine g, List<RunCard> cards) =>
      g.choices = [for (final c in cards) c.choice];

  test('the first hand is three parts, the hangar\'s own first', () async {
    final g = await flight();
    g.dealHand();
    final cards = [for (final c in g.choices) RunCard.of(c.id)];
    expect(cards, everyElement(isA<JoinCard>()));
    expect(cards.length, 3);
    expect(g.bayOf((cards.first as JoinCard).kind), isNotNull);
  });

  test('a hand never repeats a name and always offers a change', () async {
    final g = await flight(stage: 5);
    part(g, RunKind.paw);
    part(g, RunKind.yarn, [RunMod.big]);
    for (var i = 0; i < 200; i++) {
      g.dealHand();
      final cards = [for (final c in g.choices) RunCard.of(c.id)!];
      expect(cards.length, 3);
      expect({for (final c in cards) c.title}.length, 3);
      expect(cards.whereType<ModCard>(), isNotEmpty);
      expect(cards.whereType<HabitCard>().length, lessThan(2));
      for (final c in cards.whereType<ModCard>()) {
        expect(RunMod.fits(c.kind), contains(c.mod));
        expect(c.kind == RunKind.yarn && c.mod == RunMod.big, isFalse);
      }
    }
  });

  test('two full parts fuse: one place, every change kept', () async {
    final g = await flight();
    part(g, RunKind.fish, [RunMod.big, RunMod.more]);
    part(g, RunKind.mortar, [RunMod.hot, RunMod.cold]);
    g.dealHand();
    final fuse = g.choices.map((c) => RunCard.of(c.id)).whereType<FuseCard>();
    expect(fuse, hasLength(1), reason: 'a ready pair always shows');
    g.chooseUpgrade(fuse.single.id);
    expect(g.choices, isEmpty);
    expect(g.deck!.parts, hasLength(1));
    final p = g.deck!.parts.single;
    expect(p.merged, isTrue);
    expect(p.mods.length, 4);
    expect(p.legend, isNotNull);
    expect(g.deck!.fused, 1);
    // neither half can join again
    expect(g.joinable, isNot(contains(RunKind.fish)));
    expect(g.joinable, isNot(contains(RunKind.mortar)));
  });

  test('a new hand costs kibble, more every time', () async {
    final g = await flight();
    part(g, RunKind.paw);
    g.dealHand();
    final first = [for (final c in g.choices) c.id];
    expect(g.rerollChoices(), isFalse);
    g.deck!.kibble = 70;
    final price = g.deck!.redrawPrice;
    expect(g.rerollChoices(), isTrue);
    expect(g.deck!.kibble, 70 - price);
    expect(g.deck!.redrawPrice, greaterThan(price));
    expect([for (final c in g.choices) c.id], isNot(first));
  });

  for (final kind in RunKind.values) {
    test('${kind.name} reaches a foe, plain and with every change', () async {
      for (final mod in [null, ...RunMod.fits(kind)]) {
        final g = await flight();
        final foe = bring(g, FoeJob.values.first, 210, 260);
        part(g, kind, [?mod]);
        final before = foe.hp;
        quiet(
          g,
          // a ball goes where it likes
          kind == RunKind.ball ? 25 : 6,
          until: () {
            g.choices = []; // the box would stop the clock
            foe
              ..velocity = Offset.zero
              ..position =
                  g.position - Offset(0, kind == RunKind.paw ? 105 : 190);
            return foe.hp < before;
          },
        );
        expect(foe.hp, lessThan(before), reason: '${kind.name} ${mod?.name}');
      }
    });
  }

  testWidgets('look first, then take', (t) async {
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    late Profile p;
    await t.runAsync(() async {
      await (FontLoader(
        'Mulmaru',
      )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
      p = await Profile.load();
    });
    p
      ..onboarded = true
      ..runs = 9
      ..soundEnabled = false;
    await t.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: ShootingstarApp(profile: p),
      ),
    );
    Future<void> settle(int beats) async {
      for (var i = 0; i < beats; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name) async {
      if (shots == null) return;
      await t.runAsync(() async {
        final image = await t
            .firstRenderObject<RenderRepaintBoundary>(
              find.byKey(const Key('shot')),
            )
            .toImage(pixelRatio: 3);
        expect(await smoothDots(image, 4), 0, reason: name);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    // there is no sound plugin here; anything else is a fault
    void clean(String name) {
      final fault = t.takeException();
      if (fault is! MissingPluginException) expect(fault, isNull, reason: name);
    }

    await settle(8);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);

    Future<void> hand(
      String name,
      double high,
      GameEngine g,
      RunCard take,
    ) async {
      t.view.physicalSize = Size(1080, high * 3);
      t.view.devicePixelRatio = 3;
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => BattleScreen(profile: p, engineFactory: () => g),
        ),
      );
      await settle(14);
      expect(find.byKey(const Key('card-box')), findsOneWidget);
      clean(name);
      final screen = Offset.zero & Size(360, high);
      var last = 0.0;
      for (final c in g.choices) {
        final r = t.getRect(find.byKey(Key('upgrade-${c.id}')));
        expect(screen.contains(r.topLeft), isTrue, reason: '$name ${c.id}');
        expect(screen.contains(r.bottomRight), isTrue, reason: '$name $r');
        expect(r.top, greaterThanOrEqualTo(last), reason: name);
        expect(r.height, greaterThanOrEqualTo(48));
        last = r.bottom;
      }
      final again = t.getRect(find.byKey(const Key('reroll-upgrades')));
      expect(again.top, greaterThanOrEqualTo(last), reason: name);
      expect(again.bottom, lessThanOrEqualTo(high));
      await shot('$name-0');
      final time = g.elapsed;
      final card = find.byKey(Key('upgrade-${take.id}'));
      await t.tap(card);
      await settle(3);
      await shot('$name-1');
      await settle(5);
      await shot('$name-2');
      expect(g.choices, hasLength(3), reason: 'the first touch only looks');
      expect(g.elapsed, time);
      await t.tap(card);
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      await shot('$name-3');
      await t.pump(const Duration(milliseconds: 900));
      expect(g.choices, isEmpty);
      await settle(3);
      await shot('$name-4');
      clean(name);
      final finger = await t.startGesture(Offset(180, high * .7));
      for (var i = 0; i < 230; i++) {
        if (i == 90) {
          for (var n = 0; n < 4; n++) {
            bring(g, FoeJob.values[n], 80.0 + n * 85, 180.0 + n % 2 * 70);
          }
        }
        for (final e in kept) {
          e.position = Offset(
            e.position.dx,
            math.min(e.position.dy, g.screenOrigin.dy + 280),
          );
        }
        g.choices = [];
        await t.pump(const Duration(milliseconds: 16));
        if (i == 150 || i == 190) await shot('$name-f$i');
      }
      g.enemies.removeWhere(kept.remove);
      g.crystals.addAll([
        for (var i = 0; i < 3; i++)
          ExperienceCrystal.at(
            g.screenOrigin + Offset(130.0 + i * 50, 260),
            const [1.0, 6.0, 30.0][i],
          ),
      ]);
      await t.pump(const Duration(milliseconds: 16));
      await shot('$name-5');
      await finger.up();
      await t.pump();
      if (g.choices.isEmpty) {
        await t.tap(find.byTooltip('일시정지').first);
        await settle(6);
        expect(find.byKey(const Key('pause-battle-statistics')), findsOne);
        await shot('$name-6');
        clean('$name, paused');
      }
      nav.pop();
      await settle(4);
    }

    late GameEngine a, b, c, d;
    await t.runAsync(() async {
      a = await flight();
      b = await flight(stage: 2, night: true);
      c = await flight(stage: 12);
      d = await flight(stage: 7);
    });
    const join = JoinCard(RunKind.vulcan);
    show(a, const [join, JoinCard(RunKind.fish), JoinCard(RunKind.mortar)]);
    await hand('card-join', 779, a, join);

    const mod = ModCard(RunKind.fish, RunMod.home);
    part(b, RunKind.fish, [RunMod.more]);
    part(b, RunKind.paw);
    b.deck!.kibble = 48;
    show(b, const [
      ModCard(RunKind.fish, RunMod.split),
      JoinCard(RunKind.yarn),
      HabitCard(CatHabit.liquid),
    ]);
    expect(mod.title, isNotEmpty);
    await hand('card-mod', 639, b, const ModCard(RunKind.fish, RunMod.split));

    part(c, RunKind.fish, [RunMod.big, RunMod.more]);
    part(c, RunKind.mortar, [RunMod.hot, RunMod.cold]);
    part(c, RunKind.laser, [RunMod.big]);
    part(c, RunKind.zap);
    part(c, RunKind.crescent);
    c.deck!.kibble = 130;
    const fuse = FuseCard(RunKind.fish, RunKind.mortar);
    show(c, const [
      fuse,
      ModCard(RunKind.laser, RunMod.fifth),
      HabitCard(CatHabit.belly),
    ]);
    await hand('card-fuse', 800, c, fuse);

    part(d, RunKind.ball);
    d.deck!.free = 1;
    show(d, const [
      SnackCard(),
      HabitCard(CatHabit.push),
      ModCard(RunKind.ball, RunMod.big),
    ]);
    await hand('card-habit', 720, d, const HabitCard(CatHabit.push));
    await t.pumpWidget(const SizedBox());
  });
}
