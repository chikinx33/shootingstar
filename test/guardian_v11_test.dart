import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/data/cat_gear.dart';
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

  test('profile: raising a place is saved', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await Profile.load();
    p.credits = 10000;
    p.blueprints = 100;
    expect(p.raisePlace(KitPlace.nose), isTrue);
    expect(p.kit.level(KitPlace.nose), 2);
    expect(p.merges, 1);
    final saved = p.exportProgress();
    expect((saved['kit'] as Map)['levels'], containsPair('nose', 2));
    expect((saved['quests'] as Map)['gearUpgrades'], 1);
  });
}
