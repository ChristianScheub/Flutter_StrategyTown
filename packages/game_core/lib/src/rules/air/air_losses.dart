import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/same_sort.dart';
import '../../models/units/civilian/unit_base_classes.dart';
import '../../models/units/unit.dart';
import 'air_bases.dart';
import 'air_flight.dart';
import 'air_patrols.dart';

/// The one rule for a lost base, however it was lost (destroyed, taken, handed over, a sunk carrier): a parked aircraft
/// is lost with it, a patrolling one flies an emergency flight to another base and arrives damaged.
class AirLosses {
  AirLosses._();

  /// The share of its maximum health an emergency flight costs.
  static const double emergencyDamage = 0.5;

  /// [after] with the aircraft seen to whose base it no longer holds although [before] did. An aircraft that moved by
  /// itself in between did not lose a base.
  static GameState settle(GameState before, GameState after) {
    if (identical(before.units, after.units) && identical(before.buildings, after.buildings)) return after;
    final lost = <Unit>[];
    for (final u in after.units) {
      if (!AirBases.isBased(u) || AirBases.hasBaseAt(after, u.ownerID, u.position)) continue;
      final was = GameState.unitById(before.units, u.id);
      if (was == null || was.position != u.position || !AirBases.hasBaseAt(before, was.ownerID, was.position)) continue;
      lost.add(u);
    }
    if (lost.isEmpty) return after;
    lost.sortSame((a, b) => a.id.compareTo(b.id));

    var s = after;
    for (final unit in lost) {
      final patrol = AirPatrols.of(before, unit);
      final refuge = patrol == null ? null : _refuge(s, unit, patrol.centre);
      final health = unit.currentHealth - (unit.maxHealth * emergencyDamage).round();
      s = s.copyWith(
        units: [
          for (final u in s.units)
            if (u.id != unit.id)
              u
            else if (refuge != null && health > 0)
              _arrived(unit, refuge, health),
        ],
        patrols: [for (final p in s.patrols) if (p.unitId != unit.id) p],
      );
    }
    // What a lost transport carried is lost with it.
    return s.cleanedCargo();
  }

  /// An emergency flight is a flight: the aircraft is spent.
  static Unit _arrived(Unit unit, Position at, int health) => (unit.combatCapability != null
          ? unit.copyWith(position: at, combatCapability: unit.combatCapability!.copyWith(currentHealth: health))
          // The AWACS fights nobody and keeps its health itself.
          : (unit as CivilianUnit).copyWithBase(position: at, currentHealth: health))
      .spent();

  /// [after] the round end, with the aircraft of computer players that flew an emergency flight in it still spent: their
  /// patrols of [before] last into the new round, so a flight out of one is the order of that round.
  static GameState spentAfterRoundEnd(GameState before, GameState after) {
    final flown = <String>{};
    for (final patrol in before.patrols) {
      if (!(after.playerManager.getPlayer(patrol.ownerId)?.isAI ?? false)) continue;
      final was = GameState.unitById(before.units, patrol.unitId);
      final now = GameState.unitById(after.units, patrol.unitId);
      // Nothing else moves an aircraft on patrol at the round end; one whose carrier only moved has its patrol still.
      if (was != null && now != null && now.position != was.position) flown.add(now.id);
    }
    if (flown.isEmpty) return after;
    return after.copyWith(units: [for (final u in after.units) flown.contains(u.id) ? u.spent() : u]);
  }

  /// The nearest own base with a free seat within twice the radius of [unit] from [from], or null.
  static Position? _refuge(GameState state, Unit unit, Position from) {
    final reach = 2 * AirFlight.radiusOf(state, unit);
    Position? best;
    var bestLength = 0;
    for (final at in AirBases.positionsOf(state, unit.ownerID)) {
      if (AirBases.freeSeatsAt(state, unit.ownerID, at) == 0) continue;
      final length = AirFlight.path(state, unit, from, at, reach)?.length;
      if (length == null) continue;
      if (best == null || length < bestLength || length == bestLength && _before(at, best)) {
        best = at;
        bestLength = length;
      }
    }
    return best;
  }

  static bool _before(Position a, Position b) => a.x != b.x ? a.x < b.x : a.y < b.y;
}
