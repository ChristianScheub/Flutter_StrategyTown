import 'package:flutter_city_frontend/widgets/building_level_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  test('a producer whose next upgrade no store could pay shows "Max level"', () {
    Building camp = LumberCamp.create(Position(x: 0, y: 0), ownerID: 'p1');
    expect(BuildingLevelText.maxLevel(camp), isNull);
    while (!camp.atMaxLevel) {
      camp = camp.upgrade();
    }
    expect(BuildingLevelText.maxLevel(camp), 'Max level');
  });
}
