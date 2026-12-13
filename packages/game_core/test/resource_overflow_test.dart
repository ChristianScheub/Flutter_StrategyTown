import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  const top = Resource.maxAmount;

  LumberCamp camp(int level) {
    Building b = LumberCamp.create(Position(x: 0, y: 0), ownerID: 'p1');
    while (b.level < level) {
      b = b.upgrade();
    }
    return b as LumberCamp;
  }

  test('a store stops at 999,999,999, what does not fit is lost', () {
    expect(top, 999999999);
    var store = ResourcesCollection.empty().add(ResourceType.stone, top - 10);
    store = store.add(ResourceType.stone, 1000);
    expect(store.getAmount(ResourceType.stone), top);
    expect(store.subtract(ResourceType.stone, 5).getAmount(ResourceType.stone), top - 5);
  });

  test('a saved store above the limit is cut down on loading', () {
    final store = ResourcesCollection.fromJson({'wood': 25000000000, 'food': 12});
    expect(store.getAmount(ResourceType.wood), top);
    expect(store.getAmount(ResourceType.food), 12);
  });

  test('taking from a larger amount is not capped', () {
    const rich = Resource(type: ResourceType.wood, amount: 2000000000);
    expect((rich - const Resource(type: ResourceType.wood, amount: 500)).amount, 1999999500);
  });

  test('a producer is at its highest level once the upgrade cannot be paid for', () {
    var b = camp(1);
    while (!b.atMaxLevel) {
      expect(b.getUpgradeCost().values.every((c) => c <= top), isTrue);
      b = b.upgrade() as LumberCamp;
      expect(b.level, lessThan(200));
    }
    expect(b.getUpgradeCost().values.any((c) => c > top), isTrue);
    expect(b.getProduction()[ResourceType.wood]!, lessThan(top));
  });

  test('building health and storage stop at the limit', () {
    Building house = Warehouse.create(Position(x: 0, y: 0), ownerID: 'p1');
    Building tower = DefensiveTower.create(Position(x: 1, y: 0), ownerID: 'p1');
    for (var i = 0; i < 200; i++) {
      house = house.upgrade();
      tower = tower.upgrade();
    }
    expect(house.maxHealth, top);
    expect(tower.maxHealth, top);
    expect((tower as DefensiveTower).attackValue, top);
    expect((house as Warehouse).storageCapacity[ResourceType.wood], top);
  });

  test('the market refuses a trade into a full store instead of taking the price', () {
    final market = Building.create(BuildingType.market, Position(x: 0, y: 0), ownerID: 'player');
    var state = GameState.empty()
        .copyWith(buildings: [market], playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');
    state = state.updatePlayerResources(
        'player', ResourcesCollection.empty().add(ResourceType.wood, 1000).add(ResourceType.iron, top - 10));
    final r = TradeRules.exchange(state, 'player', market.id, ResourceType.wood, ResourceType.iron, 100);
    expect(r.ok, isFalse);
    expect(r.error, ActionError.storeFull);
    expect(r.state.getPlayerResources('player').getAmount(ResourceType.wood), 1000);
  });

  test('a full store still counts as producing', () {
    final camp = Building.create(BuildingType.lumberCamp, Position(x: 0, y: 0), ownerID: 'player');
    var state = GameState.empty()
        .copyWith(buildings: [camp], playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');
    state = state.updatePlayerResources('player', state.getPlayerResources('player').add(ResourceType.wood, top));
    expect(StatsService.of(state, 'player').production[ResourceType.wood], greaterThan(0));
  });
}
