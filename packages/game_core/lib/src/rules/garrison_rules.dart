import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/units/unit.dart';
import 'combat_rules.dart';
import 'tower_balance.dart';

/// Units standing in an own tower, barracks or on an own wall defend better:
/// the first few of the tile (in the order of the unit list) get the
/// building's bonus to their defence.
///
/// | building | defence per level | units |
/// |---|---|---|
/// | tower | +3 | 50 |
/// | fortress | +3 | 50 |
/// | flak tower | +3 | 50 |
/// | city centre | +2 | 50 |
/// | barracks | +2 | 3 + level |
/// | wall | +1 | 2 |
class GarrisonRules {
  GarrisonRules._();

  /// Damage is never cut by more than this, garrison or not.
  static const double maxReduction = 0.8;

  /// The defence bonus and the number of units it covers in [b] (0, 0: none).
  static (int, int) of(Building b) => switch (b.type) {
        BuildingType.defensiveTower ||
        BuildingType.fortress ||
        BuildingType.flakTower =>
          (TowerBalance.garrisonDefencePerLevel * b.effectiveLevel, TowerBalance.garrisonRoom),
        BuildingType.cityCenter => (2 * b.effectiveLevel, TowerBalance.garrisonRoom),
        BuildingType.barracks => (2 * b.effectiveLevel, 3 + b.effectiveLevel),
        BuildingType.wall => (1 * b.effectiveLevel, 2),
        _ => (0, 0),
      };

  /// The building on [unit]'s tile it is garrisoned in, if any (own, and
  /// [unit] among the first that fit).
  static Building? buildingOf(GameState state, Unit unit) {
    if (unit.combatCapability == null || unit.isAir || unit.isNaval) return null;
    final b = CombatRules.buildingAt(state, unit.position);
    if (b == null || b.ownerID != unit.ownerID) return null;
    final (bonus, room) = of(b);
    if (bonus == 0) return null;
    var place = 0;
    // The places in list order (the index gives them in no order).
    final places = [...?CombatRules.unitPlacesAt(state.units, unit.position.x, unit.position.y)]..sort();
    for (final i in places) {
      final u = state.units[i];
      if (u.ownerID != unit.ownerID) continue;
      if (u.combatCapability == null || u.isAir || u.isNaval) continue;
      if (u.id == unit.id) return place < room ? b : null;
      place++;
    }
    return null;
  }

  /// The extra defence [unit] has from its garrison (0: none).
  static int bonus(GameState state, Unit unit) {
    final b = buildingOf(state, unit);
    return b == null ? 0 : of(b).$1;
  }
}
