import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'path_finder.dart';
import 'territory.dart';

/// Who may enter whose land (concept ConceptBorder.md, section 6.2, D-23): a unit crosses the land of a player it is at
/// war or allied with, and land nobody holds, freely; the land of everybody else (peace, a pact) is closed to it. Pure
/// functions of the diplomacy and the [Territory]; the path finder and the landing rules ask [closedOwners], the war prompt
/// asks [ownersToCross].
abstract final class TerritoryRules {
  /// The players whose land is closed to [player]: everybody who owns a building and is at peace or in a pact with [player].
  /// A new set for every call (the territory keeps the owners, the diplomacy the statuses); it may be changed by the caller.
  static Set<String> closedOwners(GameState state, String player) {
    final land = Territory.of(state);
    return {
      for (final owner in land.owners)
        if (isClosed(state, player, owner)) owner,
    };
  }

  /// Whether the land of [owner] is closed to [player].
  static bool isClosed(GameState state, String player, String owner) {
    if (owner == player) return false;
    final status = state.diplomacy.status(player, owner);
    return status == DiplomaticStatus.peace || status == DiplomaticStatus.pact;
  }

  /// Whether [target] is land that is closed to [player].
  static bool isClosedAt(GameState state, String player, Position target) {
    final owner = Territory.of(state).ownerAt(target);
    return owner != null && isClosed(state, player, owner);
  }

  /// The owners [unit] would have to fight to reach [target]: empty when it can go there as things are, and empty when it
  /// cannot go there at war either (a pact, the peace lock after a treaty, the sea or a wall in the way). Otherwise the owners at
  /// peace whose land the route crosses once war is declared on them (what the war prompt names). The route is searched at war,
  /// as it will be walked: hostile units and walls in the way count.
  static Set<String> ownersToCross(GameState state, Unit unit, Position target) {
    final me = unit.ownerID;
    final closed = closedOwners(state, me);
    if (closed.isEmpty || PathFinder.path(state, unit, target) != null) return const {};
    final declarable = {
      for (final owner in closed)
        if (_canDeclare(state, me, owner)) owner,
    };
    if (declarable.isEmpty) return const {};
    final route = PathFinder.path(_atWarWith(state, me, declarable), unit, target);
    if (route == null) return const {};
    final land = Territory.of(state);
    // The route may also cross the land of a pact: then nothing can be done about it.
    final crossed = <String>{};
    for (final p in route) {
      final owner = land.ownerAt(p);
      if (owner != null && closed.contains(owner)) crossed.add(owner);
    }
    return crossed.every(declarable.contains) ? crossed : const {};
  }

  /// Whether the borders are what keeps [unit] from reaching [target] this round: it could get there, with the action points it
  /// has left, if the land of the players at peace or in a pact with it were open. What [MovementRules.moveUnit] answers with
  /// [ActionError.borderClosed] instead of "no path".
  static bool closesTheWay(GameState state, Unit unit, Position target) {
    final closed = closedOwners(state, unit.ownerID);
    if (closed.isEmpty) return false;
    return PathFinder.reachable(_atWarWith(state, unit.ownerID, closed), unit, unit.actionsLeft)[target] != null;
  }

  /// [state] as it would be if [player] were at war with every one of [owners].
  static GameState _atWarWith(GameState state, String player, Set<String> owners) {
    var diplomacy = state.diplomacy;
    for (final owner in owners) {
      diplomacy = diplomacy.withRelation(player, owner, const Relation(DiplomaticStatus.war));
    }
    return state.copyWith(diplomacy: diplomacy);
  }

  /// Whether [player] may declare war on [other] now (peace, and the peace lock after a treaty is over).
  static bool _canDeclare(GameState state, String player, String other) {
    final r = state.diplomacy.relation(player, other);
    return r.status == DiplomaticStatus.peace &&
        state.turn >= r.lockUntil &&
        state.playerManager.hasPlayer(other) &&
        !state.isEliminated(other);
  }
}
