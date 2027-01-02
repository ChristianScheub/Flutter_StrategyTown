import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/counter_picker.dart' show me, pos, recording, Trained, world;
import 'package:test/test.dart';

/// The computer player trains no more farmers, lumberjacks and miners than there is work for.
void main() {
  Building city() => Building.create(BuildingType.cityCenter, pos(-6, 0), ownerID: me);

  /// The world of the counter picker tests with plain grass round every city, so that only the fields of a test are there.
  GameState bare(List<Building> buildings) {
    final s = world(buildings: buildings);
    return s.copyWith(
        map: s.map.withTiles([
      for (var x = -48; x <= 32; x++)
        for (var y = -32; y <= 32; y++) Tile(position: pos(x, y), type: TileType.grass),
    ]));
  }

  GameState withFields(GameState s, List<Position> fields, {int amount = 0}) => s.copyWith(
      map: s.map.withTiles([
    for (final p in fields)
      s.map.getTile(p).copyWith(resourceType: ResourceType.food, resourceAmount: amount),
  ]));

  GameState withTiles(GameState s, Iterable<Position> at, TileType type, [ResourceType? resource]) => s.copyWith(
      map: s.map.withTiles([
    for (final p in at) Tile(position: p, type: type, resourceType: resource, resourceAmount: resource == null ? 0 : 100),
  ]));

  GameState withForest(GameState s, List<Position> at) => withTiles(s, at, TileType.forest, ResourceType.wood);
  GameState withStone(GameState s, List<Position> at) => withTiles(s, at, TileType.grass, ResourceType.stone);

  int trained(GameState s, UnitType type) {
    final session = recording(s, me);
    final agent = RuleBasedAgent(profile: AiDifficulty.hardRules.profile);
    agent.playTurn(session, AiDirective.free);
    // What was trained, not what is left: a new worker may build in the same turn and is used up.
    return session.trained.where((t) => t.startsWith('${type.name}@')).length;
  }

  int farmersTrained(GameState s) => trained(s, UnitType.farmer);

  int work(GameState s, UnitType worker) => WorkSites.count(AiView(s, me), worker, 9,
      harvest: WorkSites.harvestPerTurn(worker).keys, sites: 9);

  test('no field, no farmer', () {
    final s = bare([city()]);
    expect(WorkSites.fields(AiView(s, me), 9), 0);
    expect(farmersTrained(s), 0);
  });

  test('one field, at most one farmer', () {
    final s = withFields(bare([city()]), [pos(-10, 0)]);
    expect(WorkSites.fields(AiView(s, me), 9), 1);
    expect(farmersTrained(s), 1);
  });

  test('the count stops at the limit', () {
    final s = withFields(bare([city()]), [for (var y = -2; y <= 2; y++) pos(-10, y)]);
    expect(WorkSites.fields(AiView(s, me), 2), 2);
    expect(WorkSites.fields(AiView(s, me), 9), 5);
  });

  test('a field under a farm counts while it has wheat to harvest', () {
    final farm = Building.create(BuildingType.farm, pos(-10, 0), ownerID: me);
    GameState at(int amount) {
      final s = withFields(bare([city(), farm]), [farm.position], amount: amount);
      return s.copyWith(map: s.map.withTile(s.map.getTile(farm.position).copyWith(hasBuilding: true)));
    }

    expect(WorkSites.fields(AiView(at(20), me), 9), 1);
    expect(WorkSites.fields(AiView(at(0), me), 9), 0);
  });

  test('no forest and no rock, no lumberjack and no miner', () {
    final s = bare([city()]);
    expect(work(s, UnitType.lumberjack), 0);
    expect(work(s, UnitType.miner), 0);
    expect(trained(s, UnitType.lumberjack), 0);
    expect(trained(s, UnitType.miner), 0);
  });

  test('a mountain without iron is no work for a miner', () {
    final s = withTiles(bare([city()]), [for (var y = -3; y <= 3; y++) pos(-10, y)], TileType.mountain);
    expect(work(s, UnitType.miner), 0);
    expect(trained(s, UnitType.miner), 0);
  });

  test('one forest, one lumberjack; one stone, one miner', () {
    final s = withStone(withForest(bare([city()]), [pos(-10, 0)]), [pos(-2, 0)]);
    expect(work(s, UnitType.lumberjack), 1);
    expect(work(s, UnitType.miner), 1);
    expect(trained(s, UnitType.lumberjack), 1);
    expect(trained(s, UnitType.miner), 1);
  });

  test('two forests, two lumberjacks', () {
    final s = withForest(bare([city()]), [pos(-10, 0), pos(-10, 1)]);
    expect(trained(s, UnitType.lumberjack), 2);
  });

  test('a forest across the water is no work', () {
    // Two woods on an island.
    final water = [
      for (var x = -3; x <= 0; x++)
        for (var y = -1; y <= 2; y++)
          if (x == -3 || x == 0 || y == -1 || y == 2) pos(x, y),
    ];
    final s = withForest(withTiles(bare([city()]), water, TileType.water), [for (var x = -2; x <= -1; x++) pos(x, 0)]);
    expect(work(s, UnitType.lumberjack), 0);
    expect(trained(s, UnitType.lumberjack), 0);
  });

  test('a lumberjack there already takes the one forest', () {
    final s = withForest(bare([city()]), [pos(-10, 0)]);
    final with1 = s.copyWith(units: [...s.units, UnitFactory.createUnit(UnitType.lumberjack, pos(-6, 1), ownerID: me)]);
    expect(trained(with1, UnitType.lumberjack), 0);
  });

  test('sites count only as far as there is room for buildings', () {
    final s = withForest(bare([city()]), [pos(-10, 0), pos(-10, 1)]);
    final felled = s.copyWith(
        map: s.map.withTile(s.map.getTile(pos(-10, 0)).copyWith(resourceAmount: 0)));
    int count(int sites) =>
        WorkSites.count(AiView(felled, me), UnitType.lumberjack, 9, harvest: const [ResourceType.wood], sites: sites);
    expect(count(0), 1);
    expect(count(9), 2);
  });

  test('a worker harvests what the count counts as harvest', () {
    for (final worker in [UnitType.lumberjack, UnitType.miner]) {
      final unit = UnitFactory.createUnit(worker, pos(0, 0), ownerID: me) as HarvesterUnit;
      for (final e in WorkSites.harvestPerTurn(worker).entries) {
        expect(unit.getHarvestAmount(e.key) * (unit as Unit).actionsLeft, e.value);
      }
    }
  });

  test('without fields the computer player still sends out settlers', () {
    bool expands(GameState s) => AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.hardRules.profile).wantsExpansion;
    expect(expands(bare([city()])), isTrue);
    expect(expands(withFields(bare([city()]), [pos(-10, 0)])), isFalse, reason: 'a farmer for the field comes first');
  });
}
