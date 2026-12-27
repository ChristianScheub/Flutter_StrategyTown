import '../../models/game/air_state.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import 'air_bases.dart';

/// Where patrolling aircraft are. A patrolling aircraft keeps the position of its base; for sight, detection, being aimed
/// at and being shot at it is at the centre of its patrol.
class AirPatrols {
  AirPatrols._();

  /// Whether [unit] is an aircraft that is not on patrol: it sees and finds only as far as its base does, with no sight
  /// or detection range of its own.
  static bool grounded(GameState state, Unit unit) => AirBases.isBased(unit) && of(state, unit) == null;

  /// [state] as those rules see it: its patrolling aircraft at their centres. The same state when nothing patrols.
  static GameState deployed(GameState state) {
    if (state.patrols.isEmpty) return state;
    final kept = _deployed[state.units];
    if (kept != null && identical(kept.$1, state.patrols)) return state.copyWith(units: kept.$2);
    final centres = centresOf(state.patrols);
    final units = [
      for (final u in state.units)
        if (centres[u.id] case final at?) u.copyWith(position: at) else u,
    ];
    _deployed[state.units] = (state.patrols, units);
    return state.copyWith(units: units);
  }

  static final Expando<(List<Patrol>, List<Unit>)> _deployed = Expando();

  /// The centre of each patrol of [patrols] by the id of its aircraft, kept for the list (a state's list never changes).
  static Map<String, Position> centresOf(List<Patrol> patrols) =>
      _centres[patrols] ??= {for (final p in patrols) p.unitId: p.centre};

  static final Expando<Map<String, Position>> _centres = Expando();

  /// The patrol of [unit], or null.
  static Patrol? of(GameState state, Unit unit) {
    for (final p in state.patrols) {
      if (p.unitId == unit.id) return p;
    }
    return null;
  }

  /// [result], worked out on the [deployed] state of [original], with the patrolling aircraft that are left back at their
  /// bases.
  static GameState recalled(GameState result, GameState original) {
    if (original.patrols.isEmpty) return result;
    final bases = {
      for (final p in original.patrols)
        if (GameState.unitById(original.units, p.unitId) case final u?) u.id: u.position,
    };
    return result.copyWith(units: [
      for (final u in result.units)
        if (bases[u.id] case final at?) u.copyWith(position: at) else u,
    ]);
  }
}
