import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/art/dot_screen.dart';
import 'package:shootingstar/art/ship_sprite_art.dart';
import 'package:shootingstar/data/nine_lives.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/l10n/app_language.dart';
import 'package:shootingstar/ui/account_screen.dart';
import 'package:shootingstar/ui/arcade_home_widgets.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/campaign_selector.dart';
import 'package:shootingstar/ui/snack_truck.dart';
import 'package:shootingstar/ui/collection_screen.dart';
import 'package:shootingstar/ui/chick_room.dart';
import 'package:shootingstar/ui/favor_board.dart';
import 'package:shootingstar/ui/control_settings_screen.dart';
import 'package:shootingstar/ui/flight_history_screen.dart';
import 'package:shootingstar/ui/letter.dart';
import 'package:shootingstar/ui/progress_backup_screen.dart';
import 'package:shootingstar/ui/prologue_screen.dart';
import 'package:shootingstar/ui/reward_popup.dart';
import 'package:shootingstar/ui/round_screen.dart';
import 'package:shootingstar/data/contest.dart';
import 'package:shootingstar/ui/settings_screen.dart';
import 'package:shootingstar/data/day_favors.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/ui/cat_tower_screen.dart';
import 'package:shootingstar/ui/hangar_screen.dart';
import 'package:shootingstar/ui/part_box.dart';
import 'package:shootingstar/ui/nap_sheet.dart';
import 'package:shootingstar/ui/ship_hangar.dart';
import 'package:shootingstar/ui/supporter_screen.dart';

import 'package:shootingstar/data/cloud_sync.dart';
import 'package:shootingstar/services/commerce_controller.dart';
import 'package:shootingstar/services/commerce_platform.dart';

import 'commerce_test.dart' show FixtureApi, FixturePlatform, flush;
import 'dot_screen_test.dart' show DotTestBinding, smoothDots;

class _PricedStore extends FixturePlatform {
  @override
  Future<Map<String, StoreProduct>> products(Set<String> ids) async => {
    for (final id in ids) id: StoreProduct(id, r'$0.99'),
  };
}

