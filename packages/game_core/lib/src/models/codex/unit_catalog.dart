import '../combat/combat_role.dart';
import '../research/technology.dart';
import '../units/unit.dart';
import '../units/unit_spec.dart';
import '../same_sort.dart';

/// The groups the encyclopedia lists the units under.
enum UnitGroup { civilian, infantry, ranged, cavalry, siege, armour, navy, air, missiles, covert }

/// How the units are looked up: which there are, their group and what
/// unlocks them. Only reads the specs and the technology tree.
abstract final class UnitCatalog {
  /// Every unit a player can have (the tower's virtual attacker is none).
  static final List<UnitType> units =
      List.unmodifiable([for (final t in UnitType.values) if (t != UnitType.virtualTower) t]);

  static UnitGroup groupOf(UnitType type) {
    final spec = UnitSpecs.of(type);
    if (spec.role == CombatRole.missile) return UnitGroup.missiles;
    if (spec.domain == UnitDomain.water) return UnitGroup.navy;
    if (spec.domain == UnitDomain.air) return UnitGroup.air;
    if (type == UnitType.commander) return UnitGroup.infantry;
    // Every role is named: a new one does not compile until it has a group.
    return switch (spec.role) {
      CombatRole.footman || CombatRole.pikeman => UnitGroup.infantry,
      CombatRole.ranged || CombatRole.machineGun || CombatRole.antiArmour => UnitGroup.ranged,
      CombatRole.cavalry => UnitGroup.cavalry,
      CombatRole.siege || CombatRole.gas => UnitGroup.siege,
      CombatRole.armour => UnitGroup.armour,
      CombatRole.helicopter || CombatRole.fighter || CombatRole.bomber || CombatRole.drone => UnitGroup.air,
      CombatRole.warship || CombatRole.escort || CombatRole.submarine => UnitGroup.navy,
      CombatRole.infiltrator => UnitGroup.covert,
      CombatRole.missile => UnitGroup.missiles,
      CombatRole.none => UnitGroup.civilian,
    };
  }

  /// The technology that unlocks [type] (null: there from the start).
  static Technology? unlockerOf(UnitType type) {
    for (final t in TechTree.standard.technologies) {
      if (t.unlocksUnits.contains(type)) return t;
    }
    return null;
  }

  /// The era [type] belongs to: that of the technology that unlocks it.
  static int eraOf(UnitType type) => unlockerOf(type)?.era ?? 1;

  /// The units of [group], by era, within an era in the order of [units].
  static List<UnitType> inGroup(UnitGroup group) => [
        for (final type in units)
          if (groupOf(type) == group) type
      ]..sortSame((a, b) {
          final byEra = eraOf(a) - eraOf(b);
          return byEra != 0 ? byEra : a.index - b.index;
        });
}
