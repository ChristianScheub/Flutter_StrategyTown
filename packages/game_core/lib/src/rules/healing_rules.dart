import 'air/air_bases.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';
import 'heal_zones.dart';

/// Wounded units recover at the end of a round on land of their owner, the more the nearer they are to a city: in full next to an
/// own city centre (a combat unit also next to its barracks), half on the rest of a city's core, a quarter on other own land
/// (see [HealZone]). On land nobody owns they recover a quarter only with the research that allows it, on the land of another
/// player not at all.
class HealingRules {
  HealingRules._();

  /// Share of maximum health restored per round (at least [minHeal]) when the research gives no more.
  static const double healFraction = 0.2;
  static const int minHeal = 5;

  /// [zoneOf] says where a unit stands (see [HealZones]). [blocked] (events: a plague) says a unit does not recover at all, and
  /// [bonusFor] adds to the share it recovers in a city.
  static List<Unit> heal(List<Unit> units, HealZone Function(Unit unit) zoneOf,
      {double Function(String owner)? fractionFor,
      bool Function(String owner)? healsAnywhere,
      bool Function(Unit unit)? blocked,
      double Function(Unit unit)? bonusFor}) {
    // The rates depend on the owner only: asked once per owner, and only for units that are hurt.
    final fractions = <String, double>{};
    final anywhere = <String, bool>{};
    return [
      for (final u in units)
        // Aircraft are repaired on their base and only there ([AirRules.endOfRound]).
        u.currentHealth >= u.maxHealth || AirBases.isBased(u) || (blocked != null && blocked(u))
            ? u
            : _healed(
                u,
                zoneOf(u),
                (fractions.putIfAbsent(u.ownerID, () => fractionFor?.call(u.ownerID) ?? healFraction)) +
                    (bonusFor == null ? 0.0 : bonusFor(u)),
                anywhere.putIfAbsent(u.ownerID, () => healsAnywhere?.call(u.ownerID) ?? false)),
    ];
  }

  static Unit _healed(Unit unit, HealZone zone, double fraction, bool anywhere) {
    if (zone == HealZone.foreign || zone == HealZone.unclaimed && !anywhere) return unit;
    final amount = (unit.maxHealth * fraction * zone.share).round().clamp(minHeal, unit.maxHealth);
    final health = (unit.currentHealth + amount).clamp(0, unit.maxHealth);
    return unit.combatCapability != null
        ? unit.copyWith(combatCapability: unit.combatCapability!.copyWith(currentHealth: health))
        : (unit as CivilianUnit).copyWithBase(currentHealth: health);
  }
}
