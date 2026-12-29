import 'package:game_ai/internals.dart';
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

  /// The game says no to founding (as it does for a city the player has not seen).
  bool refuseFounding = false;

  ActionResult _go(GameCommand c) {
    given.add(c);
    if (refuseFounding && c is FoundCity) return ActionResult.fail(state, ActionError.cityGap);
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

  test('a site the game refuses is given up, not stood on for ever', () {
    final game = Game(land([unit(UnitType.settler, 6, 6, 's')]))..refuseFounding = true;
    final goal = game.run().single.goal!;
    SettlerReport? refused;
    for (var i = 0; i < 20 && refused == null; i++) {
      game.newRound();
      refused = game.run().where((r) => r.outcome == SettlerOutcome.siteRefused).firstOrNull;
    }
    expect(refused, isNotNull);
    expect(game.pilot.goals['s'], isNull);
    game.newRound();
    final next = game.run().single;
    expect(next.goal!.manhattanDistance(goal), greaterThan(3));
    expect(next.outcome, SettlerOutcome.walking);
  });

  test('behind a standing enemy it waits a few rounds only, then looks elsewhere', () {
    final probe = Game(land([unit(UnitType.settler, 10, 5, 's'), unit(UnitType.knight, 50, 50, 'e', owner: foe)], war: true));
    var reach = 0;
    final danger = SettlerPilot.dangerFor(probe.state, me);
    while (danger(pos(50 - reach - 1, 50))) {
      reach++;
    }
    // The enemy stands so that the settler is safe and its next step is not.
    final game = Game(land([unit(UnitType.settler, 10, 5, 's'), unit(UnitType.knight, 11 + reach, 5, 'e', owner: foe)], war: true));
    final blocked = pos(30, 5);
    game.pilot.restore({'s': blocked});
    for (var i = 0; i < SettlerPilot.patience; i++) {
      expect(game.run().single.outcome, SettlerOutcome.waitsForEnemy);
      game.newRound();
    }
    final after = game.run().single;
    expect(after.goal, isNot(blocked));
    if (after.goal != null) expect(after.goal!.manhattanDistance(blocked), greaterThan(3));
  });

  test('no site at the end of a long way round: the walk is measured, not the distance', () {
    // A wall of water east of the city with its only gap far to the south.
    var state = land([unit(UnitType.settler, 6, 5, 's')]);
    var map = state.map;
    for (var y = -30; y <= 45; y++) {
      map = map.withTile(Tile(position: pos(9, y), type: TileType.water));
    }
    final game = Game(state.copyWith(map: map));
    final report = game.run().single;
    final goal = report.goal!;
    final walker = GameState.unitById(game.state.units, 's')!;
    final way = PathFinder.path(game.state, walker, goal)!;
    expect(way.length, lessThanOrEqualTo(SettlerPilot.longestWay(walker.position.manhattanDistance(goal))));
  });

  test('a way that becomes a huge detour on the road is given up', () {
    final game = Game(land([unit(UnitType.settler, 6, 5, 's')]));
    final goal = game.run().single.goal!;
    game.newRound();
    // Something closes between the settler and its goal (here water, in the game also a border): the only gap is far away.
    final walker = GameState.unitById(game.state.units, 's')!;
    final dx = goal.x - walker.position.x, dy = goal.y - walker.position.y;
    var map = game.state.map;
    if (dx.abs() >= dy.abs()) {
      final x = walker.position.x + (dx ~/ 2 == 0 ? dx.sign : dx ~/ 2);
      for (var y = -30; y <= 45; y++) {
        map = map.withTile(Tile(position: pos(x, y), type: TileType.water));
      }
    } else {
      final y = walker.position.y + (dy ~/ 2 == 0 ? dy.sign : dy ~/ 2);
      for (var x = -30; x <= 45; x++) {
        map = map.withTile(Tile(position: pos(x, y), type: TileType.water));
      }
    }
    game.state = game.state.copyWith(map: map);
    final way = PathFinder.path(game.state, walker, goal, maxNodes: 20000);
    expect(way == null || way.length > SettlerPilot.longestWay(walker.position.manhattanDistance(goal)), isTrue);
    final report = game.run().single;
    expect(report.goal, isNot(goal));
    expect(game.pilot.goals['s'], isNot(goal));
  });

  test('a goal whose way stays as it was is kept to the end', () {
    final game = Game(land([unit(UnitType.settler, 6, 5, 's')]));
    final goal = game.run().single.goal!;
    for (var i = 0; i < 20; i++) {
      game.newRound();
      for (final r in game.run()) {
        expect(r.goal, goal);
      }
    }
    expect(game.cities.map((c) => c.position), contains(goal));
  });

  test('not on another player\'s turn', () {
    final game = Game(land([unit(UnitType.settler, 6, 6, 's')]).copyWith(currentPlayerId: foe));
    expect(game.run(), isEmpty);
    expect(game.given, isEmpty);
  });
}
