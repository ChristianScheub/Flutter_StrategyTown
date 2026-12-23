import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// [CityArea.countrysideCityOf] looks through the cities of the asking player only, grouped once per area. It must pick the
/// city the look through all of them picks, in every state, also in an area taken over from an earlier one.
CityCenter? plain(CityArea area, String playerId, Position p) {
  CityCenter? best;
  for (final c in area.cities) {
    if (c.ownerID != playerId) continue;
    if (p.manhattanDistance(c.position) > CityArea.claimRadiusFor(c.level)) continue;
    if (best == null || c.level > best.level) best = c;
  }
  return best;
}

void main() {
  test('the city of a countryside is the one a look through all cities finds, over many states', () {
    const players = ['player', 'ai_player', 'third'];
    var found = 0;
    for (var seed = 1; seed <= 20; seed++) {
      GameRng.seed(seed);
      final random = Random(seed);
      Position anywhere() => Position(x: random.nextInt(40), y: random.nextInt(40));
      Building city() {
        var c = Building.create(BuildingType.cityCenter, anywhere(), ownerID: players[random.nextInt(3)]);
        return c.copyWith(level: 1 + random.nextInt(5));
      }

      var state = GameState.empty().copyWith(map: TileMap(seed: seed), buildings: [
        for (var i = 0; i < 25; i++) city(),
        for (var i = 0; i < 20; i++) Building.create(BuildingType.farm, anywhere(), ownerID: players[random.nextInt(3)]),
      ]);
      for (var step = 0; step < 15; step++) {
        final area = CityArea.of(state);
        for (final id in [...players, 'nobody']) {
          for (var i = 0; i < 120; i++) {
            final p = anywhere();
            final expected = plain(area, id, p);
            expect(area.countrysideCityOf(id, p), same(expected), reason: 'seed $seed step $step $id $p');
            if (expected != null) found++;
          }
        }
        // A city built, lost, taken over or grown; or only hit (the area is then taken over, with other city objects).
        final buildings = [...state.buildings];
        final cities = [for (var i = 0; i < buildings.length; i++) if (buildings[i] is CityCenter) i];
        final at = cities[random.nextInt(cities.length)];
        switch (random.nextInt(5)) {
          case 0:
            buildings.add(city());
          case 1:
            if (cities.length > 3) buildings.removeAt(at);
          case 2:
            buildings[at] = buildings[at].copyWith(ownerID: players[random.nextInt(3)]);
          case 3:
            buildings[at] = buildings[at].copyWith(level: 1 + random.nextInt(5));
          default:
            buildings[at] = buildings[at].copyWith(currentHealth: 1 + random.nextInt(50));
        }
        state = state.copyWith(buildings: buildings);
      }
    }
    expect(found, greaterThan(5000));
  });
}
