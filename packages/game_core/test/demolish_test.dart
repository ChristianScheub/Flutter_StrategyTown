import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world({List<Building> buildings = const [], List<Unit> units = const []}) =>
    GameState.empty().copyWith(
        buildings: buildings,
        units: units,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player');

Building b(BuildingType t, int x, {String owner = 'player'}) =>
    Building.create(t, pos(x, 0), ownerID: owner);

Unit u(UnitType t, int x, {String owner = 'player'}) =>
    UnitFactory.createUnit(t, pos(x, 0), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  test('an architect tears down the own building it stands on; its turn is over, nothing is paid back', () {
    final mill = b(BuildingType.mill, 3);
    final other = b(BuildingType.farm, 4);
    final architect = u(UnitType.architect, 3);
    final s = world(buildings: [mill, other], units: [architect]);
    expect(BuildRules.buildingToDemolish(s, 'player', architect.id)?.id, mill.id);

    final r = executeCommand(s, Demolish('player', architect.id));
    expect(r.ok, isTrue);
    expect(r.state.buildings.map((x) => x.id), [other.id]);
    expect(r.state.map.getTile(pos(3, 0)).hasBuilding, isFalse);
    expect(GameState.unitById(r.state.units, architect.id)!.actionsLeft, 0);
    expect(r.state.getPlayerResources('player'), s.getPlayerResources('player'));
  });

  test('refused: no building, someone else\'s building, another unit, no actions left', () {
    final architect = u(UnitType.architect, 3);
    expect(BuildRules.demolish(world(units: [architect]), 'player', architect.id).error,
        ActionError.buildingNotFound);

    final city = world(buildings: [b(BuildingType.cityCenter, 3)], units: [architect]);
    expect(BuildRules.buildingToDemolish(city, 'player', architect.id)?.type, BuildingType.cityCenter);
    // A city centre can be torn down too: the city is gone.
    final torn = BuildRules.demolish(city, 'player', architect.id);
    expect(torn.ok, isTrue);
    expect(torn.state.buildings.where((x) => x.type == BuildingType.cityCenter), isEmpty);

    final foreign = world(buildings: [b(BuildingType.mill, 3, owner: 'ai_player')], units: [architect]);
    expect(BuildRules.demolish(foreign, 'player', architect.id).error, ActionError.notOwner);
    expect(BuildRules.buildingToDemolish(foreign, 'player', architect.id), isNull);

    final farmer = u(UnitType.farmer, 3);
    final s = world(buildings: [b(BuildingType.mill, 3)], units: [farmer]);
    expect(BuildRules.demolish(s, 'player', farmer.id).error, ActionError.wrongUnitType);
    expect(BuildRules.buildingToDemolish(s, 'player', farmer.id), isNull);

    final tired = architect.copyWith(actionsLeft: 0);
    expect(BuildRules.demolish(world(buildings: [b(BuildingType.mill, 3)], units: [tired]), 'player', tired.id).error,
        ActionError.cannotAct);

    final enemyArchitect = u(UnitType.architect, 3, owner: 'ai_player');
    expect(
        BuildRules.demolish(world(buildings: [b(BuildingType.mill, 3)], units: [enemyArchitect]), 'player',
                enemyArchitect.id)
            .error,
        ActionError.notOwner);
  });

  test('tearing down the last library forgets the research, one of several does not', () {
    final l1 = b(BuildingType.library, 3), l2 = b(BuildingType.library, 5);
    final architect = u(UnitType.architect, 3);
    var s = world(buildings: [l1, l2], units: [architect])
        .copyWith(research: {'player': const PlayerResearch(completed: {'agriculture'})});
    s = executeCommand(s, Demolish('player', architect.id)).state;
    s = ResearchRules.advance(s);
    expect(s.researchOf('player').completed, {'agriculture'});

    final second = u(UnitType.architect, 5);
    s = s.copyWith(units: [...s.units, second]);
    s = executeCommand(s, Demolish('player', second.id)).state;
    s = ResearchRules.advance(s);
    expect(s.researchOf('player').isEmpty, isTrue);
  });

  test('the command goes through JSON and back', () {
    const c = Demolish('player', 'u1');
    final back = CommandCodec.fromJson(CommandCodec.toJson(c));
    expect(back, isA<Demolish>());
    expect((back as Demolish).unitId, 'u1');
    expect(back.playerId, 'player');
  });
}
