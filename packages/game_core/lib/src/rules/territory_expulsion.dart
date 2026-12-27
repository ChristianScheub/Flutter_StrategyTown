import 'swim_rules.dart';
import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/list_changes.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';
import 'air/air_bases.dart';
import 'air_rules.dart';
import '../models/game/diplomacy.dart' show Diplomacy, DiplomaticStatus;
import 'nearest_tile.dart';
import 'territory.dart';
import 'territory_rules.dart';

/// The one place where units that stand on land they have no right to be on are moved out (concept ConceptBorder.md, 6.2,
/// P-08, ADR-006). The path finder treats the land of a player at peace as closed, so a unit that stands in it, because a
/// peace treaty followed a war or a city was founded or grew around it, could hardly move any more: it is moved to the nearest
/// tile it may stand on. A unit on a tile of its own (an enclave) stands on its own land and stays; leaving it is a crossing
/// like any other.
abstract final class TerritoryExpulsion {
  /// How far (Manhattan distance) a unit is looked for a tile; beyond it, or when there is none, it stays.
  static const int searchLimit = 30;

  /// [state] with every stranded unit moved to the nearest tile it may stand on, and what happened to each of them (a unit
  /// that has no tile within reach stays and is told of once: asking again for the same unit on the same tile adds nothing).
  /// The same state when nobody can be moved and nothing is new. Passengers go with their boat. Deterministic: the units in the
  /// order of the list, each to the first tile of a ring search with a fixed tie order ([NearestTile]).
  ///
  /// A **stealth unit is skipped** (arsenal concept 6.2.3 rule 3): it is an intruder, and `CovertRules.settle` decides about it (it moves
  /// the ones that the land owner's side found through [expel], and leaves the others alone, so a covert unit that nobody finds may stay).
  /// The one exception is a stealth unit that stands on the land of a player whose right of passage with the unit's owner ran out in
  /// this round ([passageEnded], the pair keys `Diplomacy.key` of `endOfRound`): it came in by right and is moved out like any ship.
  static (GameState, List<Expulsion>) settle(GameState state, {Set<String> passageEnded = const {}}) {
    final land = Territory.of(state);
    if (land.owners.isEmpty) return (state, const []);
    final closedFor = <String, ClosedLand>{};
    ClosedLand closed(String player) => closedFor[player] ??= TerritoryRules.closedLand(state, player);
    // Who is aboard is only asked about the few units on closed land: every command that moves a border looks at all of them.
    Set<String>? aboard;
    final stranded = <int>[];
    // Units of one owner stand together in the list, many on one tile: the last
    // answer is kept at hand.
    String? owner;
    var x = 0, y = 0;
    var shut = false;
    for (var i = 0; i < state.units.length; i++) {
      final u = state.units[i];
      final p = u.position;
      if (p.x != x || p.y != y || !identical(u.ownerID, owner)) {
        owner = u.ownerID;
        x = p.x;
        y = p.y;
        // Nobody's land and the unit's own are never closed (see
        // [TerritoryRules.isClosed]): most units stand on one of them, so the
        // closed owners are only asked about the others.
        final at = land.ownerIdAt(x, y);
        shut = at != null && !identical(at, owner) && closed(u.ownerID).owners.contains(at);
      }
      if (!shut) continue;
      if ((aboard ??= {for (final ids in state.cargo.values) ...ids}).contains(u.id)) continue;
      // A parked aircraft is never expelled by itself: it moves with its carrier.
      if (_parked(state, u)) continue;
      if (u.spec.stealth != null && !passageEnded.contains(Diplomacy.key(u.ownerID, land.ownerIdAt(u.position.x, u.position.y)!))) continue;
      stranded.add(i);
    }
    return _move(state, land, closed, stranded);
  }

  /// [state] with the units [unitIds] moved to the nearest tile they may stand on, and what happened to each (the same function that
  /// [settle] moves the stranded ordinary units with: 6.2.3 rule 3). `CovertRules.settle` hands it the intruders that were found. A unit
  /// that does not stand on land closed to its owner is left where it is.
  static (GameState, List<Expulsion>) expel(GameState state, Iterable<String> unitIds) {
    final land = Territory.of(state);
    if (land.owners.isEmpty) return (state, const []);
    final closedFor = <String, ClosedLand>{};
    ClosedLand closed(String player) => closedFor[player] ??= TerritoryRules.closedLand(state, player);
    final wanted = unitIds.toSet();
    final aboard = {for (final ids in state.cargo.values) ...ids};
    final stranded = <int>[];
    for (var i = 0; i < state.units.length; i++) {
      final u = state.units[i];
      if (wanted.contains(u.id) && !aboard.contains(u.id) && !_parked(state, u) && closed(u.ownerID).closedAt(u.position.x, u.position.y)) stranded.add(i);
    }
    return _move(state, land, closed, stranded);
  }

  /// Whether [u] is an aircraft on a base of its owner.
  static bool _parked(GameState state, Unit u) => AirBases.isBased(u) && AirBases.hasBaseAt(state, u.ownerID, u.position);

