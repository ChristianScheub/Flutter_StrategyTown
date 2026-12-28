import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// "I stand next to it and it attacks me": every rule level strikes an enemy beside one of its units, wherever that is and
/// whatever the side still owns. 'ai_player' moves, 'player' stands next to its soldier, far from every building of 'ai_player'.
const me = 'ai_player', other = 'player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner, String id) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(id: id);

GameState world({required List<Unit> units, List<Building> buildings = const [], bool war = true}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 40; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  final s = GameState.empty().copyWith(
    map: map,
    turn: 60,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: other,
    units: units,
    buildings: [Building.create(BuildingType.cityCenter, pos(36, 0), ownerID: other), ...buildings],
  );
  return war ? s.withEveryoneAtWar() : s;
}

/// The attacks [profile] gives in one turn.
List<Attack> attacks(GameState start, AiProfile profile) {
  final recorder = _Attacks(start, me);
  RuleBasedAgent(profile: profile).playTurn(recorder);
  return recorder.given;
}

class _Attacks extends AgentSession {
  _Attacks(super.state, super.playerId);
  final given = <Attack>[];

  @override
  ActionResult issue(GameCommand command) {
    final result = super.issue(command);
    if (result.ok && command is Attack) given.add(command);
    return result;
  }
}

void main() {
  final levels = {
    'Very easy': AiLevels.veryEasy,
    'Easy': AiLevels.easy,
    'Medium': AiLevels.medium,
    'Hard': AiLevels.hard,
    'Very hard': AiLevels.veryHard,
  };
  final owned = {
    'a city far away': [Building.create(BuildingType.cityCenter, pos(-10, 0), ownerID: me)],
    'a tower far away': [Building.create(BuildingType.defensiveTower, pos(-10, 0), ownerID: me)],
    'no building': <Building>[],
  };

  for (final MapEntry(key: name, value: profile) in levels.entries) {
    group(name, () {
      for (final MapEntry(key: what, value: buildings) in owned.entries) {
        for (final (distance, where) in [(1, 'beside me'), (2, 'one step away')]) {
          test('with $what strikes an enemy $where', () {
            final s = world(buildings: buildings, units: [
              unit(UnitType.soldierTroop, 14, 0, me, 'mine'),
              unit(UnitType.soldierTroop, 14 + distance, 0, other, 'theirs'),
            ]);
            final given = attacks(s, profile);
            expect([for (final a in given) a.target], contains(pos(14 + distance, 0)));
          });
        }
      }

      test('leaves a neighbour in peace that it is not at war with', () {
        final s = world(war: false, buildings: owned['a city far away']!, units: [
          unit(UnitType.soldierTroop, 14, 0, me, 'mine'),
          unit(UnitType.soldierTroop, 15, 0, other, 'theirs'),
        ]);
        expect(attacks(s, profile), isEmpty);
      });
    });
  }
}
