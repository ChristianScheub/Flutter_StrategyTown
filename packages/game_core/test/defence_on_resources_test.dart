import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/map_scan.dart';
import 'package:test/test.dart';

/// Walls and towers may stand on forest, wheat, stone and a mountain with iron
/// (the architect builds them where the resource lies); other buildings keep
/// to free grass, and water and bare mountain stay closed to everything.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';

GameState world(Tile Function(Position) tileAt) {
  final tiles = [
    for (var x = -6; x <= 6; x++)
      for (var y = -6; y <= 6; y++) tileAt(pos(x, y)),
  ];
  var s = GameState.empty().copyWith(
    map: TileMap(seed: 1).withTiles(tiles),
    units: [UnitFactory.createUnit(UnitType.architect, pos(0, 0), ownerID: me)],
    buildings: [Building.create(BuildingType.cityCenter, pos(-3, 0), ownerID: me)], // its land holds the origin: towers must touch own land
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 60,
    research: {me: PlayerResearch(completed: TechTree.standard.technologies.map((t) => t.id).toSet())},
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}

/// A world whose tile at the origin is [centre] and the rest grass.
GameState worldWith(TileType type, {ResourceType? resource}) => world((p) => p == pos(0, 0)
    ? Tile(position: p, type: type, resourceType: resource, resourceAmount: resource == null ? 0 : 40)
    : Tile(position: p, type: TileType.grass));

void main() {
  setUp(() => GameRng.seed(1));

  final landKinds = <String, GameState Function()>{
    'a forest with wood': () => worldWith(TileType.forest, resource: ResourceType.wood),
    'a bare forest': () => worldWith(TileType.forest),
    'wheat on grass': () => worldWith(TileType.grass, resource: ResourceType.food),
    'stone on grass': () => worldWith(TileType.grass, resource: ResourceType.stone),
    'a mountain with iron': () => worldWith(TileType.mountain, resource: ResourceType.iron),
  };

  group('an architect builds walls and towers on', () {
    for (final entry in landKinds.entries) {
      test(entry.key, () {
        final s = entry.value();
        final architect = s.units.first;
        for (final type in [BuildingType.wall, BuildingType.defensiveTower]) {
          final r = BuildRules.buildWithUnit(s, me, architect.id, type);
          expect(r.ok, isTrue, reason: '${type.name}: ${r.error}');
          expect(r.state.buildings.any((b) => b.type == type && b.position == pos(0, 0)), isTrue);
          // What lay in the tile stays under the building.
          expect(r.state.map.getTile(pos(0, 0)).resourceType, s.map.getTile(pos(0, 0)).resourceType);
        }
      });
    }
  });

  group('the architect still cannot build', () {
    test('on bare mountain, nobody walks there either', () {
      final s = worldWith(TileType.mountain);
      expect(s.map.getTile(pos(0, 0)).isWalkable, isFalse);
      final r = BuildRules.buildWithUnit(s, me, s.units.first.id, BuildingType.wall);
      expect(r.ok, isFalse);
      expect(r.error, ActionError.cannotBuildHere);
    });

    test('on water', () {
      final s = worldWith(TileType.water);
      final r = BuildRules.buildWithUnit(s, me, s.units.first.id, BuildingType.defensiveTower);
      expect(r.ok, isFalse);
      expect(r.error, ActionError.cannotBuildHere);
    });

    test('on a tile that holds a building already', () {
      var s = worldWith(TileType.forest, resource: ResourceType.wood);
      s = s.copyWith(
        buildings: [...s.buildings, Building.create(BuildingType.wall, pos(0, 0), ownerID: me)],
        map: s.map.withTile(s.map.getTile(pos(0, 0)).copyWith(hasBuilding: true)),
      );
      expect(BuildRules.buildWithUnit(s, me, s.units.first.id, BuildingType.wall).ok, isFalse);
    });
  });

  group('the build command without a unit', () {
    test('puts a wall on wheat but still keeps other buildings off resource tiles', () {
      final s = worldWith(TileType.grass, resource: ResourceType.food);
      expect(BuildRules.buildAt(s, me, BuildingType.wall, pos(0, 0)).ok, isTrue);
      expect(BuildRules.buildAt(s, me, BuildingType.defensiveTower, pos(0, 0)).ok, isTrue);
      expect(BuildRules.buildAt(s, me, BuildingType.barracks, pos(0, 0)).error, ActionError.cannotBuildHere);
    });
  });

  group('the tile', () {
    test('answers for the kind of building', () {
      final wood = Tile(position: pos(0, 0), type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: 20);
      expect(wood.canBuildOn, isFalse);
      expect(wood.canBuildOnFor(BuildingType.wall), isTrue);
      expect(wood.canBuildOnFor(BuildingType.defensiveTower), isTrue);
      expect(wood.canBuildOnFor(BuildingType.barracks), isFalse);
      final free = Tile(position: pos(0, 0), type: TileType.grass);
      expect(free.canBuildOnFor(BuildingType.barracks), isTrue);
      expect(free.copyWith(hasBuilding: true).canBuildOnFor(BuildingType.wall), isFalse);
      expect(Tile(position: pos(0, 0), type: TileType.water).canBuildOnFor(BuildingType.wall), isFalse);
    });
  });

  group('the AI map scan', () {
    test('keeps its ordinary sites off resource tiles unless asked', () {
      final s = worldWith(TileType.forest, resource: ResourceType.wood);
      final scan = MapScan(s);
      expect(scan.canPlace(me, BuildingType.wall, pos(0, 0)), isFalse);
      expect(scan.canPlace(me, BuildingType.wall, pos(0, 0), onResources: true), isTrue);
      expect(scan.canPlace(me, BuildingType.wall, pos(1, 0)), isTrue);
    });
  });
}
