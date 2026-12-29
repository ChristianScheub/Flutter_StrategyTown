// Small worlds and helpers of the tests (`espionage_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/covert_crossing.dart' show me, owner, pos, world;

GameState setupSpy(Unit spy, {Set<String> known = const {}, Set<String> rival = const {'tools'}, bool library = true}) {
  final s = world(units: [spy], done: {owner: rival, me: known},
      extra: [Building.create(BuildingType.cityCenter, pos(-10, 0), ownerID: me), if (library) Building.create(BuildingType.library, pos(-9, 0), ownerID: me)]);
  var map = s.map;
  for (var x = -10; x < 0; x++) {
    map = map.withTile(Tile(position: pos(x, 0), type: TileType.grass));
  }
  return s.copyWith(map: map);
}
