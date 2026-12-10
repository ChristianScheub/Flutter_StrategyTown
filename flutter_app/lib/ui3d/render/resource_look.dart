import 'package:game_core/game_core.dart';

/// How full a resource on a tile looks: the map shows a rich deposit, one
/// that has been worked, one that is nearly used up, and (for forests) a
/// cut forest, so the player sees what harvesting did.
abstract final class ResourceLook {
  /// 3: full, 2: worked, 1: nearly gone, 0: nothing left to harvest.
  static int stage(Tile t) {
    final type = t.resourceType;
    if (type == null || t.resourceAmount <= 0) return 0;
    final f = t.resourceAmount / fullAmount(type, t.type);
    if (f > 0.6) return 3;
    if (f > 0.3) return 2;
    return 1;
  }

  /// About what a fresh tile holds (as the map maker deals them out).
  static int fullAmount(ResourceType type, TileType tile) {
    if (tile == TileType.water) return 100; // fish
    return switch (type) {
      ResourceType.wood => 40,
      ResourceType.iron => 42,
      ResourceType.stone || ResourceType.food => 25,
    };
  }

  /// What the player gets there, in words for numbers on the map.
  static String name(ResourceType type) => switch (type) {
        ResourceType.wood => 'wood',
        ResourceType.stone => 'stone',
        ResourceType.iron => 'iron',
        ResourceType.food => 'food',
      };
}
