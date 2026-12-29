import '../../models/game/game_state.dart';
import 'implied_triggers.dart';
import 'objectives.dart';

/// The definitions of the missions by scenario id. Filled once by the content package before a game is started
/// or loaded; only read afterwards.
abstract final class ObjectiveLibrary {
  static final Map<String, Objectives> _byId = {};

  static final Map<String, List<Trigger>> _implied = {};

  static void register(String id, Objectives objectives) {
    assert(_uniqueOrderIds(objectives), 'the mission "$id" has two orders with the same id');
    _byId[id] = objectives;
    _implied[id] = ImpliedTriggers.of(objectives);
  }

  static bool _uniqueOrderIds(Objectives objectives) {
    final ids = [for (final o in objectives.orders) if (o.id != null) o.id];
    return ids.length == ids.toSet().length;
  }

  /// The triggers [id] has without writing them down (see [ImpliedTriggers]); made when it is registered.
  static List<Trigger> impliedOf(String id) => _implied[id] ?? const [];

  /// The definition of [id], or null when it is not registered: for what is only shown.
  static Objectives? find(String id) => _byId[id];

  /// The definition of [id]; with [stage], that stage must be part of it. Throws a [StateError] otherwise, so that a
  /// mission is never played without its rules.
  static Objectives of(String id, {String? stage}) {
    final found = _byId[id];
    if (found == null) throw StateError('the mission "$id" is not registered');
    if (stage != null && !found.stages.any((s) => s.id == stage)) throw StateError('the mission "$id" has no stage "$stage"');
    return found;
  }

  /// The tag under which the mission names the unit [unitId] (see [Objectives.named]), or null.
  static String? namedTagOf(GameState state, String unitId) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null) return null;
    for (final tag in of(scenario!.id).named) {
      if (progress.tags[tag]?.contains(unitId) ?? false) return tag;
    }
    return null;
  }

  /// What is closed to [playerId] in this game, or null (every game that is no mission, and every other side).
  static Locks? locksOf(GameState state, String playerId) {
    final scenario = state.scenario;
    if (scenario?.objectives?.side != playerId) return null;
    return of(scenario!.id).locks;
  }
}
