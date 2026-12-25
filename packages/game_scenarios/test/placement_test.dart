import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

/// The drawn maps of the lives place everything where it can stand.
void main() {
  setUpAll(Campaign.install);

  for (final m in [for (final c in Campaign.chapters.where((c) => c.id != 'foundations')) ...c.missions]) {
    test('${m.id} stands on its map: nothing in water or mountain, no two units on a tile', () {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      final spots = <String>{};
      for (final u in state.units) {
        final tile = state.map.getTile(u.position);
        expect(u.isNaval ? tile.type == TileType.water : tile.isWalkable, isTrue,
            reason: '${u.type.name} at ${u.position.x},${u.position.y}');
        expect(spots.add('${u.position.x},${u.position.y}'), isTrue, reason: 'two units at ${u.position.x},${u.position.y}');
        expect(state.getBuildingAt(u.position)?.ownerID ?? u.ownerID, u.ownerID, reason: 'on a foreign building');
      }
    });
  }
}
