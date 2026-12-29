// The situations of the parity test stand as described: the directed and the free side start from the same board.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/parity_scenes.dart';

List<String> _board(GameState s) => [
      for (final u in s.units) '${u.type.name} ${u.ownerID} ${u.position.x},${u.position.y} ${u.currentHealth}',
      for (final b in s.buildings) '${b.type.name} ${b.ownerID} ${b.position.x},${b.position.y} ${b.currentHealth}',
      '${s.cargo.length} ${s.mines}',
      for (final p in s.playerManager.playerIds) '$p ${s.getPlayerResources(p).getAmount(ResourceType.food)}',
    ];

void main() {
  test('the names are unique', () {
    expect({for (final s in parityScenes) s.name}, hasLength(parityScenes.length));
  });

  for (final scene in parityScenes) {
    test('${scene.name}: the same board for the directed and the free side', () {
      GameRng.seed(3);
      final directed = scene.start(directed: true);
      GameRng.seed(3);
      final free = scene.start(directed: false);
      expect(_board(directed), _board(free));
      expect(directed.scenario!.seats[playerIn(directed, me)], SeatRole.directed);
      expect(free.scenario!.seats.values, isNot(contains(SeatRole.directed)));
      expect(directed.fogOfWar, isFalse);
    });
  }
}
