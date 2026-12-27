import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

/// The drawn maps of the lives place everything where it can stand.
void main() {
  setUpAll(Campaign.install);

  for (final m in [for (final c in Campaign.chapters.where((c) => c.id != 'foundations')) ...c.missions]) {
    test('${m.id} stands on its map: nothing in water or mountain, no two units on a tile, aircraft on their bases', () {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      final spots = <String>{};
      for (final u in state.units) {
        // Aircraft stand on a base of their own, several to one, and no more than it has seats.
        if (AirBases.isBased(u)) {
          final at = '${u.type.name} at ${u.position.x},${u.position.y}';
          expect(AirBases.hasBaseAt(state, u.ownerID, u.position), isTrue, reason: 'no base: $at');
          expect(AirBases.aircraftAt(state, u.ownerID, u.position).length,
              lessThanOrEqualTo(AirBases.seatsAt(state, u.ownerID, u.position)), reason: 'base overfull: $at');
          continue;
        }
        final tile = state.map.getTile(u.position);
        expect(u.isNaval ? tile.type == TileType.water : tile.isWalkable, isTrue,
            reason: '${u.type.name} at ${u.position.x},${u.position.y}');
        expect(spots.add('${u.position.x},${u.position.y}'), isTrue, reason: 'two units at ${u.position.x},${u.position.y}');
        expect(state.getBuildingAt(u.position)?.ownerID ?? u.ownerID, u.ownerID, reason: 'on a foreign building');
      }
    });
  }
}
