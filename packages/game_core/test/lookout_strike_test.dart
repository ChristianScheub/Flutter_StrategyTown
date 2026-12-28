import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/military_module.dart';
import 'package:test/test.dart';

/// With fog of war a computer player at war posts a fighter as a lookout some tiles in front of a frontier city. It strikes
/// an enemy beside it, on every rule level, and stays at its post.
const me = 'ai_player', other = 'player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner, String id) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(id: id);

/// A city of 'ai_player' at (0, 0) and one of 'player' at (16, 0): the post of the lookout is (6, 0).
GameState world({int lookoutAt = 6, List<Unit> enemies = const [], bool war = true}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 40; x++) {
    for (var y = -20; y <= 20; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  final s = GameState.empty().copyWith(
    map: map,
    turn: 60,
    fogOfWar: true,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: other,
    units: [unit(UnitType.soldierTroop, lookoutAt, 0, me, 'lookout'), ...enemies],
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(16, 0), ownerID: other),
    ],
  );
  return war ? s.withEveryoneAtWar() : s;
}

/// One turn of 'ai_player': whom the lookout struck and where it stands then.
(List<Position>, Position) play(GameState start, AiProfile profile) {
  final session = _Watched(start, me);
  RuleBasedAgent(profile: profile).playTurn(session);
  return (session.struck, session.real.units.firstWhere((u) => u.id == 'lookout').position);
}

class _Watched extends AgentSession {
  _Watched(super.real, super.playerId);
  final struck = <Position>[];

  @override
  ActionResult issue(GameCommand command) {
    final result = super.issue(command);
    if (result.ok && command is Attack && command.unitId == 'lookout') struck.add(command.target);
    return result;
  }
}

void main() {
  tearDown(AiExperiment.off.clear);

  final levels = {
    'Very easy': AiLevels.veryEasy,
    'Easy': AiLevels.easy,
    'Medium': AiLevels.medium,
    'Hard': AiLevels.hard,
    'Very hard': AiLevels.veryHard,
  };
  for (final MapEntry(key: name, value: profile) in levels.entries) {
    group(name, () {
      Unit enemy(int x) => unit(UnitType.soldierTroop, x, 0, other, 'theirs');

      void expectTurn(GameState start, List<Position> strikes) {
        final (struck, at) = play(start, profile);
        expect(struck, strikes);
        expect(at, pos(6, 0), reason: 'it stays at its post');
      }

      test('strikes an enemy beside it and stays at its post', () {
        expectTurn(world(enemies: [enemy(7)]), [pos(7, 0)]);
      });

      test('is not lured away by an enemy it does not reach from there', () => expectTurn(world(enemies: [enemy(8)]), []));

      test('on its way it walks to its post first', () => expectTurn(world(lookoutAt: 4, enemies: [enemy(3)]), []));

      test('leaves a neighbour in peace that it is not at war with', () {
        expect(play(world(war: false, enemies: [enemy(7)]), profile).$1, isEmpty);
      });

      test('would stand idle without the part', () {
        AiExperiment.off.add('lookoutStrike');
        expectTurn(world(enemies: [enemy(7)]), []);
      });
    });
  }

  test('a unit the player keeps for itself does not strike as a lookout of an earlier turn', () {
    final session = _Watched(world(enemies: [unit(UnitType.soldierTroop, 7, 0, other, 'theirs')]), me);
    final mem = AiMemory()
      ..pickets['city'] = 'lookout'
      ..drafted.add('lookout');
    final plan = AiPlan.decide(AiView(session.state, me), mem, AiLevels.medium);
    MilitaryModule(session, mem, plan).run(lookouts: false);
    expect(session.struck, isEmpty);
    MilitaryModule(session, mem, plan).run();
    expect(session.struck, [pos(7, 0)]);
  });
}
