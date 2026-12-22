import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../rules/city_area.dart';
import '../faction.dart';
import '../presets/city_preset.dart';

/// Makes sure every faction has iron near its capital (moved from the Europe start, unchanged).
abstract final class StartIron {
  /// Iron lies only on mountains, so some small flat countries have none. A faction without iron within [ironReach]
  /// tiles of its capital gets [ironDeposits] deposits (a mountain with iron) outside its city land.
  static const int ironReach = 12;
  static const int ironDeposits = 2;
  static const int ironAmount = 40;

  /// Gives the country at [factionIndex] iron deposits when it has none near its capital.
  static GameState ensure(GameState state, int factionIndex, Position capital, FactionTerritory territory, {required CityPreset preset}) {
    final map = state.map;
    for (var dy = -ironReach; dy <= ironReach; dy++) {
      for (var dx = -ironReach; dx <= ironReach; dx++) {
        final x = capital.x + dx, y = capital.y + dy;
        if (territory.factionIndexAt(x, y) == factionIndex && map.getTileAt(x, y).resourceType == ResourceType.iron) return state;
      }
    }
    final area = CityArea.of(state);
    final placed = <Position>[];
    final tiles = <Tile>[];
    // Outside the core of the capital as it will be (see [CityPreset.capitalLevel]) and, with a ring of walls round it
    // ([CityPreset.wallRing]), outside the ring too: the core reaches at most two tiles beyond its radius and the ring is one
    // more, so the deposits start three tiles after the radius (else a wall would cover them, as the ring lies on any land).
    final first = CityArea.radiusFor(preset.capitalLevel) + (preset.wallRing ? 4 : 1);
    // And beyond the core and the ring of every city, those of the others too: the cores grow when the cities are built up.
    final apart = CityArea.radiusFor(preset.capitalLevel) + 3;
    final centres = preset.wallRing ? [for (final b in state.buildings) if (b.type == BuildingType.cityCenter) b.position] : const <Position>[];
    for (var dist = first; dist <= 9 && tiles.length < ironDeposits; dist++) {
      for (var dy = -dist; dy <= dist && tiles.length < ironDeposits; dy++) {
        for (var dx = -dist; dx <= dist && tiles.length < ironDeposits; dx++) {
          if (dx.abs() + dy.abs() != dist) continue;
          final p = Position(x: capital.x + dx, y: capital.y + dy);
          if (territory.factionIndexAt(p.x, p.y) != factionIndex) continue;
          final t = map.getTile(p);
          if (!t.canBuildOn || area.cityAt(p) != null) continue;
          if (centres.any((c) => c.manhattanDistance(p) <= apart)) continue;
          if (placed.any((q) => q.manhattanDistance(p) < 3)) continue;
          placed.add(p);
          tiles.add(t.copyWith(type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: ironAmount));
        }
      }
    }
    return tiles.isEmpty ? state : state.copyWith(map: map.withTiles(tiles));
  }
}
