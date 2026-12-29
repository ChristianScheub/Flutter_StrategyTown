import '../../models/game/game_state.dart';
import '../../models/units/unit.dart';
import 'objective_library.dart';
import 'objectives.dart';
import 'orders.dart';

/// Which behaviour applies to which unit of a computer side of a mission: a rule of the engine, so that whoever plays
/// the side reads the same table, and it can be tested without one. It follows from the state of the game alone.
abstract final class OrderRules {
  /// The behaviour of each unit of [playerId] that is under an order, by unit id; a unit that is not listed has none.
  /// For each unit the first order of the mission that applies counts. Empty outside a mission.
  static Map<String, Behaviour> of(GameState state, String playerId) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null) return const {};
    final all = ObjectiveLibrary.of(scenario!.id).orders;
    final side = scenario.factionOf[playerId];
    final view = ObjectiveView(state, progress, state.turn);
    final active = [for (final o in all) if (o.side == side && (o.when?.holds(view) ?? true)) o];
    if (active.isEmpty) return const {};
    final members = [
      for (final o in active) o.groups == null ? null : {for (final g in o.groups!) ...?progress.tags[g]},
    ];
    final result = <String, Behaviour>{};
    for (final u in state.units) {
      if (u.ownerID != playerId) continue;
      for (var i = 0; i < active.length; i++) {
        if (members[i] != null && !members[i]!.contains(u.id)) continue;
        final behaviour = active[i].behaviour;
        if (behaviour is! Free) result[u.id] = behaviour;
        break;
      }
    }
    return result;
  }

  /// The unit a [Protect] of [group] stays with, for the unit [unitId] of [playerId]: the first living unit of the
  /// group of the same side other than itself, or null.
  static Unit? wardOf(GameState state, String playerId, String group, String unitId) {
    for (final member in state.scenario!.objectives!.tags[group] ?? const <String>[]) {
      if (member == unitId) continue;
      for (final u in state.units) {
        if (u.id != member) continue;
        if (u.ownerID == playerId) return u;
        break;
      }
    }
    return null;
  }
}
