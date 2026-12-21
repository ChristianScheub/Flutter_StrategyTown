import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position p(int x, int y) => Position(x: x, y: y);

GameState world(
    {required List<Unit> units, List<Building> buildings = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 12; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(position: p(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: buildings,
        currentPlayerId: 'player',
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
      );
}

Unit u(UnitType type, int x, int y) =>
    UnitFactory.createUnit(type, p(x, y), ownerID: 'player');
Building airfield(int x, int y) =>
    Building.create(BuildingType.airfield, p(x, y), ownerID: 'player');

void main() {
  test(
      'a transport plane loads and unloads ordinary troops only on an own runway',
      () {
    final plane = u(UnitType.transportPlane, 0, 0);
    final soldier = u(UnitType.soldierTroop, -1, 0);
    var s = world(units: [plane, soldier]);
    expect(NavalRules.embark(s, 'player', soldier.id, plane.id).error,
        ActionError.noRunway);
    s = world(
        units: [plane, soldier], buildings: [airfield(0, 0), airfield(0, 1)]);
    final loaded = NavalRules.embark(s, 'player', soldier.id, plane.id);
    expect(loaded.ok, isTrue);
    expect(
        NavalRules.disembark(loaded.state, 'player', soldier.id, p(1, 0)).error,
        ActionError.noRunway);
    final landed =
        NavalRules.disembark(loaded.state, 'player', soldier.id, p(0, 1));
    expect(landed.ok, isTrue);
  });

  test('a paratrooper and a transport helicopter do not need a runway', () {
    final plane = u(UnitType.transportPlane, 0, 0);
    final para = u(UnitType.paratrooper, -1, 0);
    var s = world(units: [plane, para]);
    expect(NavalRules.embark(s, 'player', para.id, plane.id).ok, isTrue);
    final heli = u(UnitType.transportHelicopter, 4, 0);
    final soldier = u(UnitType.soldierTroop, 3, 0);
    s = world(units: [heli, soldier]);
    final loaded = NavalRules.embark(s, 'player', soldier.id, heli.id);
    expect(loaded.ok, isTrue);
    expect(NavalRules.disembark(loaded.state, 'player', soldier.id, p(4, 1)).ok,
        isTrue);
  });
}
