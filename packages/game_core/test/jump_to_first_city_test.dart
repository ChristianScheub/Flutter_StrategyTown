import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

void main() {
  Building city(String owner, int x) => Building.create(BuildingType.cityCenter, Position(x: x, y: 3), ownerID: owner);

  ProviderContainer game(List<Building> buildings) {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = GameState(
      map: TileMap(seed: 1),
      units: const [],
      buildings: buildings,
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    c.read(gameStateProvider.notifier).loadGameState(s);
    return c;
  }

  test('"Go to city" goes to and selects the own city, also when a rival\'s stands first in the list', () {
    final mine = city('player', 9);
    final c = game([city('ai_player', 2), mine]);
    final shown = <Position>[];
    c.read(mapJumpTargetProvider.notifier).state = MapJumpTarget()..show = shown.add;
    c.read(gameStateProvider.notifier).jumpToFirstCity();
    expect(shown, [mine.position]);
    expect(c.read(gameStateProvider).cameraPosition, mine.position);
    expect(c.read(selectionProvider).buildingId, mine.id);
  });

  test('without an own city it does nothing', () {
    final c = game([city('ai_player', 2)]);
    final shown = <Position>[];
    c.read(mapJumpTargetProvider.notifier).state = MapJumpTarget()..show = shown.add;
    c.read(gameStateProvider.notifier).jumpToFirstCity();
    expect(shown, isEmpty);
    expect(c.read(gameStateProvider).cameraPosition, const Position(x: 0, y: 0));
  });
}
