import 'ui_actions.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/profile.dart';
import 'package:shootingstar/game/engine.dart';
import 'package:shootingstar/main.dart';
import 'package:shootingstar/ui/battle.dart';
import 'package:shootingstar/ui/home.dart';
import 'package:shootingstar/ui/game_ui.dart';

void main() {
  for (final size in [const Size(360, 639), const Size(360, 800)]) {
    testWidgets(
      'three skill cards pause the run and apply a real choice at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final p = await Profile.load();
        // Static layout fixtures opt out of ambient lobby motion.
        p.reducedEffects = true;
        p.onboarded = true;
        p.soundEnabled = false;
        final game = GameEngine(
          stageIndex: 0,
          shipIndex: 0,
          attackLevel: 0,
          hullLevel: 0,
          magnetLevel: 0,
          equipmentIndex: 0,
          seed: 17,
        );
        game.choices = const [
          UpgradeChoice('gun', '펄스 블래스터', '기체 전방의 주포를 강화합니다.', 'gun'),
          UpgradeChoice(
            'missile',
            '추적 로켓',
            '강한 적을 추적하는 범위 폭발을 추가합니다.',
            'missile',
          ),
          UpgradeChoice('attack', '고출력 탄두', '모든 무기의 피해량을 높입니다.', 'attack'),
        ];
        await tester.pumpWidget(ShootingstarApp(profile: p));
        await settleScreen(tester);
        Navigator.of(tester.element(find.byType(HomeScreen))).push<void>(
          MaterialPageRoute(
            builder: (_) => BattleScreen(profile: p, engineFactory: () => game),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final before = game.elapsed;
        await tester.pump(const Duration(milliseconds: 800));
        expect(game.elapsed, before);
        final cards = [
          for (final id in ['gun', 'missile', 'attack'])
            tester.getRect(find.byKey(Key('upgrade-$id'))),
        ];
        expect(cards[0].left, cards[1].left);
        expect(cards[0].bottom, lessThanOrEqualTo(cards[1].top));
        expect(cards[1].bottom, lessThanOrEqualTo(cards[2].top));
        expect(cards[2].right, lessThanOrEqualTo(size.width));
        expect(tester.takeException(), isNull);
        // the first touch only looks, the second takes the card
        await tester.tap(find.byKey(const Key('upgrade-missile')));
        await tester.pump(const Duration(milliseconds: 32));
        await tester.tap(find.byKey(const Key('upgrade-missile')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2100));
        expect(game.upgrades['missile'], 1);
        expect(game.choices, isEmpty);
        await tester.pump(const Duration(milliseconds: 32));
        expect(game.elapsed, greaterThan(before));
        // The choice is run-local; the permanent inventory and currency survive.
        expect(p.credits, 150);
        expect(p.inventory.length, 6);
        await tester.pumpWidget(const SizedBox());
        p.dispose();
      },
    );
  }

  testWidgets(
    'bottom supply tab spends one ticket and preserves the item on reload',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final p = await Profile.load();
      // Static layout fixtures opt out of ambient lobby motion.
      p.reducedEffects = true;
      await tester.pumpWidget(ShootingstarApp(profile: p));
      await settleScreen(tester);
      await tester.tap(find.text('상점'));
      await settleScreen(tester);
      // v12.4+: the gear ticket opens the weapon part supply (a module).
      final owned = p.shipModules.owned.keys.toSet();
      await tapUi(tester, find.bySemanticsLabel('무기 파츠 보급 상세'));
      final open = find.widgetWithText(GameActionButton, '무기 파츠 보급 열기');
      await revealUi(tester, open);
      await settleScreen(tester);
      await tester.tap(open);
      await settleScreen(tester);
      expect(p.gearKeys, 0);
      final earned = p.shipModules.owned.keys.toSet().difference(owned);
      expect(earned, hasLength(1));
      final restored = await Profile.load();
      expect(restored.gearKeys, 0);
      expect(restored.shipModules.owned.keys, containsAll(earned));
      expect(restored.credits, p.credits);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      p.dispose();
      restored.dispose();
    },
  );
}
