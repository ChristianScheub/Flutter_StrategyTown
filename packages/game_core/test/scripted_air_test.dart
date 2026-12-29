import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/scripted/scripted_agents.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const enemy = 'player';

GameState world(List<Unit> units, List<Building> buildings) => GameState.empty().withEveryoneAtWar().copyWith(
      map: TileMap(seed: 1).withTiles([
        for (var x = -5; x <= 25; x++)
          for (var y = -5; y <= 5; y++) Tile(position: pos(x, y), type: TileType.grass),
      ]),
      units: units,
      buildings: buildings,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: me,
    );

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

GameState played(GameState state, SeatRole role) {
  final session = AgentSession(state, me);
  scriptedAgentFor(role).playTurn(session);
  return session.real;
}

void main() {
  setUp(() => GameRng.seed(1));

  final field = Building.create(BuildingType.airfield, pos(0, 0), ownerID: me);

  test('a guarding side keeps one fighter on patrol over its field, the others wait', () {
    final fighters = [unit(UnitType.fighter, 0, 0), unit(UnitType.fighter, 0, 0)];
    final soldier = unit(UnitType.soldierTroop, 8, 0, enemy);
    final next = played(world([...fighters, soldier], [field]), SeatRole.guard);
    expect(next.patrols.map((p) => (p.unitId, p.centre)), [(fighters.first.id, pos(0, 0))]);
    expect(GameState.unitById(next.units, fighters.last.id)!.actionsLeft, fighters.last.actionsLeft);
    expect(GameState.unitById(next.units, soldier.id)!.currentHealth, soldier.currentHealth);
  });

  test('a storming side strikes what it sees in its radius', () {
    final bomber = unit(UnitType.bomber, 0, 0);
    final soldier = unit(UnitType.soldierTroop, 8, 0, enemy);
    final next = played(world([bomber, soldier], [field]), SeatRole.assault);
    expect(GameState.unitById(next.units, bomber.id)!.position, pos(0, 0));
    expect(GameState.unitById(next.units, soldier.id)?.currentHealth ?? 0, lessThan(soldier.currentHealth));
  });
}
