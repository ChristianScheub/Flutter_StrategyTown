import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../rules/build_rules.dart';
import '../../rules/territory.dart';
import 'ai_view.dart';

/// The work there is for farmers: the wheat fields round the cities.
abstract final class FarmWork {
  /// How far round a city a field counts, as far as a farm site is looked for.
  static const radius = 9;

  /// The fields within [radius] of a city of [v] that a farmer can use: free for a farm, or with wheat left to harvest on
  /// land that is not another player's. Counts up to [limit] and stops there, so where there is wheat the search ends at
  /// the first cities.
  static int fields(AiView v, int limit) {
    if (limit <= 0) return 0;
    final seen = <Position>{};
    for (final city in v.myCities) {
      final cx = city.position.x, cy = city.position.y;
      for (var dy = -radius; dy <= radius; dy++) {
        final left = radius - dy.abs();
        for (var dx = -left; dx <= left; dx++) {
          final t = v.state.map.getTileAt(cx + dx, cy + dy);
          if (!t.isFarmland || seen.contains(t.position)) continue;
          final forFarm = !t.hasBuilding && BuildRules.zoneError(v.state, v.me, BuildingType.farm, t.position) == null;
          if (!forFarm) {
            if (t.resourceAmount <= 0) continue;
            final owner = Territory.of(v.state).ownerAt(t.position);
            if (owner != null && owner != v.me) continue;
          }
          seen.add(t.position);
          if (seen.length >= limit) return limit;
        }
      }
    }
    return seen.length;
  }
}
