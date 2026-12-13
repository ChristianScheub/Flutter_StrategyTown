import 'dart:math';

import '../models/resource/resource.dart';

/// How a city grows with its level: the radius of its core, the building
/// sites it holds at least, and what each upgrade costs. One source of truth
/// for [CityArea] and [Building.getUpgradeCost]; see docs/city-fall.md.
class CityGrowth {
  CityGrowth._();

  /// The radius never grows beyond this.
  static const int maxRadius = 20;

  /// The highest city level (the radius has reached [maxRadius] by then; the
  /// cost of the upgrades makes the levels above ~30 unreachable in practice).
  static const int maxLevel = 63;

  /// The radius of the core of a city of [level]: 2 up to level 2, 3 for
  /// levels 3-4, then +1 every 2 levels up to level 10 (L5-6: 4, L7-8: 5,
  /// L9-10: 6), then +1 every 4 levels (L11-14: 7, ...), at most [maxRadius]
  /// (from level 63 on).
  static int radiusFor(int level) {
    final int r;
    if (level <= 2) {
      r = 2;
    } else if (level <= 4) {
      r = 3;
    } else if (level <= 10) {
      r = 3 + (level - 4 + 1) ~/ 2;
    } else {
      r = 6 + (level - 10 + 3) ~/ 4;
    }
    return r > maxRadius ? maxRadius : r;
  }

  /// How many building sites a core has at least (the core is filled up with
  /// the nearest grass tiles to get there): 4 per step of the radius, i.e.
  /// 8 / 12 / 16 for radius 2 / 3 / 4 as ever, 80 at radius 20.
  static int minSitesFor(int level) => 4 * radiusFor(level);

  /// The base of the upgrade cost above level 5 (in all resources together)
  /// and its growth per level.
  static const int costBase = 1500;
  static const double costGrowth = 1.8;

  /// Extra price of the upgrade that makes the radius grow.
  static const double radiusSurcharge = 1.5;

  /// What the upgrade from [level] to the next level costs in all resources
  /// together, or null below level 5 (those keep the classic formula:
  /// base cost x 1.5 x (1 + 0.2 x (level - 1))). From level 5 on:
  /// `1500 x 1.8^(level - 5)`, x1.5 when the radius grows. Saturates.
  static double? totalUpgradeCost(int level) {
    if (level < 5) return null;
    final v = costBase * pow(costGrowth, level - 5) * (radiusFor(level + 1) > radiusFor(level) ? radiusSurcharge : 1.0);
    return v;
  }

  /// The cost of that upgrade split like the base cost of a city
  /// (wood : stone : food = 2 : 2 : 1), each clamped to twice the store limit
  /// (so that the upgrade counts as impossible, see [Building.atMaxLevel]).
  static Map<ResourceType, int>? upgradeCost(int level, Map<ResourceType, int> baseCosts) {
    final total = totalUpgradeCost(level);
    if (total == null) return null;
    final sum = baseCosts.values.fold<int>(0, (a, b) => a + b);
    final cap = Resource.maxAmount * 2;
    return {
      for (final e in baseCosts.entries)
        e.key: (() {
          final v = total * e.value / sum;
          return v >= cap ? cap : max(1, v.round());
        })(),
    };
  }
}