  static (GameState, List<Expulsion>) _move(GameState state, Territory land, ClosedLand Function(String) closed, List<int> stranded) {
    if (stranded.isEmpty) return (state, const []);
    final aboard = {for (final ids in state.cargo.values) ...ids};
    final units = [...state.units];
    // Who stands where and what is built where, to keep clear of what would be in the way.
    final standing = <int, List<String>>{};
    for (final u in units) {
      if (!aboard.contains(u.id)) (standing[Position.hashKey(u.position.x, u.position.y)] ??= []).add(u.ownerID);
    }
    final buildingAt = <int, String>{for (final b in state.buildings) Position.hashKey(b.position.x, b.position.y): b.ownerID};
    final told = {
      for (final e in state.events.expulsions)
        if (e.to == null) e.unitId: e.from,
    };
    // The tiles of carriers: two of one owner may not end on the same one.
    final carriers = <String>{for (final u in units) if (u.spec.hangar > 0) _carrierKey(u.ownerID, u.position)};
    final report = <Expulsion>[];
    final changed = <int>[];
    final moved = <String, Position>{};
    for (final i in stranded) {
      final u = units[i];
      final to = _where(state, land, closed(u.ownerID), u, standing, buildingAt, carriers);
      if (to == null) {
        if (told[u.id] != u.position) {
          report.add(Expulsion(
              round: state.turn,
              unitId: u.id,
              unitType: u.type,
              owner: u.ownerID,
              landOwner: land.ownerIdAt(u.position.x, u.position.y)!,
              from: u.position,
              to: null,
              fights: _fights(u)));
        }
        continue;
      }
      report.add(Expulsion(
          round: state.turn,
          unitId: u.id,
          unitType: u.type,
          owner: u.ownerID,
          landOwner: land.ownerIdAt(u.position.x, u.position.y)!,
          from: u.position,
          to: to,
          fights: _fights(u)));
      standing[Position.hashKey(u.position.x, u.position.y)]?.remove(u.ownerID);
      (standing[Position.hashKey(to.x, to.y)] ??= []).add(u.ownerID);
      units[i] = u.copyWith(position: to);
      changed.add(i);
      moved[u.id] = to;
      if (u.spec.hangar > 0) {
        carriers
          ..remove(_carrierKey(u.ownerID, u.position))
          ..add(_carrierKey(u.ownerID, to));
      }
    }
    if (report.isEmpty) return (state, const []);
    final events = state.events.withExpulsions(report);
    if (moved.isEmpty) return (state.copyWith(events: events), report);
    // Passengers travel with their boat.
    final places = {for (var i = 0; i < units.length; i++) units[i].id: i};
    // Aircraft move with their carrier.
    for (var i = 0; i < state.units.length; i++) {
      final carrier = state.units[i];
      final to = carrier.spec.hangar > 0 ? moved[carrier.id] : null;
      if (to == null) continue;
      for (final a in AirBases.aircraftAt(state, carrier.ownerID, carrier.position)) {
        final j = places[a.id]!;
        units[j] = units[j].copyWith(position: to);
        changed.add(j);
        moved[a.id] = to;
      }
    }
    for (final entry in state.cargo.entries) {
      final to = moved[entry.key];
      if (to == null) continue;
      for (final id in entry.value) {
        final i = places[id];
        if (i == null) continue;
        units[i] = units[i].copyWith(position: to);
        changed.add(i);
      }
    }
    ListChanges.replaced(units, state.units, changed..sort());
    return (state.copyWith(units: units, events: events), report);
  }

  static String _carrierKey(String owner, Position at) => '$owner:${at.x},${at.y}';

  static bool _fights(Unit u) => u.isCombatUnit && u.type != UnitType.commander;

  /// The nearest tile [u] may stand on: open to its owner, of the right kind for the unit (an aircraft within fuel range of an
  /// airfield), with no building of another player and no unit of another player on it (a second try accepts units of players it
  /// is not at war with). Null: none within the limit.
  static Position? _where(GameState state, Territory land, ClosedLand closed, Unit u, Map<int, List<String>> standing,
      Map<int, String> buildingAt, Set<String> carriers) {
    final map = state.map;
    final needsFuel = u.isAir && u.spec.fuel > 0;
    bool fits(int x, int y) {
      if (closed.closedAt(x, y)) return false;
      final at = Position(x: x, y: y);
      if (!map.isValidPosition(at)) return false;
      if (u.spec.hangar > 0 && carriers.contains(_carrierKey(u.ownerID, at))) return false;
      final built = buildingAt[Position.hashKey(x, y)];
      if (built != null && built != u.ownerID) return false;
      if (u.isAir) return !needsFuel || (AirRules.fuelSlack(state, u, at) ?? -1) >= 0;
      final tile = map.getTileAt(x, y);
      if (u.isNaval) return tile.type == TileType.water && !state.hasDamAt(at);
      // (a swimmer may stay in the water)
      return tile.isWalkable || (tile.type == TileType.water && state.hasDamAt(at)) || SwimRules.isSwimming(state, u) && SwimRules.isOpenWater(state, at);
    }

    for (var pass = 0; pass < 2; pass++) {
      final found = NearestTile.find(u.position, (x, y) {
        if (!fits(x, y)) return false;
        final others = standing[Position.hashKey(x, y)]?.where((o) => o != u.ownerID) ?? const <String>[];
        return pass == 0 ? others.isEmpty : !others.any((o) => state.diplomacy.status(u.ownerID, o) == DiplomaticStatus.war);
      }, maxDistance: searchLimit);
      if (found != null) return found;
    }
    return null;
  }
}
