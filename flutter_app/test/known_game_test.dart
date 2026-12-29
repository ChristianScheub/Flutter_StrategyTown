import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/services/known_game.dart';
import 'package:game_ai/internals.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// [state] after the unit moved to [to] by the command itself (which notes what it replaced, so the view is followed).
GameState moved(GameState state, Unit unit, Position to) {
  final result = executeCommand(state, MoveUnit(unit.ownerID, unit.id, to));
  expect(result.error, isNull);
  return result.state;
}

/// (a fixed map: on a random one water now and then lies where the rider is to go)
GameState smallWorld(Unit unit, List<Building> buildings) => GameState.empty()
    .copyWith(
      map: TileMap(seed: 1),
      units: [unit],
      buildings: buildings,
      fogOfWar: true,
      currentPlayerId: 'me',
      playerManager: PlayerManager(players: {
        for (final id in ['me', 'ai']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
      }),
    )
    .withEveryoneAtWar();

void main() {
  test('a building seen on the way between two looks is remembered in the followed view', () {
    final rider = UnitFactory.createUnit(UnitType.rider, pos(0, 0), ownerID: 'me');
    // Out of sight from (0, 0), in sight from (1, 0).
    final farm = Building.create(BuildingType.farm, pos(13, 0), ownerID: 'ai');
    var state = smallWorld(rider, [farm]);
    final known = KnownGame();
    expect(known.of(state).buildings, isEmpty);
    state = moved(state, rider, pos(1, 0));
    state = moved(state, state.units.first, pos(0, 0));
    expect(Perception.of(state, state.currentPlayerId).buildings, hasLength(1));
    expect(known.of(state).buildings.map((b) => b.id), [farm.id]);
  });

  test('a player who gave up between two looks is out in the followed view', () {
    final rider = UnitFactory.createUnit(UnitType.rider, pos(0, 0), ownerID: 'me');
    var state = smallWorld(rider, [Building.create(BuildingType.cityCenter, pos(80, 0), ownerID: 'ai')]).copyWith(turn: 3);
    final known = KnownGame();
    expect(known.of(state).isEliminated('ai'), isFalse);
    final players = state.playerManager.players;
    state = state.copyWith(
        playerManager: PlayerManager(players: {...players, 'ai': players['ai']!.copyWith(isActive: false)}));
    expect(known.of(state).isEliminated('ai'), Perception.of(state, state.currentPlayerId).isEliminated('ai'));
    expect(known.of(state).isEliminated('ai'), isTrue);
  });

  test('the followed view of the player is the one worked out anew, after every command and round', () {
    // Every followed answer is also compared inside game_core.
    PerceptionTracker.check = true;
    addTearDown(() => PerceptionTracker.check = false);
    CentralPlayers.verbose = false;
    GameRng.seed(5);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.near);
    final notifier = c.read(gameStateProvider.notifier);
    notifier.setFogOfWar(true);
    for (final id in c.read(gameStateProvider).playerManager.playerIds) {
      notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
    }
    final known = KnownGame();
    String picture(GameState g) => [
          g.turn,
          g.currentPlayerId,
          for (final u in g.units) '${u.id} ${u.ownerID} ${u.position} ${u.currentHealth}',
          for (final b in g.buildings) '${b.id} ${b.ownerID} ${b.position} ${b.currentHealth} ${b.level}',
        ].join(';');
    void compare() {
      final state = c.read(gameStateProvider);
      expect(picture(known.of(state)), picture(Perception.of(state, state.currentPlayerId)));
    }

    var moves = 0;
    final ctl = c.read(gameControllerProvider);
    for (var round = 0; round < 30 && !c.read(gameStateProvider).isGameOver; round++) {
      compare();
      final me = c.read(gameStateProvider).currentPlayerId;
      for (final unit in c.read(gameStateProvider).units.where((u) => u.ownerID == me).take(8).toList()) {
        final at = GameState.unitById(c.read(gameStateProvider).units, unit.id)?.position;
        if (at == null) continue;
        for (final (dx, dy) in const [(1, 0), (0, 1), (-1, 0), (0, -1)]) {
          if (ctl.dispatch(MoveUnit(me, unit.id, Position(x: at.x + dx, y: at.y + dy))).ok) {
            moves++;
            compare();
            break;
          }
        }
      }
      ctl.endTurn();
    }
    expect(moves, greaterThan(20));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
