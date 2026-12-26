import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/cat_gear.dart';
import 'package:shootingstar/data/guardian_quests.dart';
import 'package:shootingstar/data/part_kit.dart';
import 'package:shootingstar/data/profile.dart';

void main() {



  test('v12.11: shield devices of an old save leave with a full refund', () {
    final back = CatGearState.restore({
      'items': [
        {'id': 90, 'set': 'night', 'slot': 'shield', 'rarity': 2, 'level': 6},
        {'id': 91, 'set': 'sunshine', 'slot': 'shield', 'rarity': 0},
      ],
      'equipped': {'shield': 90},
    });
    expect(back.items.any((i) => i.id >= 90), isFalse);
    expect(back.retiredShields, 2);
    // all churu spent on levels 1..5 plus the base salvage, both pieces
    var spent = 0;
    for (var l = 1; l < 6; l++) {
      spent += 40 + 18 * l * 3;
    }
    expect(back.retiredChuru, (20 + 60 + spent) + 20);
    // star dust: base 4 + the level-4 upgrade's 6, plus the common's 1
    expect(back.retiredStardust, 4 + 6 + 1);
  });


  test('achievement targets grow and every fifth tier pays star dust', () {
    final a1 = achievementFor(GuardianStat.kills, 1),
        a2 = achievementFor(GuardianStat.kills, 2);
    expect(a2.target, greaterThan(a1.target));
    expect(
      achievementFor(GuardianStat.flights, 5).reward.stardust,
      greaterThan(achievementFor(GuardianStat.flights, 4).reward.stardust + 5),
    );
  });

  test('profile: raising a place, story and achievement claims', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Profile.load();
    p.credits = 10000;
    p.blueprints = 100;
    expect(p.raisePlace(KitPlace.nose), isTrue);
    expect(p.kit.level(KitPlace.nose), 2);
    expect(p.guardianStat(GuardianStat.gearUpgrades), 1);
    // story step 1 needs one sortie
    expect(p.claimStory(), isNull);
    p.runs = 1;
    expect(p.claimStory(), isNotNull);
    expect(p.quests.storyStep, 1);
    p.runs = 3;
    expect(p.claimAchievement(GuardianStat.flights), isNotNull);
    expect(p.quests.achievementTier[GuardianStat.flights], 2);
    final saved = p.exportProgress();
    expect((saved['kit'] as Map)['levels'], containsPair('nose', 2));
    expect((saved['quests'] as Map)['storyStep'], 1);
  });
}
