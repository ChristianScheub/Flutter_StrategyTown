import '../models/game/type_counts.dart';
import '../models/buildings/buildings_by_owner.dart';
import '../models/game/game_state.dart';
import '../models/resource/resource.dart';
import '../models/buildings/farm.dart';
import '../models/research/technology.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import '../models/units/civilian/unit_base_classes.dart';
import 'city_area.dart';
import 'event_rules.dart';
import 'research_rules.dart';

/// Food upkeep: every unit eats each round (see [UnitSpec.upkeep]), reduced by
/// the logistics technologies. If the food runs out, units starve: they lose
/// health every round and desert when it is gone.
class UpkeepRules {
  UpkeepRules._();

  /// Share of maximum health a unit loses per round of starvation.
  static const double starvationShare = 0.10;
  static const int starvationMinimum = 3;

  /// Food [playerId]'s units eat per round.
  static int upkeepOf(GameState state, String playerId) {
    // From the counts by type, which follow a single change of the list, instead of a walk over every unit of the game.
    final counts = TypeCounts.unitsOf(state.units, playerId);
    var total = 0;
    if (counts != null) {
      for (var i = 0; i < counts.length; i++) {
        total += counts[i] * _upkeepByType[i];
      }
    }
    return (total * ResearchRules.upkeepFactor(state, playerId)).ceil();
  }

  static final List<int> _upkeepByType = [for (final t in UnitType.values) UnitSpecs.of(t).upkeep];

  /// [upkeepOf] from [units], which hold every unit of [playerId] (all units,
  /// or only that player's).
  static int upkeepAmong(GameState state, String playerId, List<Unit> units) {
    var total = 0;
    for (final u in units) {
      if (u.ownerID == playerId) total += u.spec.upkeep;
    }
    return (total * ResearchRules.upkeepFactor(state, playerId)).ceil();
  }

  /// Food [playerId]'s farms and boats bring in per round (before upkeep).
  static int foodIncome(GameState state, String playerId) {
    // What [GameState.collectResourcesForPlayer] adds to the food, summed
    // directly instead of building every resource collection on the way.
    final food = ResearchRules.yieldMultiplier(state, playerId, YieldKind.food);
    // Kept per list of buildings, player and multiplier (asked by every AI
    // plan while the buildings stay the same).
    // Weather (events) changes the yield without any building changing, so
    // what it was worked out under is part of the key (empty without events).
    final weather = EventRules.foodKey(state, playerId);
    final kept = _incomes[state.buildings] ??= _Incomes();
    if (kept.multiplier[playerId] == food && (kept.weather[playerId] ?? '') == weather) return kept.total[playerId]!;
    var total = 0;
    final area = CityArea.of(state);
    for (final building in BuildingsByOwner.of(state.buildings, playerId)) {
      if (building is Farm) {
        final base = (building.foodPerTurn * (food + area.countrysideBonus(playerId, building.position))).round();
        total += weather.isEmpty ? base : (base * EventRules.foodFactor(state, playerId, building.position)).round();
      }
    }
    kept.multiplier[playerId] = food;
    kept.weather[playerId] = weather;
    kept.total[playerId] = total;
    return total;
  }

  static final Expando<_Incomes> _incomes = Expando();

  /// Income minus upkeep: what the food stock changes by per round.
  static int netFood(GameState state, String playerId) =>
      foodIncome(state, playerId) - upkeepOf(state, playerId);

  /// End of a round: the units eat. Call after the income was collected.
  static GameState apply(GameState state) {
    var s = state;
    for (final playerId in state.playerManager.playerIds) {
      final cost = upkeepOf(s, playerId);
      if (cost == 0) continue;
      final resources = s.getPlayerResources(playerId);
      final have = resources.getAmount(ResourceType.food);
      if (have >= cost) {
        s = s.updatePlayerResources(playerId, resources.subtract(ResourceType.food, cost));
        continue;
      }
      // Not enough: the stock is eaten up and the units starve.
      s = s.updatePlayerResources(
          playerId, have > 0 ? resources.subtract(ResourceType.food, have) : resources);
      s = _starve(s, playerId);
    }
    return s.cleanedCargo();
  }

  /// Where set, the ids of the units that desert in [_starve] are added to it.
  /// Only for the event log (a readable trace): it never changes a state.
  static Set<String>? deserterLog;

  static GameState _starve(GameState state, String playerId) {
    final units = <Unit>[];
    for (final u in state.units) {
      if (u.ownerID != playerId) {
        units.add(u);
        continue;
      }
      final loss = (u.maxHealth * starvationShare).round().clamp(starvationMinimum, u.maxHealth);
      final left = u.currentHealth - loss;
      if (left <= 0) {
        deserterLog?.add(u.id);
        continue; // deserts
      }
      final cap = u.combatCapability;
      units.add(cap != null
          ? u.copyWith(combatCapability: cap.copyWith(currentHealth: left))
          : (u as CivilianUnit).copyWithBase(currentHealth: left));
    }
    return state.copyWith(units: units);
  }
}

/// See [UpkeepRules.foodIncome]: per player the multiplier and the total.
final class _Incomes {
  final Map<String, double> multiplier = {};
  final Map<String, String> weather = {};
  final Map<String, int> total = {};
}
