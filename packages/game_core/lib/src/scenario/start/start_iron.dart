import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../rules/city_area.dart';
import '../faction.dart';
import '../presets/city_preset.dart';
import '../../models/buildings/building.dart';
import 'city_builder.dart';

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
    // The cores as they will be: where the cities of a profile are built higher than usual (not built up yet here), no
    // deposit may be laid where one of their cores will reach.
    final area = CityArea.of(preset.cityLevel <= CityPreset.modern.cityLevel
        ? state
        : state.copyWith(buildings: [
            for (final b in state.buildings) b.type == BuildingType.cityCenter ? CityBuilder.leveled(b, preset.cityLevel) : b,
          ]));
    final placed = <Position>[];
    final tiles = <Tile>[];
    // Outside the core of the capital as it will be (see [CityPreset.capitalLevel]) and within its countryside.
    for (var dist = CityArea.radiusFor(preset.capitalLevel) + 1; dist <= 9 && tiles.length < ironDeposits; dist++) {
      for (var dy = -dist; dy <= dist && tiles.length < ironDeposits; dy++) {
        for (var dx = -dist; dx <= dist && tiles.length < ironDeposits; dx++) {
          if (dx.abs() + dy.abs() != dist) continue;
          final p = Position(x: capital.x + dx, y: capital.y + dy);
          if (territory.factionIndexAt(p.x, p.y) != factionIndex) continue;
          final t = map.getTile(p);
          if (!t.canBuildOn || area.cityAt(p) != null) continue;
          if (placed.any((q) => q.manhattanDistance(p) < 3)) continue;
          placed.add(p);
          tiles.add(t.copyWith(type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: ironAmount));
        }
      }
    }
    return tiles.isEmpty ? state : state.copyWith(map: map.withTiles(tiles));
  }
}
