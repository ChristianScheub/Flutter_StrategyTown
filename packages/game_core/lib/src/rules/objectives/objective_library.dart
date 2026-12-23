import '../../models/game/game_state.dart';
import 'objectives.dart';

/// The definitions of the missions by scenario id. Filled once by the content package before a game is started
/// or loaded; only read afterwards.
abstract final class ObjectiveLibrary {
  static final Map<String, Objectives> _byId = {};

  static void register(String id, Objectives objectives) => _byId[id] = objectives;

  /// The definition of [id]; with [stage], that stage must be part of it. Throws a [StateError] otherwise, so that a
  /// mission is never played without its rules.
  static Objectives of(String id, {String? stage}) {
    final found = _byId[id];
    if (found == null) throw StateError('the mission "$id" is not registered');
    if (stage != null && !found.stages.any((s) => s.id == stage)) throw StateError('the mission "$id" has no stage "$stage"');
    return found;
  }

  /// What is closed to [playerId] in this game, or null (every game that is no mission, and every other side).
  static Locks? locksOf(GameState state, String playerId) {
    final scenario = state.scenario;
    if (scenario?.objectives?.side != playerId) return null;
    return of(scenario!.id).locks;
  }
}
