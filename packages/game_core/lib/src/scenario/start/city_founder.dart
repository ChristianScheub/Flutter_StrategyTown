import 'package:game_world/game_world.dart' show RegionSite;

import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/same_sort.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../rules/build_rules.dart';
import '../faction.dart';

/// Founds the start cities of a faction on the land that is its own (moved from the Europe start, unchanged).
abstract final class CityFounder {
  /// How far from its site in the table (counted along the grid) a city may be moved to find a free grass tile of its
  /// faction: the ordinary generator makes forests and mountains in blocks, and a real city can lie in one. The capital
  /// may move farther, so that it stays the first city (the block of forest and mountain round Belgrade is about 16
  /// tiles wide: with 24 the capital of Serbia is at most 18 tiles from the real one in 12 seeds).
  static const int capitalReach = 24, cityReach = 10;

  /// The tiles around the origin by their distance (nearest first), up to [capitalReach].
  static final List<(int, int)> _spiral = () {
    final all = <(int, int)>[
      for (var dy = -capitalReach; dy <= capitalReach; dy++)
        for (var dx = -capitalReach; dx <= capitalReach; dx++)
          if (dx.abs() + dy.abs() <= capitalReach) (dx, dy),
    ];
    all.sortSame((a, b) {
      final d = (a.$1.abs() + a.$2.abs()).compareTo(b.$1.abs() + b.$2.abs());
      return d != 0 ? d : (a.$2 * 64 + a.$1).compareTo(b.$2 * 64 + b.$1);
    });
    return all;
  }();

  /// Founds a city of [owner] on the free grass tile of faction [factionIndex]
  /// nearest to [site], with the rule of the game (a settler, so that every
  /// condition is checked). Returns the new state and the tile, or null.
  static (GameState, Position)? foundNear(GameState state, String owner, RegionSite site, int factionIndex, int reach, FactionTerritory territory) {
    for (final (dx, dy) in _spiral) {
      if (dx.abs() + dy.abs() > reach) break;
      final x = site.x + dx, y = site.y + dy;
      if (territory.factionIndexAt(x, y) != factionIndex) continue;
      if (!state.map.getTileAt(x, y).canBuildOn) continue;
      final at = Position(x: x, y: y);
      final settler = UnitFactory.createUnit(UnitType.settler, at, ownerID: owner, currentTurn: state.turn);
      final result = BuildRules.foundCity(state.copyWith(units: [...state.units, settler]), owner, settler.id, setup: true);
      if (result.ok) return (result.state, at);
    }
    return null;
  }
}
