import '../models/buildings/building.dart';
import '../models/combat/combat_system.dart';
import '../models/game/game_state.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';

/// Aircraft live off their airfields: they must end a round within their fuel
/// range of one of their own, and they recover there.
class AirRules {
  AirRules._();

  /// Share of its maximum health an aircraft loses per round out of fuel range.
  static const double outOfFuelDamage = 0.5;

  /// The distance from [unit] to its nearest own airfield (null: it has none).
  static int? distanceToAirfield(GameState state, Unit unit) {
    int? best;
    for (final b in state.buildings) {
      if (b.type != BuildingType.airfield || b.ownerID != unit.ownerID) continue;
      final d = b.position.manhattanDistance(unit.position);
      if (best == null || d < best) best = d;
    }
    return best;
  }

  /// Whether [unit] is within reach of an own airfield (always true for
  /// anything that needs no fuel).
  static bool inFuelRange(GameState state, Unit unit) {
    if (!unit.isAir || unit.spec.fuel == 0) return true;
    final d = distanceToAirfield(state, unit);
    return d != null && d <= unit.spec.fuel;
  }

  /// End of round: aircraft out of fuel range are damaged (and fall when
  /// nothing is left), aircraft on an airfield are fully repaired.
  static GameState endOfRound(GameState state) {
    var s = state;
    for (final unit in state.units.where((u) => u.isAir)) {
      if (!inFuelRange(s, unit)) {
        final damage = (unit.maxHealth * outOfFuelDamage).round();
        s = CombatSystem.damageUnit(s, unit, damage, unit.ownerID, isTower: true);
        continue;
      }
      final d = distanceToAirfield(s, unit);
      if (d == 0 && unit.currentHealth < unit.maxHealth) {
        final healed = unit.combatCapability != null
            ? unit.copyWith(
                combatCapability: unit.combatCapability!.copyWith(currentHealth: unit.maxHealth))
            : (unit as CivilianUnit).copyWithBase(currentHealth: unit.maxHealth);
        s = s.copyWith(units: s.units.map((u) => u.id == unit.id ? healed : u).toList());
      }
    }
    return s;
  }
}
