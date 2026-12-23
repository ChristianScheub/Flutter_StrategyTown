import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('getBuildingAt is the first building of the list on the tile, also after the list changed', () {
    const p = Position(x: 3, y: 4);
    final first = Farm.create(p, ownerID: 'a'), second = Mine.create(p, ownerID: 'b');
    var state = GameState.empty().copyWith(buildings: [first, second]);
    expect(state.getBuildingAt(p), same(first));
    expect(state.getBuildingAt(const Position(x: 4, y: 3)), isNull);
    state = state.copyWith(buildings: [second]);
    expect(state.getBuildingAt(p), same(second));
  });

  test('a library counts for its owner as long as it stands', () {
    final library = Library.create(const Position(x: 0, y: 0), ownerID: 'a');
    var state = GameState.empty().copyWith(buildings: [Farm.create(const Position(x: 1, y: 0), ownerID: 'b')]);
    expect(ResearchRules.hasLibrary(state, 'a'), isFalse);
    state = state.copyWith(buildings: [...state.buildings, library]);
    expect(ResearchRules.hasLibrary(state, 'a'), isTrue);
    expect(ResearchRules.hasLibrary(state, 'b'), isFalse);
    state = state.copyWith(buildings: [state.buildings.first]);
    expect(ResearchRules.hasLibrary(state, 'a'), isFalse);
  });

  test('the yield a trade cap asks for follows the buildings', () {
    Farm farm(int x, String owner) => Farm.create(Position(x: x, y: 0), ownerID: owner);
    final mine = Mine.create(const Position(x: 9, y: 0), ownerID: 'a');
    var state = GameState.empty().copyWith(buildings: [farm(1, 'a'), mine, farm(2, 'b')]);
    int collected(ResourceType type) =>
        state.collectResourcesForPlayer('a', ResourcesCollection.empty()).getAmount(type);
    for (final type in ResourceType.values) {
      expect(DealRules.roundYield(state, 'a', type), collected(type));
      expect(DealRules.roundYield(state, 'a', type), collected(type));
    }
    final one = DealRules.roundYield(state, 'a', ResourceType.stone);
    state = state.copyWith(buildings: [...state.buildings, Mine.create(const Position(x: 8, y: 0), ownerID: 'a')]);
    expect(DealRules.roundYield(state, 'a', ResourceType.stone), 2 * one);
  });
}
