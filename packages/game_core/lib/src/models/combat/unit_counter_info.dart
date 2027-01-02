import '../codex/counter_types.dart';
import 'combat_role.dart';
import 'counter_table.dart';
import '../units/unit_spec.dart';
import '../same_sort.dart';

/// The display name of a role (the badge of the unit panel, arsenal concept 6.4).
extension CombatRoleLabel on CombatRole {
  String get label => switch (this) {
        CombatRole.footman => 'Footman',
        CombatRole.pikeman => 'Pikeman',
        CombatRole.ranged => 'Ranged',
        CombatRole.machineGun => 'Machine gun',
        CombatRole.antiArmour => 'Anti-armour',
        CombatRole.cavalry => 'Cavalry',
        CombatRole.siege => 'Siege',
        CombatRole.gas => 'Gas',
        CombatRole.armour => 'Armour',
        CombatRole.helicopter => 'Helicopter',
        CombatRole.fighter => 'Fighter',
        CombatRole.bomber => 'Bomber',
        CombatRole.drone => 'Drone',
        CombatRole.warship => 'Warship',
        CombatRole.escort => 'Escort',
        CombatRole.submarine => 'Submarine',
        CombatRole.infiltrator => 'Infiltrator',
        CombatRole.missile => 'Missile',
        CombatRole.none => 'No role',
      };
}

/// One entry of the counter table seen from a unit: the role and the factor of one strike.
class CounterEntry {
  final CombatRole role;
  final double factor;
  const CounterEntry(this.role, this.factor);

  /// "Cavalry x1.6".
  String get text => '${role.label} x${_factor(factor)}';

  /// 1.6 as "1.6", 1.0 as "1" (no trailing zero).
  static String _factor(double f) => f == f.roundToDouble() ? f.toInt().toString() : f.toString();
}

/// What the unit panel says of a unit's role: the role badge, the roles it is strong and weak against (the factor above and below 1
/// of its row in [CounterTable]) and the roles that are strong against it. Pure data derived from the table (6.4, 11.6 rule 11: a
/// widget reads a view-model, never the rules). `null` for a unit without a role (a civilian, a scout, an unarmed detector).
class UnitCounterInfo {
  final CombatRole role;
  final List<CounterEntry> strongAgainst;
  final List<CounterEntry> weakAgainst;

  /// The roles whose row lists [role] as strong (the "countered by" of 6.3).
  final List<CombatRole> counteredBy;

  /// Whether the unit shoots at aircraft ([UnitSpec.hitsAir]).
  final bool hitsAir;

  const UnitCounterInfo(this.role, this.strongAgainst, this.weakAgainst, this.counteredBy, this.hitsAir);

  String get roleLabel => role.label;

  static UnitCounterInfo? of(UnitSpec spec) {
    if (spec.role == CombatRole.none) return null;
    final strong = <CounterEntry>[], weak = <CounterEntry>[];
    for (final other in CombatRole.values) {
      // What the fight really does: a factor of the unit's own against the
      // domain counts too, and one it can never use is left out.
      final table = CounterTable.factor(spec.role, other);
      final f = table == 1.0 ? table : CounterCodex.ownFactor(spec, other, table) ?? 1.0;
      if (f > 1.0) strong.add(CounterEntry(other, f));
      if (f < 1.0) weak.add(CounterEntry(other, f));
    }
    // The strongest first (the order of the enum for equal factors).
    strong.sortSame((a, b) => b.factor.compareTo(a.factor));
    weak.sortSame((a, b) => a.factor.compareTo(b.factor));
    return UnitCounterInfo(spec.role, strong, weak, CounterTable.counteredBy(spec.role), spec.hitsAir);
  }
}
