import 'dart:math';

import '../models/buildings/building.dart';
import '../models/resource/resource.dart';

/// The growth of farms, lumber camps and mines per upgrade ("Balanced"): the
/// one place where the yield and the cost of their upgrades are defined.
/// Buildings, the upgrade panel, [UpgradePayback], the computer players and
/// the auto-upgrade all go through these numbers.
///
/// Up to level [lastLegacyLevel] every upgrade multiplies the stored yield by
/// [legacyYieldFactor] (the original curve, fast at the start). From level
/// [growthFromLevel] on the yield grows by [yieldGrowth] and the cost by
/// [costGrowth] per level, starting at the values of level 7:
///
///     yield(L) = yield(7) * yieldGrowth ^ (L - 7)
///     cost(L)  = cost(7)  * costGrowth  ^ (L - 7)      (L = 8, 9, ...)
///
/// A level costs a little more than it yields, so every further level pays
/// back a bit slower and the total income grows polynomially instead of
/// exponentially. The cost of the levels 1 to 6 (base cost times a factor
/// that rises 20 % a level) and of level 7 (twice the yield it adds) is as it
/// always was; there is no five-fold rule any more above level 7.
class EconomyRules {
  EconomyRules._();

  /// The first level whose upgrade follows the slower curve.
  static const int growthFromLevel = 8;

  /// The last level reached with the original curve.
  static const int lastLegacyLevel = growthFromLevel - 1;

  /// Stored yield factor per upgrade up to [lastLegacyLevel].
  static const double legacyYieldFactor = 1.4;

  /// Stored yield factor per upgrade from [growthFromLevel] on.
  static const double yieldGrowth = 1.2;

  /// Cost factor per level from [growthFromLevel] on.
  static const double costGrowth = 1.32;

  /// The level from which an upgrade is paid in what the building produces
  /// (levels 1 to 6 cost what they always did).
  static const int paidInYieldFromLevel = 7;

  /// The most rounds of payback the computer players and the auto-upgrade of
  /// a player accept by default.
  static const int defaultMaxPayback = 60;

  /// Whether [type] is a building whose upgrades follow these rules.
  static bool isProducer(BuildingType type) =>
      type == BuildingType.farm || type == BuildingType.mine || type == BuildingType.lumberCamp;

  /// The stored yield of one resource after an upgrade to [newLevel], given
  /// the [stored] yield of the level before.
  static int nextStoredYield(int stored, int newLevel) {
    final factor = newLevel < growthFromLevel ? legacyYieldFactor : yieldGrowth;
    return min((stored * factor).round(), Resource.maxAmount);
  }

  /// The stored yield of a building with the base yield [base] at [level].
  static int storedYieldAt(int base, int level) {
    var s = base;
    for (var l = 2; l <= level; l++) {
      s = nextStoredYield(s, l);
    }
    return s;
  }

  /// What the original curve (x1.4 for each level) gave at [level]; only
  /// used for the cost of the upgrade of level 7.
  static int _legacyStoredYieldAt(int base, int level) {
    var s = base;
    for (var l = 2; l <= level; l++) {
      s = (s * legacyYieldFactor).round();
    }
    return s;
  }

  /// The cost of the upgrade of a [type] building from [level] to the next
  /// (farm, lumber camp or mine), or null below [paidInYieldFromLevel],
  /// where the cost is base cost times factor (see [Building.getUpgradeCost]).
  static Map<ResourceType, int>? paidUpgradeCost(BuildingType type, int level) {
    if (!isProducer(type) || level < paidInYieldFromLevel) return null;
    final bases = baseProductionValues[type];
    if (bases == null) return null;
    final atSeven = <ResourceType, int>{};
    bases.forEach((res, base) {
      // Twice what the next upgrade adds on the original curve (it was the
      // yield that the old display showed, with its extra 20 % a level).
      int shown(int lvl) => (_legacyStoredYieldAt(base, lvl) * (1.0 + (lvl - 1) * 0.2)).round();
      final gain = shown(paidInYieldFromLevel + 1) - shown(paidInYieldFromLevel);
      if (gain > 0) atSeven[res] = 2 * gain;
    });
    if (level == paidInYieldFromLevel) return atSeven;
    final factor = pow(costGrowth, level - paidInYieldFromLevel);
    return {for (final e in atSeven.entries) e.key: max(1, min((e.value * factor).round(), Resource.maxAmount * 2))};
  }

  /// The percentage by which the yield rises with the upgrade of a building
  /// at [level] (40 up to level 7, 20 above).
  static int yieldPercentOfUpgrade(int level) =>
      (((level + 1 < growthFromLevel ? legacyYieldFactor : yieldGrowth) - 1) * 100).round();
}
