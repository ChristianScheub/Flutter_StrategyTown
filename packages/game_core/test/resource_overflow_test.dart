import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('stores do not turn negative past the largest int, they stay at the top', () {
    final top = Resource.maxAmount;
    final near = Resource(type: ResourceType.food, amount: top - 10);
    expect((near + const Resource(type: ResourceType.food, amount: 1000)).amount, top);
    expect((near - const Resource(type: ResourceType.food, amount: 5)).amount, top - 15);
    var store = ResourcesCollection.empty().add(ResourceType.stone, top - 1);
    store = store.add(ResourceType.stone, top);
    expect(store.getAmount(ResourceType.stone), top);
    expect(store.hasEnough(ResourceType.stone, 1000), isTrue);
  });

  test('ordinary sums are unchanged', () {
    expect((const Resource(type: ResourceType.wood, amount: 100) + const Resource(type: ResourceType.wood, amount: 50)).amount, 150);
    expect((const Resource(type: ResourceType.wood, amount: 100) - const Resource(type: ResourceType.wood, amount: 150)).amount, -50);
  });
}
