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

  List<Position> openings(GameState s, UnitType worker, {Iterable<ResourceType>? harvest, int sites = 9}) {
    final v = AiView(s, me);
    return WorkSites.openings(v, worker, 9,
        cities: v.economyCities(v.myCities.first.position),
        harvest: harvest ?? WorkSites.harvestPerTurn(worker).keys,
        sites: sites);
  }

  int work(GameState s, UnitType worker) => openings(s, worker).length;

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
        openings(felled, UnitType.lumberjack, harvest: const [ResourceType.wood], sites: sites).length;
    expect(count(0), 1);
    expect(count(9), 2);
  });

  test('iron shut in by mountains does not hide the stone behind it', () {
    final iron = [for (var x = -13; x <= -12; x++) for (var y = -2; y <= 1; y++) pos(x, y)];
    final round = [
      for (var x = -14; x <= -11; x++)
        for (var y = -3; y <= 2; y++)
          if (x == -14 || x == -11 || y == -3 || y == 2) pos(x, y),
    ];
    var s = withTiles(bare([city()]), round, TileType.mountain);
    s = withTiles(s, iron, TileType.mountain, ResourceType.iron);
    s = withStone(s, [pos(-6, 11)]);
    expect(work(s, UnitType.miner), 1);
    expect(trained(s, UnitType.miner), 1);
  });

  test('a lumberjack is trained at the city with the forest, not at one cut off from it', () {
    // The city of the world at (-20, 10) is the one with the wood: the other is on an island.
    final ring = [
      for (var x = -9; x <= -3; x++)
        for (var y = -3; y <= 3; y++)
          if (x == -9 || x == -3 || y == -3 || y == 3) pos(x, y),
    ];
    var s = withForest(withTiles(bare([city()]), ring, TileType.water), [pos(-20, 6), pos(-20, 5)]);
    expect(openings(s, UnitType.lumberjack), everyElement(pos(-20, 7)));
    expect(work(s, UnitType.lumberjack), 2);
    // One that stands on the island takes no work from the other city.
    s = s.copyWith(units: [...s.units, UnitFactory.createUnit(UnitType.lumberjack, pos(-6, 1), ownerID: me)]);
    expect(work(s, UnitType.lumberjack), 2);
  });

  test('one forest between two cities takes one lumberjack', () {
    for (final x in [-16, -12]) {
      final s = withForest(bare([city()]), [pos(x, 7)]);
      expect(work(s, UnitType.lumberjack), 1);
      final with1 = s.copyWith(units: [...s.units, UnitFactory.createUnit(UnitType.lumberjack, pos(x, 7), ownerID: me)]);
      expect(work(with1, UnitType.lumberjack), 0);
    }
  });

  test('workers that can walk to the sites of another city take them', () {
    var s = withForest(bare([city()]), [pos(-30, 7), pos(-30, 8)]);
    s = s.copyWith(units: [for (var i = 0; i < 2; i++) UnitFactory.createUnit(UnitType.lumberjack, pos(-6, 0), ownerID: me)]);
    expect(work(s, UnitType.lumberjack), 0);
  });

  test('a site is no work while its building cannot be paid for', () {
    var s = withForest(bare([city()]), [pos(-10, 0)]);
    s = s.copyWith(map: s.map.withTile(s.map.getTile(pos(-10, 0)).copyWith(resourceAmount: 0)));
    var res = s.getPlayerResources(me);
    res = res.add(ResourceType.stone, -res.getAmount(ResourceType.stone));
    expect(trained(s.updatePlayerResources(me, res), UnitType.lumberjack), 0);
    expect(trained(s, UnitType.lumberjack), 1);
  });

  test('a miner stays by its iron though the stone that is short lies far off', () {
    var s = withTiles(bare([city()]), [pos(-6, 2)], TileType.grass, ResourceType.iron);
    s = withStone(s, [pos(-40, 10)]);
    var res = s.getPlayerResources(me);
    res = res.add(ResourceType.stone, -res.getAmount(ResourceType.stone));
    s = s.updatePlayerResources(me, res);
    final miner = UnitFactory.createUnit(UnitType.miner, pos(-6, 2), ownerID: me);
    final session = PlayerSession(s.copyWith(units: [miner]), me);
    RuleBasedAgent(profile: AiDifficulty.hardRules.profile).playTurn(session, AiDirective.free);
    final after = session.real.units.where((u) => u.id == miner.id).firstOrNull;
    expect(after?.position ?? pos(-6, 2), pos(-6, 2));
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
