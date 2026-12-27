import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/air_order.dart';
import '../../models/units/unit.dart';
import '../action_result.dart';
import '../rule_helpers.dart';
import 'air_approach.dart';
import 'air_bases.dart';
import 'air_flight.dart';

/// The orders of aircraft: one per aircraft and round, flown from its base and back to it.
class AirOrders {
  AirOrders._();

  /// Why [unit] cannot be given [order] now (null: it can, as far as the aircraft itself goes).
  static ActionError? cannotOrder(GameState state, Unit unit, AirOrder order) {
    if (!unit.spec.airOrders.contains(order)) return ActionError.wrongUnitType;
    if (unit.actionsLeft <= 0 || state.patrols.any((p) => p.unitId == unit.id)) return ActionError.alreadyFlown;
    if (!AirBases.hasBaseAt(state, unit.ownerID, unit.position)) return ActionError.noAirBase;
    return null;
  }

  /// How far [unit] may relocate: twice its radius.
  static int relocationRange(GameState state, Unit unit) => 2 * AirFlight.radiusOf(state, unit);

  /// Why [unit] cannot relocate to the base on [base] (null: it can, if there is a seat).
  static ActionError? cannotRelocate(GameState state, Unit unit, Position base) {
    final error = cannotOrder(state, unit, AirOrder.relocate);
    if (error != null) return error;
    if (base == unit.position || !AirBases.hasBaseAt(state, unit.ownerID, base)) return ActionError.noAirBase;
    final range = relocationRange(state, unit);
    if (unit.position.manhattanDistance(base) > range) return ActionError.outOfRange;
    return AirFlight.path(state, unit, unit.position, base, range) == null ? ActionError.noOverflight : null;
  }

  /// Flies the aircraft [unitIds] to the base on [base], which becomes their home. A relocation is not shot at. A transport
  /// plane takes what it carries with it.
  static ActionResult relocate(GameState state, String playerId, List<String> unitIds, Position base) {
    if (unitIds.isEmpty || unitIds.toSet().length != unitIds.length) {
      return ActionResult.fail(state, ActionError.unitNotFound);
    }
    final flyers = <String>{};
    for (final id in unitIds) {
      final (unit, error) = RuleLookup.ownedUnit(state, playerId, id);
      if (unit == null) return ActionResult.fail(state, error!);
      final refused = cannotRelocate(state, unit, base);
      if (refused != null) return ActionResult.fail(state, refused);
      flyers.add(id);
    }
    if (AirBases.freeSeatsAt(state, playerId, base) < flyers.length) {
      return ActionResult.fail(state,
          AirBases.airfieldAt(state, playerId, base) != null ? ActionError.airfieldFull : ActionError.carrierFull);
    }
    final aboard = {for (final id in flyers) ...?state.cargo[id]};
    // Not shot at, but a stealth aircraft found on the way over closed land is still an intrusion.
    var next = state;
    for (final id in flyers) {
      final unit = GameState.unitById(state.units, id)!;
      if (unit.spec.stealth == null) continue;
      next = AirApproach.overflown(next, unit, AirFlight.path(state, unit, unit.position, base, relocationRange(state, unit))!);
    }
    return ActionResult.ok(next.copyWith(units: [
      for (final u in state.units)
        if (flyers.contains(u.id))
          u.spent().copyWith(position: base)
        else if (aboard.contains(u.id))
          u.copyWith(position: base)
        else
          u,
    ]));
  }

  /// The turn of [playerId] begins: its patrols come home and what its scouting flights uncovered is hidden again. The
  /// same state when there is nothing of it.
  static GameState beginTurn(GameState state, String playerId) {
    if (!hasSomethingToEnd(state, playerId)) return state;
    return state.copyWith(
      patrols: [for (final p in state.patrols) if (p.ownerId != playerId) p],
      reveals: [for (final r in state.reveals) if (r.playerId != playerId) r],
    );
  }

  /// [state] without the patrols of aircraft that are gone.
  static GameState prunePatrols(GameState state) {
    if (state.patrols.isEmpty) return state;
    final alive = {for (final u in state.units) u.id};
    if (state.patrols.every((p) => alive.contains(p.unitId))) return state;
    return state.copyWith(patrols: [for (final p in state.patrols) if (alive.contains(p.unitId)) p]);
  }

  /// Whether [beginTurn] would change anything.
  static bool hasSomethingToEnd(GameState state, String playerId) =>
      state.patrols.any((p) => p.ownerId == playerId) || state.reveals.any((r) => r.playerId == playerId);
}
