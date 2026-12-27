import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/air_module.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const enemy = 'player';

GameState world({List<Unit> units = const [], List<Building> buildings = const []}) {
  final tiles = [
    for (var x = -30; x <= 30; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: TileType.grass),
  ];
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1).withTiles(tiles),
        units: units,
        buildings: [
          ...buildings,
          for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
            Building.create(BuildingType.cityCenter, pos(-28, 9 - i * 3), ownerID: id),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 30,
      );
}

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building field(int x, int y) => Building.create(BuildingType.airfield, pos(x, y), ownerID: me);

GameState flown(GameState state, String id) {
  GameRng.seed(1);
  final session = AgentSession(state, me);
  AirModule(session, AiPlan.decide(AiView(session.state, me), AiMemory(), AiDifficulty.medium.profile), AiMemory()).flyUnit(id);
  return session.real;
}

void main() {
  setUp(() => GameRng.seed(1));

  test('a bomber strikes from its base and stays there', () {
    final bomber = unit(UnitType.bomber, 0, 0);
    final target = unit(UnitType.legionary, 8, 0, enemy);
    final next = flown(world(units: [bomber, target], buildings: [field(0, 0)]), bomber.id);
    expect(GameState.unitById(next.units, bomber.id)!.position, pos(0, 0));
    expect(GameState.unitById(next.units, target.id)?.currentHealth ?? 0, lessThan(target.currentHealth));
  });

  test('a damaged aircraft rests to be repaired', () {
    final plane = unit(UnitType.bomber, 0, 0);
    final hurt = plane.copyWith(combatCapability: plane.combatCapability!.copyWith(currentHealth: 5));
    final state = world(units: [hurt, unit(UnitType.legionary, 8, 0, enemy)], buildings: [field(0, 0)]);
    expect(GameState.unitById(flown(state, hurt.id).units, hurt.id)!.actionsLeft, hurt.actionsLeft);
  });

  test('aircraft leave an airfield that enemy troops come close to', () {
    final plane = unit(UnitType.bomber, 0, 0);
    final state = world(units: [plane, unit(UnitType.legionary, 2, 0, enemy)], buildings: [field(0, 0), field(-10, 0)]);
    expect(GameState.unitById(flown(state, plane.id).units, plane.id)!.position, pos(-10, 0));
  });

  test('a fighter patrols over a city that enemy aircraft come close to', () {
    final fighter = unit(UnitType.fighter, -26, 3);
    final state = world(units: [fighter, unit(UnitType.bomber, -20, 3, enemy)], buildings: [field(-26, 3)]);
    final next = flown(state, fighter.id);
    expect(next.patrols.map((p) => p.unitId), [fighter.id]);
  });

  test('more enemy aircraft call for more air defence', () {
    final few = AiView(world(units: [unit(UnitType.bomber, -26, 6, enemy)]), me);
    final many = AiView(world(units: [for (var i = 0; i < 15; i++) unit(UnitType.bomber, -27 + i % 3, 4 + i ~/ 3, enemy)]), me);
    expect(many.flakTowersWanted, greaterThan(few.flakTowersWanted));
    expect(many.samLaunchersWanted, greaterThan(few.samLaunchersWanted));
  });
}
