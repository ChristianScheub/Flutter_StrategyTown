import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';
import 'diplomacy_rules.dart';
import 'nearest_tile.dart';
import 'territory.dart';
import 'territory_rules.dart';

/// The one place where units that stand on land they have no right to be on are moved out (concept ConceptBorder.md, 6.2,
/// P-08, ADR-006). The path finder treats the land of a player at peace as closed, so a unit that stands in it, because a
/// peace treaty followed a war, a passage ended, a city was founded or grew around it, could not move any more: it is moved to
/// the nearest tile it may stand on. A unit on a tile of its own (an enclave) stands on its own land and stays; leaving it is a
/// crossing like any other.
abstract final class TerritoryExpulsion {
  /// How far (Manhattan distance) a unit is looked for a tile; beyond it, or when there is none, it stays.
  static const int searchLimit = 30;

  /// [state] with every stranded unit moved to the nearest tile it may stand on, and what happened to each of them. The same
  /// state when nobody stands where they should not. Passengers go with their boat. Deterministic: the units in the order of the
  /// list, each to the first tile of a ring search with a fixed tie order ([NearestTile]).
  static (GameState, List<Expulsion>) settle(GameState state) {
    final land = Territory.of(state);
    if (land.owners.isEmpty) return (state, const []);
    final closedFor = <String, Set<String>>{};
    Set<String> closed(String player) => closedFor[player] ??= TerritoryRules.closedOwners(state, player);
    final aboard = {for (final ids in state.cargo.values) ...ids};
    final stranded = <int>[];
    for (var i = 0; i < state.units.length; i++) {
      final u = state.units[i];
      if (aboard.contains(u.id)) continue;
      final owner = land.ownerIdAt(u.position.x, u.position.y);
      if (owner != null && closed(u.ownerID).contains(owner)) stranded.add(i);
    }
    if (stranded.isEmpty) return (state, const []);

    final units = [...state.units];
    // Who stands where, to keep clear of units that would be in the way.
    final standing = <int, List<String>>{};
    int key(int x, int y) => (x + 16384) * 32768 + (y + 16384);
    for (final u in units) {
      if (!aboard.contains(u.id)) (standing[key(u.position.x, u.position.y)] ??= []).add(u.ownerID);
    }
    final buildingAt = <int, String>{for (final b in state.buildings) key(b.position.x, b.position.y): b.ownerID};
    final report = <Expulsion>[];
    final moved = <String, Position>{};
    for (final i in stranded) {
      final u = units[i];
      final holder = land.ownerIdAt(u.position.x, u.position.y)!;
      final to = _where(state, land, closed(u.ownerID), u, standing, buildingAt, key);
      report.add(Expulsion(
          round: state.turn, unitId: u.id, unitType: u.type, owner: u.ownerID, landOwner: holder, from: u.position, to: to));
      if (to == null) continue;
      standing[key(u.position.x, u.position.y)]?.remove(u.ownerID);
      (standing[key(to.x, to.y)] ??= []).add(u.ownerID);
      units[i] = u.copyWith(position: to);
      moved[u.id] = to;
    }
    if (moved.isEmpty) return (state.copyWith(events: state.events.withExpulsions(report)), report);
    // Passengers travel with their boat.
    for (final entry in state.cargo.entries) {
      final to = moved[entry.key];
      if (to == null) continue;
      for (var i = 0; i < units.length; i++) {
        if (entry.value.contains(units[i].id)) units[i] = units[i].copyWith(position: to);
      }
    }
    return (state.copyWith(units: units, events: state.events.withExpulsions(report)), report);
  }

  /// The nearest tile [u] may stand on: open to its owner, of the right kind for the unit, with no building of another player and
  /// no unit of another player on it (a second try accepts units of players it is not at war with). Null: none within the limit.
  static Position? _where(GameState state, Territory land, Set<String> closed, Unit u, Map<int, List<String>> standing,
      Map<int, String> buildingAt, int Function(int, int) key) {
    final map = state.map;
    bool fits(int x, int y) {
      if (!map.isValidPosition(Position(x: x, y: y))) return false;
      if (land.ownerIdAt(x, y) case final owner? when closed.contains(owner)) return false;
      final built = buildingAt[key(x, y)];
      if (built != null && built != u.ownerID) return false;
      if (u.isAir) return true;
      final tile = map.getTileAt(x, y);
      if (u.isNaval) return tile.type == TileType.water && !state.hasDamAt(Position(x: x, y: y));
      return tile.isWalkable || (tile.type == TileType.water && state.hasDamAt(Position(x: x, y: y)));
    }

    for (var pass = 0; pass < 2; pass++) {
      final found = NearestTile.find(u.position, (x, y) {
        if (!fits(x, y)) return false;
        final others = standing[key(x, y)]?.where((o) => o != u.ownerID) ?? const <String>[];
        return pass == 0 ? others.isEmpty : !others.any((o) => DiplomacyRules.atWar(state, u.ownerID, o));
      }, maxDistance: searchLimit);
      if (found != null) return found;
    }
    return null;
  }
}
