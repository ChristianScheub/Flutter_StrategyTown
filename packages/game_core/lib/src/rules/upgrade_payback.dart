import '../models/buildings/building.dart';
import '../models/buildings/farm.dart';
import '../models/buildings/lumber_camp.dart';
import '../models/buildings/mine.dart';
import '../models/game/game_state.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import 'city_area.dart';
import 'research_rules.dart';

/// How good the payback of an upgrade is: a hint for the display only (it
/// changes no rule).
enum PaybackTone { good, ok, slow }

/// When the upgrade of a farm, a lumber camp or a mine pays itself back.
///
/// Definition (the one the computer players use, with the real gain):
///
///     rounds = cost / gain
///
/// - cost: what the player really pays, after the discount of research
///   ([ResearchRules.upgradeCost]);
/// - gain: what the building brings more each round after the upgrade, as
///   the game pays it out: the stored yield of the next level minus the
///   stored yield now, times the multiplier of research, bonus buildings and
///   countryside. (The figure of [Building.getProduction] is not it: that one
///   adds another +20 % per level which the income never sees.)
/// - Several resources are summed with the same weights on both sides, as
///   the computer players do: food and wood 1, stone 1.4, iron 2.5.
///
/// Pure arithmetic on the state: nothing here changes a rule or a formula.
class UpgradePayback {
  /// What a unit of each resource is worth when cost is weighed against gain.
  static const Map<ResourceType, double> worth = {
    ResourceType.food: 1.0,
    ResourceType.wood: 1.0,
    ResourceType.stone: 1.4,
    ResourceType.iron: 2.5,
  };

  /// Up to this many rounds the payback is "good", up to [okWithin] "ok",
  /// above "slow".
  static const int goodWithin = 10;
  static const int okWithin = 30;

  /// Above this many rounds the display says "more than 60 rounds".
  static const int shownUpTo = 60;

  /// What the upgrade costs the player.
  final Map<ResourceType, int> cost;

  /// What the building brings more each round afterwards.
  final Map<ResourceType, int> gain;

  /// The payback in rounds (infinity when the upgrade brings nothing).
  final double rounds;

  const UpgradePayback._(this.cost, this.gain, this.rounds);

  /// The worth of [m] with the weights of [worth].
  static double valueOf(Map<ResourceType, int> m) {
    var sum = 0.0;
    for (final e in m.entries) {
      sum = sum + e.value * (worth[e.key] ?? 1.0);
    }
    return sum;
  }

  /// The payback of upgrading [b] with the given [cost] (default: its cost
  /// before any discount) when each stored yield counts [multiplier] times.
  /// Null for a building that does not pay back through yield, or one that
  /// cannot be upgraded.
  static UpgradePayback? forStored(Building b, {Map<ResourceType, int>? cost, double multiplier = 1.0}) {
    if (!pays(b) || b.atMaxLevel) return null;
    final next = b.upgrade();
    final before = storedYield(b), after = storedYield(next);
    final gain = <ResourceType, int>{};
    for (final e in after.entries) {
      final g = (e.value * multiplier).round() - ((before[e.key] ?? 0) * multiplier).round();
      if (g > 0) gain[e.key] = g;
    }
    final paid = cost ?? b.getUpgradeCost();
    final rounds = gain.isEmpty ? double.infinity : valueOf(paid) / valueOf(gain).clamp(1.0, double.infinity);
    return UpgradePayback._(Map.unmodifiable(paid), Map.unmodifiable(gain), rounds);
  }

  /// The payback of upgrading [b] for [playerId] in [state]: with the cost
  /// after research discounts and the yield multiplier it really has. Null
  /// when [b] does not pay back through yield or is at its highest level.
  static UpgradePayback? of(GameState state, String playerId, Building b) {
    if (!pays(b) || b.atMaxLevel) return null;
    return forStored(
      b,
      cost: ResearchRules.upgradeCost(state, playerId, b),
      multiplier: yieldMultiplier(state, b),
    );
  }

  /// Whether the upgrade of [b] is paid back through its yield (farms,
  /// lumber camps, mines); barracks, harbours and the like are not.
  static bool pays(Building b) => b is Farm || b is LumberCamp || b is Mine;

  /// What [b] yields before multipliers (the stored values); empty for a
  /// building that yields nothing.
  static Map<ResourceType, int> storedYield(Building b) => switch (b) {
        Farm f => {ResourceType.food: f.foodPerTurn},
        LumberCamp c => {ResourceType.wood: c.woodPerTurn},
        Mine m => {
            if (m.stonePerTurn > 0) ResourceType.stone: m.stonePerTurn,
            if (m.ironPerTurn > 0) ResourceType.iron: m.ironPerTurn,
          },
        _ => const {},
      };

  /// The factor the stored yield of [b] is paid out with: research and bonus
  /// buildings plus the countryside of its city.
  static double yieldMultiplier(GameState state, Building b) {
    final kind = switch (b) {
      Farm _ => YieldKind.food,
      LumberCamp _ => YieldKind.wood,
      _ => YieldKind.minerals,
    };
    return ResearchRules.yieldMultiplier(state, b.ownerID, kind) +
        CityArea.of(state).countrysideBonus(b.ownerID, b.position);
  }

  /// What [b] brings its owner each round, research, bonus buildings and
  /// countryside included (empty for a building that brings nothing).
  static Map<ResourceType, int> yieldPerRound(GameState state, Building b) {
    if (!pays(b)) return const {};
    final m = yieldMultiplier(state, b);
    return {for (final e in storedYield(b).entries) e.key: (e.value * m).round()};
  }

  /// Whether the upgrade brings anything.
  bool get paysBack => gain.isNotEmpty;

  /// The payback as a whole number of rounds (rounded up, at least 1); null
  /// when it takes more than [shownUpTo] rounds or never.
  int? get shownRounds {
    if (!rounds.isFinite || rounds > shownUpTo) return null;
    final n = rounds.ceil();
    return n < 1 ? 1 : n;
  }

  PaybackTone get tone => rounds <= goodWithin
      ? PaybackTone.good
      : rounds <= okWithin
          ? PaybackTone.ok
          : PaybackTone.slow;
}
