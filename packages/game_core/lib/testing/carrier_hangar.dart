// Small worlds and helpers of the tests (`carrier_hangar_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// A unit of [type] with a fixed [id], so that the order of the ids is the one the test says.
Unit unit(UnitType type, String id, int x, int y, [String owner = 'a']) =>
    UnitFactory.createUnit(type, pos(x, y), ownerID: owner).copyWith(id: id);

/// Players a and b at war; a has [navy] levels of the navy mastery. [units] and [buildings] stand where the test says (b has a city far away).
GameState world({List<Unit> units = const [], List<Building> buildings = const [], int navy = 0, int turn = 5}) {
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        playerManager: PlayerManager(players: {
          for (final id in ['a', 'b']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
        }),
        currentPlayerId: 'a',
        turn: turn,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(-300, 0), ownerID: 'a'),
          Building.create(BuildingType.cityCenter, pos(300, 0), ownerID: 'b'),
          ...buildings,
        ],
        research: {'a': PlayerResearch(mastery: {if (navy > 0) MasteryLine.navy: navy}), 'b': const PlayerResearch()},
      );
  var res = ResourcesCollection.empty();
  for (final t in ResourceType.values) {
    res = res.add(t, 100000);
  }
  s = s.updatePlayerResources('a', res);
  return s;
}
