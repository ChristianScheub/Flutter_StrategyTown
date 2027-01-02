// The engineers lay an airfield when a trigger acts: no build duty for the player.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

class _Always implements Condition {
  const _Always();
  @override
  bool holds(ObjectiveView view) => true;
}

class _Never implements Condition {
  const _Never();
  @override
  bool holds(ObjectiveView view) => false;
}

const _side = 'player';

const _mission = Objectives(
  stages: [
    Stage('one', [Goal('never', _Never())], triggers: [
      Trigger('strip', _Always(), [Lay(5, 5, level: 3)]),
    ]),
  ],
);

void main() {
  setUp(() => GameRng.seed(1));
  ObjectiveLibrary.register('test.lay', _mission);

  const at = Position(x: 5, y: 5);
  const other = 'ai_player_1';

  /// Every tile grass, the mission at its first round.
  GameState start({List<Building> buildings = const [], List<Unit> units = const [], bool sea = false}) {
    var map = TileMap.generated(seed: 3);
    for (var x = at.x - 7; x <= at.x + 7; x++) {
      for (var y = at.y - 7; y <= at.y + 7; y++) {
        final p = Position(x: x, y: y);
        if (!map.isValidPosition(p)) continue;
        map = map.withTile(map.getTile(p).copyWith(type: sea ? TileType.water : TileType.grass, hasBuilding: false));
      }
    }
    return GameState.empty().copyWith(
        map: map,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: _side,
        buildings: buildings,
        units: units,
        scenario: const ScenarioState(id: 'test.lay', factionOf: {}, objectives: ObjectiveState(side: _side, stage: 'one')));
  }

  GameState round(GameState state) => ObjectiveRules.endOfRound(state, state.copyWith(turn: state.turn + 1));
  Iterable<Building> fields(GameState state) => state.buildings.where((b) => b.type == BuildingType.airfield);

  test('a finished airfield of that level on a free tile, and only once', () {
    final state = round(round(start()));
    final field = fields(state).single;
    expect((field.ownerID, field.position, field.effectiveLevel), (_side, at, 3));
    expect(field.currentHealth, field.maxHealth);
    expect(state.map.getTile(at).hasBuilding, isTrue);
    expect(AirBases.positionsOf(state, _side), [at]);
  });

  test('on a taken tile it goes on the nearest free one, the same one every time', () {
    GameState taken() => start(units: [UnitFactory.createUnit(UnitType.rider, at, ownerID: other)]);
    final first = fields(round(taken())).single.position;
    expect(first.manhattanDistance(at), 1);
    expect(fields(round(taken())).single.position, first);
    final built = round(start(buildings: [Building.create(BuildingType.farm, at, ownerID: _side)]));
    expect(fields(built).single.position, first);
    final city = round(start(buildings: [Building.create(BuildingType.cityCenter, at, ownerID: _side)]));
    expect(CityArea.of(city).cityAt(fields(city).single.position), isNull);
  });

  test('with no free land nearby nothing happens', () {
    final state = round(start(sea: true));
    expect(fields(state), isEmpty);
  });

  test('a saved game lays the same field', () {
    final before = start();
    final loaded = GameState.fromJson(before.toJson());
    expect(fields(round(loaded)).single.position, fields(round(before)).single.position);
  });
}
