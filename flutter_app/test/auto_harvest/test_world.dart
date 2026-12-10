import 'package:game_core/game_core.dart';

/// A small hand-made world for the auto-harvest tests: a field of grass
/// [size] x [size] tiles from (0,0), walled in by water, with the tiles in
/// [tiles] put on top.
TileMap testMap({int size = 24, List<Tile> tiles = const []}) {
  var map = TileMap(seed: 4242);
  for (var x = -1; x <= size; x++) {
    for (var y = -1; y <= size; y++) {
      final border = x < 0 || y < 0 || x >= size || y >= size;
      map = map.withTile(Tile(position: Position(x: x, y: y), type: border ? TileType.water : TileType.grass));
    }
  }
  for (final t in tiles) {
    map = map.withTile(t);
  }
  return map;
}

Tile forest(int x, int y, int wood) => Tile(
    position: Position(x: x, y: y), type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: wood);

Tile stone(int x, int y, int amount) => Tile(
    position: Position(x: x, y: y), type: TileType.grass, resourceType: ResourceType.stone, resourceAmount: amount);

Tile iron(int x, int y, int amount) => Tile(
    position: Position(x: x, y: y), type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: amount);

Tile food(int x, int y, int amount) => Tile(
    position: Position(x: x, y: y), type: TileType.grass, resourceType: ResourceType.food, resourceAmount: amount);

Tile water(int x, int y) => Tile(position: Position(x: x, y: y), type: TileType.water);

/// A unit of [type] for [owner] at ([x], [y]) with a fixed id.
Unit unitAt(UnitType type, int x, int y, {String owner = 'player', String? id}) {
  final u = UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner);
  return id == null ? u : u.copyWith(id: id);
}

/// A game of the human 'player' against 'ai_player', the human to move.
/// Each player also has a settler in a far corner, so the game is not over.
GameState world(TileMap map, List<Unit> units, {List<Building> buildings = const [], bool war = false}) {
  final s = GameState(
    map: map,
    units: [
      ...units,
      unitAt(UnitType.settler, 0, 23, id: 'player-settler'),
      unitAt(UnitType.settler, 23, 0, owner: 'ai_player', id: 'ai-settler'),
    ],
    buildings: buildings,
    resources: ResourcesCollection.initial(),
    cameraPosition: const Position(x: 0, y: 0),
    turn: 3,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
  );
  return war ? s.withEveryoneAtWar() : s;
}

/// Gives [commands] to [state] one after the other (as the game would).
GameState applyAll(GameState state, Iterable<GameCommand> commands) {
  var s = state;
  for (final c in commands) {
    final r = executeCommand(s, c);
    if (!r.ok) throw StateError('$c refused: ${r.error}');
    s = r.state;
  }
  return s;
}
