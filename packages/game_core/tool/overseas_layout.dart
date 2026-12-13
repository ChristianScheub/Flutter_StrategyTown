import 'dart:math';

import 'package:game_core/game_core.dart';

/// Maps where computer players are parted by water, for the acceptance test
/// (`tool/acceptance_sim.dart --layout ...`) and the overseas hunt: one
/// player (the islander) gets an island of its own, ringed by water.
///
///  * `ring`: the water is [water] tiles wide (wide: only boats cross it;
///    three or four: a bridge of dams does);
///  * `damring`: the same, crossed by a line of the islander's dams toward
///    the nearest other player (land units walk its own dams; the others take
///    them one by one).
///
/// The island is [inner] tiles round the islander's first settler; the other
/// players must start beyond [inner] + [water] of it (a large circle of the
/// starts, e.g. radius 70).
GameState overseasLayout(GameState state, String layout, String islander, {int inner = 28, int water = 20}) {
  final start = state.units.firstWhere((u) => u.ownerID == islander && u.type == UnitType.settler).position;
  final outer = inner + water;
  final tiles = <Tile>[];
  for (var dx = -outer; dx <= outer; dx++) {
    for (var dy = -outer; dy <= outer; dy++) {
      final r = sqrt(dx * dx + dy * dy);
      if (r < inner || r >= outer) continue;
      tiles.add(Tile(position: Position(x: start.x + dx, y: start.y + dy), type: TileType.water));
    }
  }
  var map = state.map.withTiles(tiles);
  var buildings = state.buildings;
  if (layout == 'damring') {
    // From the island straight toward the nearest other start, over the water.
    final others = [
      for (final u in state.units)
        if (u.ownerID != islander && u.type == UnitType.settler) u.position,
    ]..sort((a, b) => a.manhattanDistance(start).compareTo(b.manhattanDistance(start)));
    final to = others.first;
    final line = <Building>[];
    var p = start;
    for (var guard = 0; guard < 4 * outer; guard++) {
      final dx = to.x - p.x, dy = to.y - p.y;
      p = dx.abs() >= dy.abs() ? Position(x: p.x + dx.sign, y: p.y) : Position(x: p.x, y: p.y + dy.sign);
      final tile = map.getTile(p);
      if (tile.type != TileType.water) {
        if (p.manhattanDistance(start) >= inner) break;
        continue;
      }
      line.add(Building.create(BuildingType.dam, p, ownerID: islander));
      map = map.withTile(tile.copyWith(hasBuilding: true));
    }
    buildings = [...buildings, ...line];
  }
  return state.copyWith(map: map, buildings: buildings);
}