/// Opens the game's other screens on the dot screen. With `PIXEL_SHOTS` set
/// each one is saved there as `ui-<name>.png` for a look.
void main() {
  DotTestBinding();
  final shots = Platform.environment['PIXEL_SHOTS'];
  final only = Platform.environment['PIXEL_ONLY']?.split(',');
  // another phone: PIXEL_TALL=639
  final tall = double.parse(Platform.environment['PIXEL_TALL'] ?? '780');
  final wide = double.parse(Platform.environment['PIXEL_WIDE'] ?? '360');
  // the phone's own bars, above and below: a clock and three buttons
  final bars = [
    for (final v in (Platform.environment['PIXEL_BARS'] ?? '32,48').split(','))
      double.parse(v),
  ];

  testWidgets('screens, popups and the battle lie on whole dots', (
    tester,
  ) async {
    tester.view.physicalSize = Size(wide * 3, tall * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = tester.view.viewPadding = FakeViewPadding(
      top: bars[0] * 3,
      bottom: bars[1] * 3,
    );
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    if (Platform.environment['PIXEL_LANG'] case final code?) {
      await AppLanguage.instance.select(code);
    }
    final font = FontLoader('Mulmaru')
      ..addFont(rootBundle.load('assets/fonts/Mulmaru.ttf'));
    late Profile p;
    await tester.runAsync(() async {
      await font.load();
      p = await Profile.load();
    });
    p
      ..runs = 9
      ..credits = 4321;
    for (var i = 0; i < 6; i++) {
      p.clearedStages.add(i);
      p.cycleClears.add(i);
      p.stars.record(i, const [7, 7, 5, 7, 3, 1][i]);
    }
    p.stars.record(0, 6, night: true);
    p.clearedChallenges.add(0);
    p.clearedStages.addAll([13, 14]);
    // a box that has been rummaged in for a while
    for (final (id, n) in const [
      ('nose:sunshine@0', 2), ('vulcan@1', 3), ('laser@2', 1), ('fish@0', 1), //
      ('wings:bloom@1', 2), ('paw@3', 1), ('shield@0', 4), ('zap@0', 2),
      ('engines:night@2', 3), ('yarn@1', 1), ('crescent@4', 1),
    ]) {
      p.kit.add(KitPiece.of(id)!, n);
    }
    p.memories
      ..prints[0] = 2
      ..pieces[0] = 12
      ..pieces[1] = 1;
    p.lives
      ..graceUntil = 0
      ..fullAt = p.lifeClock + NineLives.each * 3 ~/ 2;
    p.kit
      ..tower = 7
      ..levels[KitPlace.nose] = 4;
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: ShootingstarApp(profile: p),
      ),
    );

    Future<void> settle([int beats = 6]) async {
      for (var i = 0; i < beats; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    final squeezed = <String>[], crooked = <String>{}, covered = <String>{};

    /// Buttons and words that lie under the phone's own bars.
    void underBars(String name) {
      final clear = Rect.fromLTRB(0, bars[0], wide, tall - bars[1]);
      void look(Finder finder, String Function(Widget) what) {
        for (final e in finder.evaluate()) {
          final box = e.renderObject;
          if (box is! RenderBox || !box.hasSize || box.size.isEmpty) continue;
          var at = Offset.zero & box.size;
          // what a list has scrolled away is not on the screen
          for (RenderObject o = box; o.parent is! RenderView; o = o.parent!) {
            final up = o.parent!, turn = Matrix4.identity();
            final clip = up.describeApproximatePaintClip(o);
            up.applyPaintTransform(o, turn);
            at = MatrixUtils.transformRect(turn, at);
            if (clip != null) at = at.intersect(clip);
            if (at.isEmpty) break;
          }
          // a whole-screen touch area is no button
          if (at.isEmpty ||
              at.height > tall * .5 ||
              !at.overlaps(Offset.zero & Size(wide, tall))) {
            continue;
          }
          final low = at.bottom - clear.bottom, high = clear.top - at.top;
          if (low > 1 || high > 1) {
            covered.add(
              '$name ${what(e.widget)} '
              '${low > 1 ? '아래 ${low.round()}' : '위 ${high.round()}'}',
            );
          }
        }
      }

      look(
        find.byWidgetPredicate(
          (w) =>
              w is GestureDetector && w.onTap != null ||
              w is InkResponse && w.onTap != null,
        ),
        (w) => '버튼 ${w.key ?? w.runtimeType}',
      );
      look(
        find.byType(RichText),
        (w) => '글자 "${(w as RichText).text.toPlainText()}"',
      );
    }

    Future<void> shot(String name) async {
      underBars(name);
      await tester.runAsync(() async {
        final box = tester.firstRenderObject<RenderRepaintBoundary>(
          find.byKey(const Key('shot')),
        );
        final image = await box.toImage(pixelRatio: 3);
        // other widths stretch the dots to fill the phone
        if (wide == 360 && tall - bars[0] - bars[1] >= 639) {
          expect(await smoothDots(image, 4), 0, reason: name);
        }
        if (shots != null) {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/ui-$name.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        }
      });
      for (final s in {
        for (final (w, k, y) in DotCanvas.squeezed)
          if (k < .97)
            '$name y${y.round()} w${w.round()} x${k.toStringAsFixed(2)}',
      }) {
        squeezed.add(s);
      }
      DotCanvas.squeezed.clear();
      for (final (w, y) in DotCanvas.offGrid) {
        final text = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .where((r) => (r.getMaxIntrinsicWidth(1e9) - w).abs() < .2)
            .map((r) => r.text.toPlainText())
            .firstOrNull;
        crooked.add('$name ${text ?? 'y${y.round()} w$w'}');
      }
      DotCanvas.offGrid.clear();
    }

    await settle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    bool wanted(String name) => only == null || only.contains(name);
    // a tab of the lobby: its own bar below, the currencies above
    Widget tab(Widget child, {bool header = false}) => Column(
      children: [
        if (header) SizedBox(height: bars[0] + 56),
        Expanded(
          child: MediaQuery.removePadding(
            context: nav.context,
            removeTop: header,
            removeBottom: true,
            child: child,
          ),
        ),
        FlightNavigation(selected: 0, onSelect: (_) {}),
      ],
    );
    Future<void> page(String name, Widget Function() build) async {
      if (!wanted(name)) return;
      nav.push(
        MaterialPageRoute<void>(builder: (_) => Material(child: build())),
      );
      await settle(3);
      DotCanvas.squeezed.clear();
      await settle(3);
      await shot(name);
      nav.pop();
      await settle(2);
    }

    if (wanted('lobby')) {
      p.lastPatrol = DateTime.now().millisecondsSinceEpoch - 5 * 3600 * 1000;
      for (final (n, stage, night) in const [
        (0, 1, false), (1, 2, false), (2, 0, true), (3, 6, false), //
      ]) {
        p.selectStage(stage, night: night);
        await settle(6);
        DotCanvas.squeezed.clear();
        await settle(1);
        await shot('lobby$n');
      }
    }
    for (final (name, night) in const [('shop', false), ('nest', true)]) {
      if (!wanted('tab-$name')) continue;
      p.selectStage(0, night: night);
      await tester.tap(find.text(tr(name == 'shop' ? '상점' : '둥지')).last);
      await settle(6);
      await shot('tab-$name');
      await tester.tap(find.text(tr('동네')).last);
      await settle(3);
    }
    if (wanted('houses')) {
      // as the lobby opens it
      unawaited(
        showModalBottomSheet<void>(
          context: nav.context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => CampaignSelector(profile: p),
        ),
      );
      await settle();
      await shot('houses');
      nav.pop();
      await settle(2);
    }
    await page('gear', () => HangarPage(profile: p));
    await page('tower', () => tab(CatTowerScreen(profile: p), header: true));
    await page('box', () => tab(SnackTruck(profile: p)));
    await page(
      'box-open',
      () => PartBoxShow(
        found: [
          for (final id in const ['nose:night@0', 'laser@1', 'paw@3'])
            KitPiece.of(id)!,
        ],
      ),
    );
    await page(
      'box-open-10',
      () => PartBoxShow(
        found: () {
          final kit = PartKit.starter(), rng = math.Random(5);
          return [for (var i = 0; i < 10; i++) ...kit.open(rng)];
        }(),
      ),
    );
    for (final (n, rescued, aboard) in const [
      (0, [1, 0, 0, 0, 0, 0, 0, 0, 0], [0]),
      (1, [4, 2, 1, 7, 1, 1, 0, 0, 0], [0, 3]),
      (2, [8, 3, 5, 9, 22, 2, 4, 6, 1], [4, 6]),
    ]) {
      p.nest.rescued.setAll(0, rescued);
      p.deployedChicks = [...aboard];
      p.selectStage(0, night: n == 2);
      await page('chicks$n', () => tab(ChickRoom(profile: p)));
    }
    await page('hangar', () => ShipHangar(profile: p));
    await page('nap', () => NapSheet(profile: p));
    for (final (n, done, paid) in const [
      (0, [1, 34, 0], [true, false, false]),
      (1, [1, 100, 0], [false, false, false]),
      (2, [1, 100, 1], [true, true, true]),
    ]) {
      p.favors
        ..day = p.dayKey
        ..today = [Favor.whole, Favor.chase, Favor.merge]
        ..done = [...done]
        ..paid = [...paid];
      await page(
        'favor$n',
        () => FavorBoard(profile: p, onFly: () {}, onHangar: () {}),
      );
    }
    p.favors
      ..today = [Favor.yarn, Favor.night, Favor.turf]
      ..done = [4, 0, 0]
      ..paid = [false, false, false];
    await page(
      'favor3',
      () => FavorBoard(profile: p, onFly: () {}, onHangar: () {}),
    );
    for (final (n, best, table) in const [
      (0, 0, null),
      (1, 17, null),
      (2, 17, 2),
      (3, 17, 38),
    ]) {
      p.page(p.hours)
        ..best = best
        ..record = best == 0 ? 0 : 24;
      await page(
        'round$n',
        () => RoundScreen(
          profile: p,
          onFly: () async {},
          contest: Contest(null)
            ..table = table == null
                ? null
                : ContestTable(
                    [
                      for (var i = 0; i < 8; i++)
                        ContestRow(
                          const ['나비집사', '골목대장', '치즈가좋아요치즈', 'Mimi'][i % 4],
                          41 - i * 6,
                          i % 3,
                          me: i + 1 == table,
                        ),
                    ],
                    place: table,
                    count: 52,
                  ),
        ),
      );
    }
    p.page(p.hours).best = 0;
    for (final (n, best) in const [(0, 0), (1, 32150)]) {
      p.page(p.giant).best = best;
      await page(
        'giant-room$n',
        () => RoundScreen(
          profile: p,
          giant: true,
          onFly: () async {},
          contest: Contest(null)
            ..table = best == 0
                ? null
                : ContestTable(
                    [
                      for (var i = 0; i < 8; i++)
                        ContestRow(
                          const ['나비집사', '골목대장', '치즈가좋아요치즈', 'Mimi'][i % 4],
                          148200 - i * 17350,
                          i % 3,
                        ),
                    ],
                    place: 12,
                    count: 52,
                  ),
        ),
      );
    }
    p.page(p.giant).best = 0;
    await page('mail', () => Mailbox(profile: p));
    if (wanted('mail-none')) {
      p.openMail([for (final m in p.letters) m.id]);
      await page('mail-none', () => Mailbox(profile: p));
    }
    await page('codex', () => CollectionScreen(profile: p));
    await page('account', () => AccountScreen(profile: p));
    await page('backup', () => ProgressBackupScreen(profile: p));
    await page('controls', () => ControlSettingsScreen(profile: p));
    await page('history', () => FlightHistoryScreen(profile: p));
    await page('supporter', () => SupporterScreen(profile: p));
    await page('story', () => const PrologueScreen());
    if (wanted('settings')) {
      showFlightSettings(nav.context, p, guide: true);
      await settle();
      await shot('settings');
      nav.pop();
      await settle(2);
    }
    for (final (name, open) in [
      ('letter', () => showLetter(nav.context)),
      ('privacy', () => showPrivacy(nav.context, p)),
    ]) {
      if (!wanted(name)) continue;
      open();
      await settle();
      await shot(name);
      nav.pop();
      await settle(2);
    }
    // popups and tabs reached by a tap: (name, page, taps)
    Future<void> tapped(
      String name,
      Widget Function() build,
      List<Finder> taps,
    ) async {
      if (!wanted(name)) return;
      nav.push(
        MaterialPageRoute<void>(builder: (_) => Material(child: build())),
      );
      await settle(4);
      for (final at in taps) {
        await tester.tap(at.first);
        await settle(5);
      }
      DotCanvas.squeezed.clear();
      await settle(2);
      await shot(name);
      nav.popUntil((route) => route.isFirst);
      await settle(3);
    }

    await tapped('hangar2', () => ShipHangar(profile: p), [
      find.byKey(const ValueKey('ship-slot-1')),
    ]);
    if (wanted('stamp')) {
      nav.push(MaterialPageRoute<void>(builder: (_) => ShipHangar(profile: p)));
      await settle(4);
      ShipSpriteArt.moving = true;
      addTearDown(() => ShipSpriteArt.moving = null);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.byKey(const ValueKey('cat-stamp-0')));
      await tester.pump();
      for (var i = 0; i < 16; i++) {
        await shot('stamp-${'$i'.padLeft(2, '0')}');
        await tester.pump(const Duration(milliseconds: 90));
      }
      ShipSpriteArt.moving = null;
      nav.pop();
      await settle(2);
    }
    p.nest.rescued.setAll(0, const [4, 2, 1, 7, 1, 1, 0, 0, 0]);
    p.deployedChicks = [0, 3];
    p.selectStage(0, night: false);
    await tapped('chick-note', () => tab(ChickRoom(profile: p)), [
      find.byKey(const Key('chick-poster')),
    ]);
    await tapped('chick-called', () => tab(ChickRoom(profile: p)), [
      find.byKey(const ValueKey('chick-5')),
    ]);
    for (final ware in const [
      'fine',
      'rare',
      'starter',
      'fund',
      'monthly',
      'adPass',
    ]) {
      await tapped('truck-$ware', () => tab(SnackTruck(profile: p)), [
        find.byKey(ValueKey('ware-$ware')),
      ]);
    }
    // the counter as it looks once the store sells (App Review wants to see it)
    if (only?.contains('counter') ?? false) {
      final cloud = CloudSync(p, api: FixtureApi());
      final store = CommerceController(p, cloud, platform: _PricedStore());
      await tester.runAsync(() async {
        await store.initialize();
        await flush();
      });
      await tapped('counter', () => tab(SnackTruck(profile: p)), [
        find.byKey(const ValueKey('ware-starter')),
      ]);
      p.commerce = null;
      store.dispose();
    }
    await tapped('gear-popup', () => HangarPage(profile: p), [
      find.byKey(const Key('hangar-slot-nose')),
      find.byKey(const Key('hangar-side')),
    ]);
    await tapped('gear-spare', () => HangarPage(profile: p), [
      find.byKey(const ValueKey('hangar-piece-engines:night@2')),
    ]);
    await tapped('gear-place', () => HangarPage(profile: p), [
      find.byKey(const Key('hangar-slot-W1')),
    ]);
    await tapped('power', () => HangarPage(profile: p), [
      find.byKey(const Key('hangar-power')),
    ]);
    await tapped(
      'tower-all',
      () => tab(CatTowerScreen(profile: p), header: true),
      [find.byKey(const Key('tower-sign'))],
    );
    await tapped('weapon-popup', () => HangarPage(profile: p), [
      find.byKey(const Key('hangar-slot-W1')),
      find.byKey(const Key('hangar-side')),
    ]);
    await tapped('pause', () => BattleScreen(profile: p), [
      find.byTooltip('일시정지'),
    ]);
    await tapped('stats', () => BattleScreen(profile: p), [
      find.byTooltip('일시정지'),
      find.text('통계'),
    ]);
    if (wanted('reward')) {
      showDialog<void>(
        context: nav.context,
        builder: (_) => const RewardPopup(
          entries: [
            RewardEntry(
              '츄르',
              300,
              Icons.star,
              asset: 'assets/art/icons_v14/coin.webp',
            ),
            RewardEntry(
              '별가루',
              20,
              Icons.star,
              asset: 'assets/art/icons_v14/stardust.webp',
            ),
          ],
        ),
      );
      await settle(10);
      await shot('reward');
      nav.pop();
      await settle(2);
    }
    if (wanted('battle')) {
      nav.push(
        MaterialPageRoute<void>(builder: (_) => BattleScreen(profile: p)),
      );
      await settle(4);
      Future<void> fly(double seconds) async {
        for (var t = 0.0; t < seconds; t += .05) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      for (final (name, wait) in [
        ('battle0', .6),
        ('battle1', 1.6),
        ('battle2', 1.4),
        ('battle3', 5.0),
        ('battle4', 5.0),
        ('battle5', 4.0),
      ]) {
        await fly(wait);
        DotCanvas.squeezed.clear();
        await tester.pump(const Duration(milliseconds: 50));
        await shot(name);
      }
    }
    for (final (name, stage, night, seconds, state) in const [
      ('fight1', 1, false, 20.0, ''),
      ('fight2', 12, true, 24.0, ''),
      ('fight3', 17, false, 14.0, ''),
      ('cards', 3, false, 0.0, 'cards'),
      ('cards2', 3, false, 40.0, 'cards'),
      ('cards3', 3, false, 85.0, 'cards'),
      ('boss', 4, false, 0.0, 'boss'),
      ('deal', 3, false, 0.0, 'deal'),
      ('road', 1, false, 62.0, 'flown'),
      ('day', 1, false, 40.0, 'flown'),
      ('night', 12, true, 50.0, 'flown'),
      ('robot', 3, false, 70.0, 'robot'),
      ('arm', 0, false, 0.0, 'arm'),
      ('arm2', 0, false, 2.0, 'arm'),
      ('win', 6, false, 0.0, 'win'),
      ('win2', 2, false, 0.0, 'win'),
      ('win3', 5, true, 0.0, 'win'),
      ('lose', 0, false, 0.0, 'lose'),
      ('lose2', 4, false, 0.0, 'lose'),
      ('hours', 3, true, 20.0, ''),
      ('hours-zoom', 3, true, 0.0, 'zoom'),
      ('hours-end', 3, true, 0.0, 'end'),
      ('giant0', 3, false, 8.0, 'giant'),
      ('giant1', 3, false, 36.2, 'giant'),
      ('giant2', 3, false, 70.0, 'giant'),
      ('giant3', 3, false, 27.0, 'giant'),
      ('giant4', 3, false, 94.5, 'giant'),
      ('giant-end', 3, false, 99.0, 'giant'),
    ]) {
      if (!wanted(name)) continue;
      final g = GameEngine(
        stageIndex: stage,
        shipIndex: stage % 3,
        aircraft: p.aircraftAssembly,
        supportLevels: p.aircraftSupportLevels,
        attackLevel: 0,
        hullLevel: 0,
        magnetLevel: 0,
        equipmentIndex: -1,
        armament: p.moduleLoadout.signature,
        armamentLevel: p.moduleLoadout.airframeLevel - 1,
        challenge: night,
        sortie: name.startsWith('hours')
            ? Sortie.hours
            : name.startsWith('giant')
            ? Sortie.giant
            : Sortie.house,
        round: 7,
        chickRoster: const [ChickLoadout(0), ChickLoadout(3)],
        seed: 31,
        growth: RunGrowth.of(p.kit),
      )..viewportHeight = tall * 420 / 360;
      void run(bool Function() until, double limit) {
        for (var t = 0.0; t < limit && !until(); t += 1 / 60) {
          g.hp = g.maxHp;
          if (g.choices.isNotEmpty) g.chooseUpgrade(g.choices.first.id);
          if (g.fork?.stage == ForkStage.wait) g.steerTarget = g.forkSpot(0);
          g.update(1 / 60);
        }
      }

      switch (state) {
        case 'cards':
          run(() => false, seconds);
          for (var t = 0.0; t < 90 && g.choices.isEmpty; t += 1 / 60) {
            g.hp = g.maxHp;
            g.update(1 / 60);
          }
        // a real flight: parts and cards as the game deals them
        case 'deal':
          g.startDisassembled();
          run(() => g.choices.isEmpty && g.deck!.parts.length >= 3, 120);
          g.dealHand();
        case 'flown' || 'robot':
          g.startDisassembled();
          if (name == 'road') {
            // both signs down, the cat still between them
            run(() {
              g.steerTarget =
                  g.screenOrigin + Offset(210, g.viewportHeight * .74);
              return g.fork?.stage == ForkStage.wait;
            }, 200);
            g.position = g.steerTarget!;
          } else {
            run(() => false, seconds);
            bool busy(int foes) =>
                g.fork == null &&
                g.enemies.length >= foes &&
                g.enemies.every((e) => e.position.dy > 60);
            run(() => busy(5), 60);
            run(() => busy(4), 60);
          }
          if (state == 'robot') {
            run(() => g.ultimateReady, 300);
            run(() => g.fork == null && g.enemies.length >= 4, 60);
            expect(g.activateCommonUltimate(), isTrue);
            run(() => g.titanUp, 8);
          }
        case 'boss':
          run(() => g.enemies.any((e) => e.kind == 3), 400);
          run(() => false, 6);
        case 'arm':
          run(() => g.enemies.any((e) => e.kind == 3), 400);
          run(() => false, 4);
          g.enemies.removeWhere((e) => e.worn != null);
          for (final k in g.keeps) {
            k.state = KeepState.home;
          }
          g.boss!.hp = g.boss!.maxHp * .4;
          run(
            () => g.enemies.any(
              (e) => e.partKind == 4 && e.step == (seconds > 0 ? 2 : 0),
            ),
            6,
          );
          run(() => false, .8);
        case 'zoom':
          run(() => g.zoomies > 0, 200);
          run(() => false, 1.4);
        case 'giant':
          g.startDisassembled();
          run(() => g.finished || g.giantClock >= seconds, 300);
        case 'end':
          run(() => g.reached >= 12, 400);
          g.finished = true;
        case 'win' || 'lose':
          run(() => false, 32);
          g
            ..kills = 48
            ..finished = true
            ..victory = state == 'win'
            ..lastDamageSource = state == 'win' ? '' : '적탄';
          for (final k in g.keeps) {
            k.state = KeepState.home;
          }
          if (name == 'win2') g.keeps[1].state = KeepState.stolen;
        default:
          run(() => false, seconds);
      }
      if (Platform.environment['PIXEL_FILM'] != null) {
        ShipSpriteArt.moving = true;
        addTearDown(() => ShipSpriteArt.moving = null);
      }
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => BattleScreen(
            profile: p,
            engineFactory: () => g,
            challenge: night,
            sortie: g.sortie,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 700)),
      );
      if (Platform.environment['PIXEL_FILM'] != null) {
        for (var i = 0; i < 24; i++) {
          await shot('$name-${'$i'.padLeft(2, '0')}');
          await tester.pump(const Duration(milliseconds: 150));
        }
      }
      await settle(
        name == 'road'
            ? 5
            : const {'flown', 'robot'}.contains(state)
            ? 4
            : const {'', 'boss'}.contains(state)
            ? 2
            : 8,
      );
      DotCanvas.squeezed.clear();
      await tester.pump(const Duration(milliseconds: 30));
      await shot(name);
      nav.pop();
      await settle(2);
    }
    // ignore: avoid_print
    print('좁은 글자: ${squeezed.join(' / ')}');
    // ignore: avoid_print
    print('바 밑에 깔림:\n${covered.join('\n')}');
    // ignore: avoid_print
    print('어긋난 글자: ${crooked.join(' / ')}');
    expect(covered, isEmpty, reason: "under the phone's own bars");
    expect(crooked, isEmpty, reason: 'letters off the dot grid');
    final errors = <Object>[];
    for (Object? e; (e = tester.takeException()) != null;) {
      errors.add(e!);
    }
    // ignore: avoid_print
    print('넘침: ${errors.map((e) => e.toString().split('\n').first)}');
    await tester.pumpWidget(const SizedBox());
  });
}
