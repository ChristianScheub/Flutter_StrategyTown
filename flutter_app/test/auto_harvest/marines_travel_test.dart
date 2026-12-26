import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/march_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

/// A field of grass with the sea from x = 12 on.
TileMap _coast() => testMap(tiles: [for (var x = 12; x < 24; x++) for (var y = 0; y < 24; y++) water(x, y)]);

void main() {
  test('an attack order from the sea goes ashore to strike', () {
    final marine = unitAt(UnitType.marines, 14, 12, id: 'm');
    final city = Building.create(BuildingType.cityCenter, const Position(x: 11, y: 12), ownerID: 'ai_player');
    final s = world(_coast(), [marine], buildings: [city], war: true);
    final tile = AutoTravelService.assaultTile(s, marine, city)!;
    expect(SwimRules.isOpenWater(s, tile), isFalse);
  });

  test('a march with others does not send the marines alone over the sea', () {
    // A bay between the start and the goal: round it on land, or across.
    final map = testMap(tiles: [for (var x = 5; x < 9; x++) for (var y = 0; y < 18; y++) water(x, y)]);
    final marine = unitAt(UnitType.marines, 4, 6, id: 'a');
    final truck = unitAt(UnitType.motorizedInfantry, 4, 6, id: 'b');
    var s = world(map, [marine, truck]);
    const goal = Position(x: 10, y: 6);
    for (var i = 0; i < 4; i++) {
      s = MarchService.plan(s, 'player', ['a', 'b'], goal).state.nextTurn().copyWith(currentPlayerId: 'player');
      final at = GameState.unitById(s.units, 'a')!.position;
      expect(SwimRules.isOpenWater(s, at), isFalse, reason: 'round $i: $at');
    }
  });

  test('a step onto own water counts as cheap as the game takes it', () {
    final marine = unitAt(UnitType.marines, 11, 12, id: 'm').copyWith(actionsLeft: 0, halfPoint: true);
    expect(AutoTravelService.turnEnds(marine, 1, costs: [-1]), [0]);
    expect(AutoTravelService.turnEnds(marine, 2, costs: [-1, -2]), [0, 1]);
  });
}
