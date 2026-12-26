import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/flight_scene_art.dart';
import 'package:shootingstar/art/game_art.dart';
import 'package:shootingstar/art/raster_assets.dart';
import 'package:shootingstar/data/content_catalog.dart';
import 'package:shootingstar/data/control_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/content_hub.dart';

import 'foes_test.dart' show bring, house, kept, quiet;

/// The chicks help and never shoot (docs/REBUILD_DESIGN.md, chapter 8).
GameEngine field(List<ChickLoadout> roster) => GameEngine(
  stageIndex: 0,
  shipIndex: 0,
  attackLevel: 0,
  hullLevel: 0,
  magnetLevel: 0,
  equipmentIndex: -1,
  chickRoster: roster,
  seed: 5,
)..xpNeeded = 1e9;

/// A real sortie with [jobs] already in the tail and nothing else about.
Future<GameEngine> sortie(
  List<ChickJob> jobs, {
  int stage = 2,
  int ship = 0,
  bool night = false,
  bool cards = false,
}) async {
  final g = await house(
    stage,
    ship: ship,
    night: night,
    chicks: [for (final j in jobs) ChickLoadout(j.index)],
  );
  if (cards) g.startDisassembled();
  g.seatChicks();
  quiet(g, .1);
  for (final c in g.squad.tail) {
    c.rest = 0;
  }
  return g;
}

/// Steps the field with no enemies so only the squad acts.
void step(GameEngine g, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    g.enemies.clear();
    g.update(1 / 60);
  }
}

