import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const me = 'player', foe = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType type, int x, int y, String id, {String owner = me}) =>
    UnitFactory.createUnit(type, pos(x, y), ownerID: owner).copyWith(id: id);

/// Grass from (-30,-30) to (60,60), a city of the human at (5,5).
GameState land(List<Unit> units, {bool war = false, List<Building> buildings = const []}) {
  var map = TileMap(seed: 7);
  for (var x = -30; x <= 60; x++) {
    for (var y = -30; y <= 60; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  final s = GameState(
    map: map,
    // The other player has a settler in a far corner, so the game is not over.
    units: [...units, unit(UnitType.settler, 39, 39, 'theirs', owner: foe)],
    buildings: [Building.create(BuildingType.cityCenter, pos(5, 5), ownerID: me), ...buildings],
    resources: ResourcesCollection.initial(),
    cameraPosition: pos(0, 0),
    turn: 3,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
  );
  return war ? s.withEveryoneAtWar() : s;
}

/// The game and the commands the pilot gives to it.
class Game {
  GameState state;
  final SettlerPilot pilot = SettlerPilot();
  final List<GameCommand> given = [];
  Game(this.state);

  ActionResult _go(GameCommand c) {
    given.add(c);
    final r = executeCommand(state, c);
    if (r.ok) state = r.state;
    return r;
  }

  List<SettlerReport> run({Set<String> held = const {}, Iterable<Position> taken = const []}) =>
      pilot.run(state, me, dispatch: _go, held: held, taken: taken);

  void newRound() => state = state.copyWith(
      turn: state.turn + 1, units: [for (final u in state.units) u.copyWith(actionsLeft: u.maxActions)]);

  Iterable<Building> get cities => state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
}

void main() {
  setUp(() => GameRng.seed(1));

  test('a free settler walks to new land and founds a city there', () {
    final game = Game(land([unit(UnitType.settler, 6, 6, 's')]));
    final first = game.run().single;
    expect(first.outcome, SettlerOutcome.walking);
    final goal = first.goal!;
    expect(game.pilot.goals['s'], goal);
    var founded = false;
    for (var i = 0; i < 20 && !founded; i++) {
      game.newRound();
      founded = game.run().any((r) => r.outcome == SettlerOutcome.founded);
    }
    expect(founded, isTrue);
    expect(game.cities.length, 2);
    expect(game.cities.map((c) => c.position), contains(goal));
    expect(game.pilot.goals, isEmpty);
    expect(game.given.every((c) => c is MoveUnit || c is FoundCity), isTrue);
  });

  test('a held settler stays, and no free settler goes for where it is sent', () {
    final game = Game(land([unit(UnitType.settler, 6, 6, 's'), unit(UnitType.settler, 6, 7, 'mine')]));
    final alone = Game(land([unit(UnitType.settler, 6, 6, 's')])).run().single.goal!;
    final reports = game.run(held: {'mine'}, taken: [alone]);
    expect(reports.single.unitId, 's');
    expect(reports.single.goal!.manhattanDistance(alone), greaterThanOrEqualTo(6));
    expect(GameState.unitById(game.state.units, 'mine')!.position, pos(6, 7));
    expect(game.pilot.goals.keys, ['s']);
  });

  test('two settlers go for different land', () {
    final game = Game(land([unit(UnitType.settler, 6, 6, 'a'), unit(UnitType.settler, 6, 7, 'b')]));
    game.run();
    final goals = game.pilot.goals.values.toList();
    expect(goals, hasLength(2));
    expect(goals[0].manhattanDistance(goals[1]), greaterThanOrEqualTo(6));
  });

  test('keeps out of the reach of enemies at war: no step and no site there', () {
    final enemy = unit(UnitType.knight, 20, 20, 'e', owner: foe);
    final game = Game(land([unit(UnitType.settler, 6, 6, 's'), enemy], war: true));
    final danger = SettlerPilot.dangerFor(game.state, me);
    expect(danger(pos(20, 18)), isTrue);
    for (var i = 0; i < 20; i++) {
      final reports = game.run();
      for (final u in game.state.units.where((u) => u.id == 's')) {
        expect(danger(u.position), isFalse);
      }
      for (final r in reports) {
        if (r.goal != null) expect(danger(r.goal!), isFalse);
      }
      game.newRound();
    }
  });

  test('a settler with enemies all round waits and says so', () {
    final enemy = unit(UnitType.knight, 9, 9, 'e', owner: foe);
    final game = Game(land([unit(UnitType.settler, 8, 8, 's'), enemy], war: true));
    final report = game.run().single;
    expect(report.outcome, SettlerOutcome.waitsForEnemy);
    expect(GameState.unitById(game.state.units, 's')!.position, pos(8, 8));
    expect(game.given, isEmpty);
  });

  test('at peace a neighbour is no danger, and their land is never settled', () {
    final theirs = Building.create(BuildingType.cityCenter, pos(20, 5), ownerID: foe);
    final game = Game(land([unit(UnitType.settler, 6, 6, 's'), unit(UnitType.knight, 8, 8, 'e', owner: foe)],
        buildings: [theirs]));
    final report = game.run().single;
    expect(report.outcome, SettlerOutcome.walking);
    expect(Territory.of(game.state).ownerAt(report.goal!), isNot(foe));
  });

  test('not on another player\'s turn', () {
    final game = Game(land([unit(UnitType.settler, 6, 6, 's')]).copyWith(currentPlayerId: foe));
    expect(game.run(), isEmpty);
    expect(game.given, isEmpty);
  });
}
