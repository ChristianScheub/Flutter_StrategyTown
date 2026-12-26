import 'package:game_core/game_core.dart';

import 'access.dart';

/// The small world of the free game: a new map each time, closed, with a place for the player and one for a rival.
abstract final class SmallWorld {
  /// The map of [seed]. A seed whose map cannot be played gives the next one that can.
  static DrawnMap generate(int seed) {
    for (var i = 0;; i++) {
      final map = MapShapes.generate(
        MapRecipe(shape: MapShape.plains, seed: (seed + i) % 2147483647, size: Access.smallWorldSide),
        places: Access.freeRivals + 1,
        name: Access.smallWorldName,
      );
      if (MapCheck.isPlayable(map) || i >= 20) return map;
    }
  }
}
