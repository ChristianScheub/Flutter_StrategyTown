import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'diplomacy_rules.dart';
import 'path_finder.dart';
import 'territory.dart';
import 'territory_rules.dart';

/// The questions about crossing a border that need a search of a route (concept ConceptBorder.md, 6.2): what the war prompt asks
/// ([ownersToCross]) and what tells a refused move from "no path" ([closesTheWay]). With [covert] (a unit with a stealth that will be sent
/// with the flag, 6.2.3 rule 1) the questions are asked of the covert variant of the closed land. Both search the route in a copy of the game
/// in which the player is at war with the owners in the way, in the scope [PathFinder.whatIf]: the answers are not remembered and
/// the searches of the real game are left as they are.
abstract final class BorderCrossing {
  /// The owners [unit] would have to be at war with to reach [target]: empty when it can go there as things are, and empty when it
  /// cannot go there at war either (a pact, the peace lock after a treaty, the sea or a wall in the way). Otherwise the owners at
  /// peace whose land the route crosses once war is declared on them (what the war prompt names; with every owner that can be
  /// declared on at war at once, so the list is what one route needs, not always the fewest). The route is searched at war, as it
  /// will be walked: hostile units and walls in the way count. [maxNodes] is the size of the searches (a trip over many turns,
  /// which the app sends units on, is far longer than a move of this round).
  static Set<String> ownersToCross(GameState state, Unit unit, Position target, {int maxNodes = 4000, bool covert = false}) {
    final me = unit.ownerID;
    final closed = TerritoryRules.closedOwners(state, me);
    if (closed.isEmpty || PathFinder.path(state, unit, target, maxNodes: maxNodes, covert: covert) != null) return const {};
    final declarable = {
      for (final owner in closed)
        if (DiplomacyRules.declareWarError(state, me, owner) == null) owner,
    };
    if (declarable.isEmpty) return const {};
    final route = PathFinder.whatIf(() => PathFinder.path(_atWarWith(state, me, declarable), unit, target, maxNodes: maxNodes, covert: covert));
    if (route == null) return const {};
    final land = Territory.of(state);
    return {
      for (final p in route)
        if (land.ownerAt(p) case final owner? when closed.contains(owner)) owner,
    };
  }

  /// [ownersToCross] when [unit] gets to [target] this round (with the action points it has left) once war is declared on exactly
  /// those owners; empty otherwise. What the war prompt asks: a war is never declared for a march that cannot start now (the
  /// way that fits this round may lead over the land of a pact partner, where no war can be declared).
  static Set<String> ownersToCrossNow(GameState state, Unit unit, Position target, {bool covert = false}) {
    final owners = ownersToCross(state, unit, target, covert: covert);
    if (owners.isEmpty) return owners;
    final atWar = _atWarWith(state, unit.ownerID, owners);
    return PathFinder.whatIf(() => PathFinder.reachable(atWar, unit, unit.actionsLeft, covert: covert)[target] != null) ? owners : const {};
  }

  /// Whether the borders are what keeps [unit] from reaching [target] this round: it could get there, with the action points it
  /// has left, if the land of the players at peace or in a pact with it were open. What `MovementRules.moveUnit` answers with
  /// `ActionError.borderClosed` instead of "no path".
  static bool closesTheWay(GameState state, Unit unit, Position target, {bool covert = false}) {
    final closed = TerritoryRules.closedOwners(state, unit.ownerID);
    if (closed.isEmpty) return false;
    final open = _atWarWith(state, unit.ownerID, closed);
    return PathFinder.whatIf(() => PathFinder.reachable(open, unit, unit.actionsLeft, covert: covert)[target] != null);
  }

  /// [state] as it would be if [player] were at war with every one of [owners].
  static GameState _atWarWith(GameState state, String player, Set<String> owners) {
    var diplomacy = state.diplomacy;
    for (final owner in owners) {
      diplomacy = diplomacy.withRelation(player, owner, const Relation(DiplomaticStatus.war));
    }
    return state.copyWith(diplomacy: diplomacy);
  }
}
