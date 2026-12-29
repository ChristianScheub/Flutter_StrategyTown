import 'package:flutter_city_frontend/widgets/building_level_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

Building at(BuildingType t, {int level = 1}) {
  var b = Building.create(t, const Position(x: 0, y: 0), ownerID: 'player');
  for (var l = 1; l < level; l++) {
    b = b.upgrade();
  }
  return b;
}

void main() {
  test('the upgrade says what it brings', () {
    expect(BuildingLevelText.next(at(BuildingType.harbour, level: 2)), 'Boats 5% → 10% cheaper');
    expect(BuildingLevelText.next(at(BuildingType.barracks)), 'Training 0% → 6% cheaper');
    expect(BuildingLevelText.next(at(BuildingType.airfield)), 'Seats 8 → 9 · own flak from level 8');
    expect(BuildingLevelText.next(at(BuildingType.airfield, level: 2)), 'Seats 9 → 10 · own flak from level 8');
    expect(BuildingLevelText.next(at(BuildingType.masonsLodge)), 'Stone and iron +15% → +20%');
    expect(BuildingLevelText.next(at(BuildingType.farm)), isNull);
  });

  test('at the highest level: no upgrade, what it gives', () {
    final mill = at(BuildingType.mill, level: 3);
    expect(BuildingLevelText.next(mill), isNull);
    expect(BuildingLevelText.maxLevel(mill), 'Max level (3)');
    expect(BuildingLevelText.now(mill), 'Food +25% (the best 3 count)');
    final harbour = at(BuildingType.harbour, level: 10);
    expect(BuildingLevelText.maxLevel(harbour), 'Max level (10)');
    expect(BuildingLevelText.now(harbour), 'Boats trained here 45% cheaper');
    expect(BuildingLevelText.maxLevel(at(BuildingType.farm, level: 20)), isNull);
  });

  test('library, university, market, dam and warehouse: no upgrades', () {
    for (final t in [
      BuildingType.library,
      BuildingType.university,
      BuildingType.market,
      BuildingType.dam,
      BuildingType.warehouse,
    ]) {
      expect(BuildingLevelText.maxLevel(at(t)), 'No upgrades', reason: '$t');
      expect(BuildingLevelText.next(at(t)), isNull, reason: '$t');
    }
  });
}
