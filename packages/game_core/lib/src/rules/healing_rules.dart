import '../models/buildings/building.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';

/// Wounded units recover at the end of a round when they stand in or right
/// next to one of their own cities. Soldiers also recover at their barracks.
class HealingRules {
  HealingRules._();

  /// Share of maximum health restored per round (at least [minHeal]).
  static const double healFraction = 0.2;
  static const int minHeal = 5;

  /// [blocked] (events: a plague) says a unit does not recover at all, and
  /// [bonusFor] adds to the share it recovers in a city.
  static List<Unit> heal(List<Unit> units, List<Building> buildings,
      {double Function(String owner)? fractionFor,
      bool Function(String owner)? healsAnywhere,
      bool Function(Unit unit)? blocked,
      double Function(Unit unit)? bonusFor}) {
    final homes = buildings
        .where((b) => b.type == BuildingType.cityCenter || b.type == BuildingType.barracks)
        .toList();
    // The rates depend on the owner only: asked once per owner, and only for
    // units that are hurt.
    final fractions = <String, double>{};
    final anywhere = <String, bool>{};
    return [
      for (final u in units)
        u.currentHealth >= u.maxHealth || (blocked != null && blocked(u))
            ? u
            : _healed(
                u,
                homes,
                (fractions.putIfAbsent(u.ownerID, () => fractionFor?.call(u.ownerID) ?? healFraction)) +
                    (bonusFor == null ? 0.0 : bonusFor(u)),
                anywhere.putIfAbsent(u.ownerID, () => healsAnywhere?.call(u.ownerID) ?? false)),
    ];
  }

  static Unit _healed(Unit unit, List<Building> homes, double fraction, bool anywhere) {
    if (unit.currentHealth >= unit.maxHealth) return unit;
    final inCare = homes.any((b) =>
        b.ownerID == unit.ownerID &&
        (b.type == BuildingType.cityCenter || unit.isCombatUnit) &&
        b.position.manhattanDistance(unit.position) <= 1);
    if (!inCare && !anywhere) return unit;
    // Away from home a unit recovers a quarter of the normal rate.
    final rate = inCare ? fraction : fraction / 4;
    final amount = (unit.maxHealth * rate).round().clamp(minHeal, unit.maxHealth);
    final health = (unit.currentHealth + amount).clamp(0, unit.maxHealth);
    return unit.combatCapability != null
        ? unit.copyWith(combatCapability: unit.combatCapability!.copyWith(currentHealth: health))
        : (unit as CivilianUnit).copyWithBase(currentHealth: health);
  }
}
