import '../../models/game/game_state.dart';
import '../../models/units/unit.dart';
import 'implied_triggers.dart';
import 'objective_library.dart';
import 'objectives.dart';
import 'orders.dart';

/// Which behaviour applies to which unit of a computer side of a mission: a rule of the engine, so that whoever plays
/// the side reads the same table, and it can be tested without one. It follows from the state of the game alone.
abstract final class OrderRules {
  /// The behaviour of each unit of [playerId] that is under an order, by unit id; a unit that is not listed has none
  /// (on a side with a [SideBrief] it is free then). For each unit the first order of the mission that applies counts.
  /// Empty outside a mission.
  ///
  /// On a side with a brief, a unit without an order stands and holds its fire while the quiet start lasts, and does
  /// what the brief says `otherwise` after it; an order to [Protect] a group without a living unit is passed over.
  /// On a side with an economy a unit without a weapon (farmer, architect) is under an order that names its group only,
  /// so that such a side can gather and build.
  static Map<String, Behaviour> of(GameState state, String playerId) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null) return const {};
    final mission = ObjectiveLibrary.of(scenario!.id);
    final side = scenario.factionOf[playerId];
    final brief = mission.briefs[side];
    final view = ObjectiveView(state, progress, state.turn);
    bool ended(Order o) => o.until != null && progress.fired.contains(ImpliedTriggers.until(o.id!));
    final active = [
      for (final o in mission.orders)
        if (o.side == side && !ended(o) && (o.when?.holds(view) ?? true)) o,
    ];
    // What a unit no order applies to does.
    final rest = brief == null ? null : otherwiseOf(state, playerId);
    if (active.isEmpty && (rest == null || rest is Free)) return const {};
    final members = [
      for (final o in active) o.groups == null ? null : {for (final g in o.groups!) ...?progress.tags[g]},
    ];
    final result = <String, Behaviour>{};
    for (final u in state.units) {
      if (u.ownerID != playerId) continue;
      final civilian = brief != null && brief.economy && !u.isCombatUnit;
      var behaviour = civilian ? null : rest;
      for (var i = 0; i < active.length; i++) {
        if (members[i] == null ? civilian : !members[i]!.contains(u.id)) continue;
        final ordered = active[i].behaviour;
        if (brief != null && ordered is Protect && wardOf(state, playerId, ordered.group, u.id) == null) continue;
        behaviour = ordered;
        break;
      }
      if (behaviour != null && behaviour is! Free) result[u.id] = behaviour;
    }
    return result;
  }

  /// What a unit of [playerId] does that no order applies to: on a side with a [SideBrief], it stands and holds its
  /// fire while the quiet start lasts and does what the brief says after it; else [Free].
  static Behaviour otherwiseOf(GameState state, String playerId) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null) return const Free();
    final side = scenario!.factionOf[playerId];
    final brief = ObjectiveLibrary.of(scenario.id).briefs[side];
    if (brief == null) return const Free();
    return brief.quietRounds > 0 && !progress.fired.contains(ImpliedTriggers.quiet(side!))
        ? const Stand(holdFire: true)
        : brief.otherwise;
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
