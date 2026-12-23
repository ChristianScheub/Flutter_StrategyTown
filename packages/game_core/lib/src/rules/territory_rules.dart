import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/buildings/building.dart';
import 'territory.dart';
import 'territory_source.dart';

/// Who may enter whose land (concept ConceptBorder.md, section 6.2, D-23): a unit crosses the land of a player it is at war or
/// allied with, and land nobody holds, freely; the land of everybody else (peace, a pact) is closed to it. Pure functions of the
/// diplomacy and the [Territory]; the path finder and the landing rules ask [closedLand], the war prompt asks
/// `BorderCrossing.ownersToCross`.
abstract final class TerritoryRules {
  /// Additional neutral tiles covered by a new building at a legal site.
  /// Never reward taking land from another player. Existing city and outpost
  /// claims, building tiles and water follow the same grid as movement.
  static int neutralGain(GameState state, BuildingType type, Position site) {
    final radius = TerritorySource.claimFor(type).$2;
    if (radius == 0) return 0;
    final land = Territory.of(state);
    var gain = 0;
    for (var dx = -radius; dx <= radius; dx++) {
      final reach = radius - dx.abs();
      for (var dy = -reach; dy <= reach; dy++) {
        final x = site.x + dx, y = site.y + dy;
        if (land.ownerIdAt(x, y) == null && state.map.isValidPosition(Position(x: x, y: y))) gain++;
      }
    }
    return gain;
  }

  /// The players whose land is closed to [player]: everybody who owns a building and is at peace or in a pact with [player].
  /// A new set for every call (the territory keeps the owners, the diplomacy the statuses); it may be changed by the caller.
  static Set<String> closedOwners(GameState state, String player) {
    final land = Territory.of(state);
    return {
      for (final owner in land.owners)
        if (isClosed(state, player, owner)) owner,
    };
  }

  /// The land that is closed to [player]: what the searches ask for every tile. With [covert] (the move of a unit with a stealth that
  /// was sent with the flag, 6.2.3 rule 1) only the tiles that hold a building of a land owner are closed: a covert unit may pass
  /// beside a city but never stand on it. Never decided by detection: the answer is a function of the owner and the flag.
  static ClosedLand closedLand(GameState state, String player, {bool covert = false}) {
    final land = Territory.of(state);
    // Every context of a search asks: the owners (which nobody changes here)
    // are kept at the territory while the diplomacy and the round are the same.
    final ofLand = _closed[land] ??= {};
    var kept = ofLand[player];
    if (kept == null || !identical(kept.$1, state.diplomacy) || kept.$2 != state.turn) {
      kept = ofLand[player] = (state.diplomacy, state.turn, _ownersClosed(state, player, land));
    }
    final owners = kept.$3;
    return owners.isEmpty ? ClosedLand.none : ClosedLand._(owners, land, covert);
  }

  static final Expando<Map<String, (Diplomacy, int, Set<String>)>> _closed = Expando();

  /// [closedOwners] for a territory seen for the first time. A new territory
  /// comes with every building put up, nearly always with the same owners in
  /// the same order: then, under the same relations and deals in the same
  /// round (all that [isClosed] asks; a proposal or an incident changes
  /// neither), the answer for the player is the set of before (nobody changes
  /// it).
  static Set<String> _ownersClosed(GameState state, String player, Territory land) {
    final last = _lastClosed[player];
    final diplomacy = state.diplomacy;
    if (last != null &&
        identical(last.$1.relations, diplomacy.relations) &&
        identical(last.$1.deals, diplomacy.deals) &&
        last.$1.defaultStatus == diplomacy.defaultStatus &&
        last.$2 == state.turn &&
        _sameOwners(last.$3, land.owners)) {
      return last.$4;
    }
    final closed = closedOwners(state, player);
    _lastClosed[player] = (state.diplomacy, state.turn, land.owners, closed);
    return closed;
  }

  static final Map<String, (Diplomacy, int, Set<String>, Set<String>)> _lastClosed = {};

  static bool _sameOwners(Set<String> a, Set<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    final other = b.iterator;
    for (final owner in a) {
      other.moveNext();
      if (owner != other.current) return false;
    }
    return true;
  }

  /// Whether the land of [owner] is closed to [player]: they are at peace or in a pact, and no right of passage runs between them.
  static bool isClosed(GameState state, String player, String owner) {
    if (owner == player) return false;
    return _closes(state.diplomacy.status(player, owner)) && !state.diplomacy.hasPassage(player, owner, state.turn);
  }

  /// Whether [target] is land that is closed to [player].
  static bool isClosedAt(GameState state, String player, Position target) {
    final owner = Territory.of(state).ownerAt(target);
    return owner != null && isClosed(state, player, owner);
  }

  static bool _samePassages(Diplomacy a, Diplomacy b) {
    if (identical(a.deals, b.deals)) return true;
    final pa = [for (final d in a.deals) if (d.terms.passage) d];
    final pb = [for (final d in b.deals) if (d.terms.passage) d];
    if (pa.isEmpty && pb.isEmpty) return true;
    return pa.length == pb.length && pa.every((d) => pb.any((e) => e.involves(d.a) && e.involves(d.b)));
  }

  static bool _closes(DiplomaticStatus s) => s == DiplomaticStatus.peace || s == DiplomaticStatus.pact;

  /// Whether every pair of players is closed to each other under [a] exactly when it is under [b] (peace or a pact without a
  /// right of passage: closed; war, an alliance or a passage: open). What a search of a route asks of the diplomacy, beyond who
  /// is at war. The passages are compared by their pairs, not by their last round: a passage that ran out is settled (and the
  /// diplomacy rebuilt) in the same step that turns the round, so no state holds one that has expired but is still in the list.
  /// Comparing the pairs is conservative: a passage that was renewed for the same pair counts as the same.
  static bool sameBorders(Diplomacy a, Diplomacy b) {
    if (identical(a, b)) return true;
    if (!_samePassages(a, b)) return false;
    if (_closes(a.defaultStatus) != _closes(b.defaultStatus)) return false;
    for (final e in a.relations.entries) {
      if (_closes(e.value.status) != _closes(b.relations[e.key]?.status ?? b.defaultStatus)) return false;
    }
    for (final e in b.relations.entries) {
      if (!a.relations.containsKey(e.key) && _closes(e.value.status) != _closes(a.defaultStatus)) return false;
    }
    return true;
  }
}

/// The land that is closed to one player in one state: the owners and the territory that says whose a tile is.
final class ClosedLand {
  const ClosedLand._(this.owners, this._land, [this.covert = false]);

  /// No land is closed (a lone player, or everybody at war or allied).
  static const none = ClosedLand._({}, null);

  final Set<String> owners;
  final Territory? _land;

  /// Whether this is the covert variant: only the tiles with a building of a closed owner are closed.
  final bool covert;

  bool get isEmpty => owners.isEmpty;

  /// Whether the tile ([x], [y]) is land of a closed owner (with the covert variant: holds a building of one).
  bool closedAt(int x, int y) {
    final land = _land;
    if (land == null) return false;
    return owners.contains(covert ? land.buildingOwnerIdAt(x, y) : land.ownerIdAt(x, y));
  }

  /// The territory the answers come from (null when nothing is closed).
  Territory? get territory => _land;
}