Chick released(GameEngine g) {
  g.squad.clock = ChickSquad.firstAt;
  step(g, 1 / 60);
  return g.squad.chicks.single;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(kept.clear);
  final shots = Platform.environment['PIXEL_SHOTS'];

  test('the run starts with no chicks; they appear to be rescued', () {
    final g = field(const [ChickLoadout(0), ChickLoadout(4)]);
    step(g, 2);
    expect(g.squad.chicks, isEmpty);
    final c = released(g);
    expect(c.state, ChickState.waiting);
    expect(g.squad.tail, isEmpty);
  });

  test('the rescue gauge fills near, pauses far, and the chick joins', () {
    final g = field(const [ChickLoadout(0)]);
    final c = released(g);
    g.position = c.position + const Offset(40, 0);
    step(g, .75);
    expect(c.inReach, isTrue);
    expect(c.rescue, closeTo(.5, .05));
    g.position = c.position + const Offset(0, 300);
    step(g, .5);
    expect(c.inReach, isFalse, reason: 'the tether drops when too far');
    expect(c.rescue, closeTo(.5, .05), reason: 'it pauses, not resets');
    g.position = c.position + const Offset(30, 0);
    step(g, .9);
    expect(c.state, ChickState.tail);
    expect(g.squad.tail, [c]);
    expect(g.pickupNotice, c.job.hello);
  });

  test('the tail follows the path flown: circling makes a ring', () {
    final g = field(const [ChickLoadout(1), ChickLoadout(2)])..seatChicks();
    final center = g.position;
    for (var i = 0; i < 240; i++) {
      final a = i / 240 * math.pi * 4;
      g.position = center + Offset(math.cos(a), math.sin(a)) * 70;
      g.enemies.clear();
      g.update(1 / 60);
    }
    for (final c in g.squad.tail) {
      expect((c.position - center).distance, closeTo(70, 14));
    }
  });

  test('none of them ever shoots, and shots fly past them', () async {
    Future<(GameEngine, double)> fight(List<ChickJob> jobs) async {
      final g = await sortie(jobs);
      kept.clear();
      final foe = bring(g, FoeJob.sprayer, 210, 160);
      for (var t = 0.0; t < 6; t += .025) {
        foe.act = 99;
        g.squad.cheer = 0;
        quiet(g, .02);
      }
      return (g, foe.maxHp - foe.hp);
    }

    final (_, alone) = await fight(const []);
    for (final job in ChickJob.values) {
      final (g, harm) = await fight([job]);
      if (job != ChickJob.cheer) {
        expect(harm, closeTo(alone, 1e-6), reason: job.name);
      }
      if (job == ChickJob.grumpy) continue;
      final shot = Shot(
        g.squad.tail.single.position,
        Offset.zero,
        1,
        4,
        life: 2,
      );
      g.position += const Offset(0, -200);
      g.shots.add(shot);
      quiet(g, .1);
      expect(g.shots, contains(shot), reason: job.name);
    }
  });

  test('배달 brings a falling thing to the cat', () async {
    final g = await sortie([ChickJob.deliver]);
    g.hp = g.maxHp * .5;
    final k = g.keeps[2]
      ..state = KeepState.falling
      ..position = g.screenOrigin + const Offset(360, 160);
    quiet(g, 3, until: () => k.state == KeepState.home);
    expect(k.state, KeepState.home);
    expect(g.keepsCaught, 1);
    expect(g.hp, closeTo(g.maxHp * .6, .5));
    // then it has to catch its breath
    expect(g.squad.tail.single.rest, greaterThan(5));
    g.keeps[2]
      ..state = KeepState.falling
      ..position = g.screenOrigin + const Offset(360, 160);
    quiet(g, 1);
    expect(g.squad.done[ChickJob.deliver], 1);
    // a pounce sweeps the kibble in
    final far = g.position + const Offset(150, -300);
    g.crystals
      ..clear()
      ..add(ExperienceCrystal.at(far, 8));
    g.pounceTo(g.position + const Offset(-90, 0));
    quiet(g, 1);
    expect(g.crystals, isEmpty);
  });

  test('반창고 mends after a clean wave and takes one blow', () async {
    final g = await sortie([ChickJob.nurse]);
    g.hp = g.maxHp * .5;
    final e = bring(g, FoeJob.sprayer, 210, 200)..waveId = 3;
    e.hp = 0;
    quiet(g, .1);
    expect(g.hp, closeTo(g.maxHp * .6, .5));
    g.pounceTo(g.position + const Offset(0, -120));
    quiet(g, .5);
    expect(g.squad.bandage, greaterThan(0));
    final before = g.hp;
    g.shots.add(Shot(g.position, Offset.zero, 12, 4, life: 2));
    quiet(g, .1);
    expect(g.hp, before);
    expect(g.squad.bandage, 0);
  });

  test('보초 points where they will come in and stops a thief', () async {
    final g = await house(0, chicks: const [ChickLoadout(2)]);
    g.seatChicks();
    var seen = false, came = false;
    for (var t = 0.0; t < 40 && !came; t += .025) {
      final marks = g.sentryMarks.toList();
      if (marks.any((m) => m.job == FoeJob.thief)) seen = true;
      if (g.enemies.any((e) => e.job == FoeJob.thief)) came = true;
      g.enemies.removeWhere((e) => e.job != FoeJob.thief);
      g.update(.025);
    }
    expect(came, isTrue);
    expect(seen, isTrue, reason: 'pointed out before it came');
    final thief = g.enemies.firstWhere((e) => e.job == FoeJob.thief)..hp = 1e6;
    kept.add(thief);
    quiet(g, .8);
    g.pounceTo(g.position + const Offset(0, -80));
    quiet(g, .1);
    expect(thief.stun, greaterThan(1.5));
  });

  test('심술 makes yarn of red shots; a touch sends it back', () async {
    final g = await sortie([ChickJob.grumpy]);
    final foe = bring(g, FoeJob.sprayer, 210)
      ..position = g.position + const Offset(0, -420)
      ..act = 99
      ..step = 1;
    final full = foe.hp, hp = g.hp;
    g.danger(g.position + const Offset(0, -190), math.pi / 2, 200);
    quiet(g, .1);
    expect(g.shots.where((s) => s.hostile), isEmpty);
    expect(g.yarns.single.toy, isTrue);
    quiet(g, 5, until: () => foe.hp < full);
    expect(foe.hp, lessThan(full));
    expect(g.hp, hp, reason: 'toy yarn hurts nobody');
    // three at a time with a pounce
    g.yarns.clear();
    g.squad.tail.single.rest = 99;
    for (final x in const [-60.0, -20.0, 20.0, 60.0]) {
      g.danger(g.position + Offset(x, -160), math.pi / 2, 60);
    }
    g.pounceTo(g.position + const Offset(0, -60));
    quiet(g, .1);
    expect(g.shots.where((s) => s.hostile && s.life > 0), hasLength(1));
  });

  test('잠꾸러기 lengthens the crouch and slows what is near', () async {
    double patience(GameEngine g) {
      var t = 0.0;
      g.crouch = 1;
      while (g.catClock(.01, held: false) < 1) {
        t += .01;
      }
      return t;
    }

    final plain = await sortie([]), g = await sortie([ChickJob.sleepy]);
    expect(patience(g), greaterThan(patience(plain) * 1.5));
    g.crouch = 1;
    final to = g.position + const Offset(0, -140);
    g.pounceTo(to);
    quiet(g, .15);
    expect(g.squad.naps, hasLength(1));
    g.danger(to + const Offset(40, -80), math.pi / 2, 220);
    final shot = g.shots.last, fast = shot.velocity.distance;
    quiet(g, .4);
    expect(shot.velocity.distance, lessThan(fast * .6));
    quiet(g, 2.5);
    expect(g.squad.naps, isEmpty);
  });

  test('응원 lends strength as a wave comes and with a pounce', () async {
    final g = await sortie([ChickJob.cheer]);
    g.squad.cheer = 0;
    final plain = g.damageFactor;
    g.pounceTo(g.position + const Offset(0, -120));
    quiet(g, .1);
    expect(g.damageFactor, closeTo(plain * 1.2, 1e-9));
    quiet(g, 8, until: () => g.squad.cheer <= 0);
    expect(g.damageFactor, plain);
    quiet(g, 40, until: () => g.squad.cheer > 4);
    expect(g.squad.cheer, greaterThan(4));
  });

  test('고물 talks prices down and shakes kibble loose', () async {
    final g = await sortie([ChickJob.tinker], cards: true);
    quiet(g, .1);
    expect(g.deck!.redrawPrice, (RunDeck.redraw * .7).round());
    final e = bring(g, FoeJob.sprayer, 210)
      ..position = g.position + const Offset(0, -110)
      ..step = 1
      ..act = 99;
    g.crystals.clear();
    g.choices = [];
    final before = g.deck!.kibble + g.deck!.kibbleRest;
    expect(g.pounceTo(e.position + const Offset(0, -140)), isTrue);
    var most = 0.0;
    quiet(
      g,
      .6,
      until: () {
        for (final c in g.crystals) {
          most = math.max(most, ExperienceCrystal.valueOf(c));
        }
        return false;
      },
    );
    final gained = g.deck!.kibble + g.deck!.kibbleRest - before;
    expect(math.max(gained / .035, most), greaterThan(20));
  });

  test('야광 lights the night and dazzles', () async {
    final plain = await sortie([], night: true);
    final g = await sortie([ChickJob.glow], night: true);
    expect(g.nightSight, greaterThan(plain.nightSight * 1.5));
    final e = bring(g, FoeJob.sprayer, 60, 100);
    g.pounceTo(g.position + const Offset(0, -80));
    quiet(g, .1);
    expect(e.stun, greaterThan(.3));
    expect(g.nightSight, greaterThan(1000));
  });

  test('흉내 pounces after the cat, and its paws are ready sooner', () async {
    final g = await sortie([ChickJob.copycat]), plain = await sortie([]);
    final e = bring(g, FoeJob.sprayer, 210)
      ..position = g.position + const Offset(0, -110)
      ..step = 1
      ..act = 99;
    final to = e.position + const Offset(0, -90);
    g.pounceTo(to);
    plain.pounceTo(plain.position + const Offset(0, -200));
    quiet(g, .12);
    final once = e.hp;
    quiet(g, .5);
    expect(e.hp, lessThan(once), reason: 'the chick bit it as well');
    quiet(plain, .62);
    expect(g.pounces, greaterThan(plain.pounces));
    quiet(g, 1);
    expect(g.squad.tail.single.trip, isNull);
  });

  test('raised and trained chicks help more and rest less', () async {
    Future<double> rest(ChickLoadout spec, {int trained = 0}) async {
      final g = await house(2, chicks: [spec]);
      g
        ..seatChicks()
        ..squad.trained = trained;
      quiet(g, .1);
      g.squad.tail.single.rest = 0;
      g.danger(g.position + const Offset(0, -150), math.pi / 2, 100);
      quiet(g, .05);
      return g.squad.tail.single.rest;
    }

    final kind = ChickJob.grumpy.index;
    final young = await rest(ChickLoadout(kind));
    expect(young, closeTo(6, .1));
    final grown = await rest(ChickLoadout(kind, level: 40, rank: 5));
    expect(grown, lessThan(young * .7));
    expect(grown, greaterThan(young * .4));
    expect(await rest(ChickLoadout(kind), trained: 1), closeTo(4, .1));
  });

  test('two go along: a third takes the place of the first', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Profile.load();
    for (var i = 0; i < petNames.length; i++) {
      p.petLevels[i] = 1;
    }
    p.deployedChicks
      ..clear()
      ..addAll([0, 1]);
    expect(p.toggleDeployChick(6), isTrue);
    expect(p.deployedChicks, [1, 6]);
    expect(p.toggleDeployChick(1), isTrue);
    expect(p.deployedChicks, [6]);
    // an older save: active pet 1 with helper 2, three kinds only
    await p.save();
    final prefs = await SharedPreferences.getInstance();
    final old = jsonDecode(
      prefs.getString(Profile.storageKey)!,
    ) as Map<String, dynamic>;
    final content = old['content'] as Map<String, dynamic>;
    content
      ..remove('deployedChicks')
      ..['petLevels'] = [1, 3, 2]
      ..['activePet'] = 1
      ..['assistingPets'] = [2];
    await prefs.setString(Profile.storageKey, jsonEncode(old));
    final back = await Profile.load();
    expect(back.petLevels.length, petNames.length);
    expect(back.deployedChicks, [1, 2]);
    // and one from when six went along: all are kept, two still go
    content
      ..['petLevels'] = List.filled(9, 4)
      ..['deployedChicks'] = [5, 3, 0, 1, 2, 4];
    await prefs.setString(Profile.storageKey, jsonEncode(old));
    final six = await Profile.load();
    expect(six.petLevels, List.filled(9, 4));
    expect(six.deployedChicks, [5, 3]);
    p.dispose();
    back.dispose();
    six.dispose();
  });

  test('a rescue ticket brings home the next missing chick kind', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Profile.load();
    p.petEggs = 2;
    final before = p.petLevels.where((l) => l > 0).length;
    expect(p.rescuePet(), isTrue);
    expect(p.petLevels.where((l) => l > 0).length, before + 1);
    p.dispose();
  });

  Future<Profile> ready(WidgetTester t, int stage) async {
    SharedPreferences.setMockInitialValues({});
    late Profile p;
    await t.runAsync(() async {
      await (FontLoader(
        'Mulmaru',
      )..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'))).load();
      p = await Profile.load();
      await RasterAssets.load();
      await GameArt.loadBattle();
      await FlightSceneArt.ensureHouse(stage);
    });
    return p
      ..onboarded = true
      ..soundEnabled = false
      ..updateControls(const ControlPreferences(followTouch: true));
  }

  Future<void> show(WidgetTester t, Profile p, Widget home) async {
    final app = ShootingstarApp(
      profile: p,
    ).build(t.element(find.byType(View).first)) as MaterialApp;
    await t.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          theme: app.theme,
          debugShowCheckedModeBanner: false,
          home: home,
        ),
      ),
    );
  }

  Future<void> save(WidgetTester t, String name) async {
    if (shots == null) return;
    await t.runAsync(() async {
      final box = t.firstRenderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shot')),
      );
      final image = await box.toImage(pixelRatio: 1.5);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  for (final (i, pair) in const [
    [ChickJob.deliver, ChickJob.nurse],
    [ChickJob.scout, ChickJob.grumpy],
    [ChickJob.sleepy, ChickJob.cheer],
    [ChickJob.tinker, ChickJob.glow],
    [ChickJob.copycat, ChickJob.scout],
  ].indexed) {
    testWidgets('on the screen: ${pair.first.name}, ${pair.last.name}', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 779);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final stage = const [2, 3, 2, 5, 3][i], night = i == 3;
      final p = await ready(t, stage);
      late GameEngine g;
      await t.runAsync(() async {
        g = await house(
          stage,
          night: night,
          chicks: [for (final j in pair) ChickLoadout(j.index)],
        );
      });
      g
        ..developerInvincible = i != 0
        ..seatChicks();
      await show(t, p, BattleScreen(profile: p, engineFactory: () => g));
      Future<void> frames(int n) async {
        for (var k = 0; k < n; k++) {
          await t.pump(const Duration(milliseconds: 16));
        }
      }

      await frames(4);
      final field = t.getRect(find.byKey(const Key('battle-touch-field')));
      Offset on(Offset at) =>
          field.topLeft + (at - g.camera) * (field.width / 420);
      final hand = await t.startGesture(field.center + const Offset(30, 90));
      await frames(10);
      await hand.moveTo(field.center + const Offset(0, 170));
      await frames(40);
      g.enemies.clear();
      for (final c in g.squad.tail) {
        c.rest = 0;
      }
      final cat = g.position - g.screenOrigin;
      Foe put(FoeJob job, Offset at) {
        final e = g.hire(job, at.dx)
          ..position = g.screenOrigin + at
          ..step = 1
          ..act = 1.2;
        e.hp = e.maxHp = 900;
        g.enemies.add(e);
        return e;
      }

      put(FoeJob.sprayer, const Offset(300, 200)).act = .3;
      put(FoeJob.sprayer, const Offset(110, 230)).act = .5;
      final thief = put(FoeJob.thief, cat + const Offset(120, -260))
        ..step = 2
        ..prey = (g.keeps[2]..state = KeepState.carried);
      if (i == 0) {
        g.keeps[0]
          ..state = KeepState.falling
          ..position = g.screenOrigin + const Offset(90, 330);
      }
      await frames(24);
      await save(t, 'chick$i-0');
      await frames(26);
      await save(t, 'chick$i-1');
      if (i == 0) expect(g.squad.done[ChickJob.deliver], 1);
      await hand.up();
      await frames(4);
      final aim = i == 3
          ? thief.position
          : g.position + const Offset(-60, -190);
      final other = await t.startGesture(on(aim));
      await frames(1);
      expect(g.pouncesMade, 1);
      await frames(12);
      await save(t, 'chick$i-2');
      await frames(14);
      await save(t, 'chick$i-3');
      await frames(24);
      await save(t, 'chick$i-4');
      if (i == 1) {
        for (
          var k = 0;
          k < 900 && !g.sentryMarks.any((m) => m.near < .6);
          k++
        ) {
          g.enemies.clear();
          if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.first.id);
          await frames(1);
        }
        expect(g.sentryMarks, isNotEmpty);
        await frames(8);
        await save(t, 'chick$i-5');
      }
      for (final j in pair) {
        if (j != ChickJob.tinker) expect(g.squad.done[j], isNotNull);
      }
      await other.up();
      await frames(2);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });
  }

  for (final height in const [639.0, 720.0, 779.0, 800.0]) {
    testWidgets('the nest tells both jobs of all nine $height', (t) async {
      t.view.physicalSize = Size(360, height);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = await ready(t, 0);
      for (var i = 0; i < petNames.length; i++) {
        p.petLevels[i] = 1;
      }
      await show(t, p, Scaffold(body: ContentHub(profile: p, initialPage: 2)));
      for (final job in ChickJob.values) {
        await t.tap(find.byKey(ValueKey('pet-slot-${job.index}')));
        await t.pump(const Duration(milliseconds: 400));
        for (final line in [job.always, job.onPounce]) {
          expect(find.text(line), findsOneWidget);
          final text = t.renderObject<RenderParagraph>(find.text(line));
          expect(text.didExceedMaxLines, isFalse, reason: line);
        }
        if (job.index % 4 == 0) {
          await save(t, 'nest${height.round()}-${job.index}');
        }
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      p.dispose();
    });
  }
}
