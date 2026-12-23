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
    // Asked again and again about the same defender in the same state (every
    // attacker that looks at it): the answer depends on the unit, the list of
    // units and the list of buildings only, all of which are never changed.
    final slot = identityHashCode(unit) & 511;
    final units = state.units, buildings = state.buildings;
    if (identical(_keptUnit[slot], unit) &&
        identical(_keptUnits[slot]?.target, units) &&
        identical(_keptBuildings[slot]?.target, buildings)) {
      return _keptAnswer[slot];
    }
    final answer = _buildingOf(state, unit);
    _keptUnit[slot] = unit;
    var unitsRef = _unitsRef, buildingsRef = _buildingsRef;
    if (!identical(unitsRef?.target, units)) unitsRef = _unitsRef = WeakReference(units);
    if (!identical(buildingsRef?.target, buildings)) buildingsRef = _buildingsRef = WeakReference(buildings);
    _keptUnits[slot] = unitsRef;
    _keptBuildings[slot] = buildingsRef;
    _keptAnswer[slot] = answer;
    return answer;
  }

  static final List<Unit?> _keptUnit = List.filled(512, null);
  // The lists are held weakly: strongly, the 512 slots kept hundreds of earlier lists (and their units) alive. A list
  // that was collected can never be asked about again, so the answers are the same.
  static final List<WeakReference<List<Unit>>?> _keptUnits = List.filled(512, null);
  static final List<WeakReference<List<Building>>?> _keptBuildings = List.filled(512, null);
  static WeakReference<List<Unit>>? _unitsRef;
  static WeakReference<List<Building>>? _buildingsRef;
  static final List<Building?> _keptAnswer = List.filled(512, null);

  static Building? _buildingOf(GameState state, Unit unit) {
    final b = CombatRules.buildingAt(state, unit.position);
    if (b == null || b.ownerID != unit.ownerID) return null;
    final (bonus, room) = of(b);
    if (bonus == 0) return null;
    final units = state.units;
    final places = CombatRules.unitPlacesAt(units, unit.position.x, unit.position.y);
    if (places == null) return null;
    final n = places.length;
    final owner = unit.ownerID;
    var at = -1;
    // With every id in the list once, the unit is the place that holds it
    // itself (looked for by identity, no strings to compare); without that, or
    // when it is only a copy of a unit of the list, the first place with its id.
    if (GameState.idsKnownUnique(units)) {
      for (var k = 0; k < n; k++) {
        final i = places[k];
        if (identical(units[i], unit)) {
          at = i;
          break;
        }
      }
    }
    if (at < 0) {
      final id = unit.id;
      for (var k = 0; k < n; k++) {
        final i = places[k];
        if (at >= 0 && i > at) continue;
        final u = units[i];
        if (u.id == id && u.ownerID == owner && u.combatCapability != null && !u.isAir && !u.isNaval) at = i;
      }
    }
    if (at < 0) return null;
    // The unit's place among the garrison: the land fighters of its owner on
    // the tile before it in list order (the index gives the places in no
    // order: the first place that holds the unit, and those before it).
    var place = 0;
    for (var k = 0; k < n; k++) {
      final i = places[k];
      if (i >= at) continue;
      final u = units[i];
      if (u.ownerID == owner && u.combatCapability != null && !u.isAir && !u.isNaval && ++place >= room) return null;
    }
    return b;
  }

  /// The extra defence [unit] has from its garrison (0: none).
  static int bonus(GameState state, Unit unit) {
    final b = buildingOf(state, unit);
    return b == null ? 0 : of(b).$1;
  }
}
