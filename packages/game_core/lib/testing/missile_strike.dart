// Small worlds and helpers of the tests (`missile_strike_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position at(int x, [int y = 0]) => Position(x: x, y: y);

MissileSilo silo(String owner, int x) =>
    MissileSilo(id: 'silo$owner', position: at(x), ownerID: owner);

Unit unit(UnitType type, String owner, int x) =>
    UnitFactory.createUnit(type, at(x), ownerID: owner);

Building battery(int y) =>
    CityBuilding.create(BuildingType.missileDefence, at(7, y), ownerID: 'b');

GameState world(List<Unit> units, List<Building> buildings) =>
    GameState.empty().copyWith(
      diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.war),
      playerManager: PlayerManager(players: {
        for (final id in ['a', 'b'])
          id: Player.ai(
              id: id, name: id, resources: ResourcesCollection.initial()),
      }),
      currentPlayerId: 'a',
      units: units,
      buildings: buildings,
    );
