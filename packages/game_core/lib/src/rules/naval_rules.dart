import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/game/diplomacy.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import 'action_result.dart';
import 'diplomacy_rules.dart';
import 'rule_helpers.dart';
import 'territory_rules.dart';

/// Boats: where they appear, and how land units get on and off them.
class NavalRules {
  NavalRules._();

  /// How many land units a boat of [type] carries (0: none).
  static int capacity(UnitType type) => UnitSpecs.of(type).capacity;

  static bool _isWater(GameState state, Position p) =>
      state.map.getTile(p).type == TileType.water;

  static bool _occupied(GameState state, Position p) =>
      state.units.any((u) => u.position == p && !state.isEmbarked(u.id));

  /// Whether a unit of [other] leaves room for one of [playerId] to step off beside it: own and allied units do, as
  /// for walking; strangers, at peace or at war, do not.
  static bool _sharesTile(GameState state, String playerId, String other) =>
      other == playerId || DiplomacyRules.statusOf(state, playerId, other) == DiplomaticStatus.alliance;

  static bool runwayMissing(GameState state, Unit plane) =>
      plane.spec.runway && !state.buildings.any((b) =>
          b.ownerID == plane.ownerID &&
          b.type == BuildingType.airfield &&
          b.position == plane.position);

  /// A free water tile for a boat built at [harbour] by [playerId]: next to it first, then farther out (up to four tiles).
  /// Never the harbour's own land tile, never water of a player whose land is closed to [playerId]. Null if the sea around the
  /// harbour is full, or ([seaIsClosed]) closed.
  static Position? spawnTile(
      GameState state, Position harbour, String playerId) {
    final closed = TerritoryRules.closedLand(state, playerId);
    for (var radius = 1; radius <= 4; radius++) {
      for (var dx = -radius; dx <= radius; dx++) {
        final dy = radius - dx.abs();
        for (final sy in dy == 0 ? [0] : [dy, -dy]) {
          final p = Position(x: harbour.x + dx, y: harbour.y + sy);
          if (_isWater(state, p) &&
              !_occupied(state, p) &&
              !closed.closedAt(p.x, p.y)) {
            return p;
          }
        }
      }
    }
    return null;
  }

  /// Whether the sea around [harbour] is closed to [playerId]: there is water within four tiles, and all of it belongs to players
  /// the player is at peace with. Then [spawnTile] stays null for good, not only while the sea is full.
  static bool seaIsClosed(GameState state, Position harbour, String playerId) {
    final closed = TerritoryRules.closedLand(state, playerId);
    var water = false;
    for (var dx = -4; dx <= 4; dx++) {
      for (var dy = -(4 - dx.abs()); dy <= 4 - dx.abs(); dy++) {
        final p = Position(x: harbour.x + dx, y: harbour.y + dy);
        if ((dx == 0 && dy == 0) || !_isWater(state, p)) continue;
        if (!closed.closedAt(p.x, p.y)) return false;
        water = true;
      }
    }
    return water;
  }

  /// Whether a passenger of [playerId] could step onto [target]: land that is not closed to the player, with nobody but own
  /// and allied units on it and no building of another player.
  static bool canLandOn(GameState state, String playerId, Position target) {
    if (TerritoryRules.isClosedAt(state, playerId, target)) return false;
    if (!state.map.getTile(target).isWalkable && !state.hasDamAt(target)) {
      return false;
    }
    final x = target.x, y = target.y;
    final units = state.units;
    for (var i = 0; i < units.length; i++) {
      final p = units[i].position;
      if (p.x == x && p.y == y && !_sharesTile(state, playerId, units[i].ownerID) && !state.isEmbarked(units[i].id)) {
        return false;
      }
    }
    final buildings = state.buildings;
    for (var i = 0; i < buildings.length; i++) {
      final p = buildings[i].position;
      if (p.x == x && p.y == y && buildings[i].ownerID != playerId) {
        return false;
      }
    }
    return true;
  }

  /// Like [canLandOn], on a tile no unit stands on: where the computer players put their troops ashore, so that a
  /// landing spreads along the beach instead of piling up on one tile.
  static bool canLandAlone(GameState state, String playerId, Position target) =>
      !_occupied(state, target) && canLandOn(state, playerId, target);

  /// [canLandOn] for many tiles of one state: who stands where (and the
  /// dams) is collected once.
  static bool Function(Position) landing(GameState state, String playerId, {bool alone = false}) {
    int key(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);
    final aboard = {for (final ids in state.cargo.values) ...ids};
    final standing = {
      for (final u in state.units)
        if ((alone || !_sharesTile(state, playerId, u.ownerID)) && !aboard.contains(u.id)) key(u.position),
    };
    final foreign = <int>{}, dams = <int>{};
    for (final b in state.buildings) {
      if (b.ownerID != playerId) foreign.add(key(b.position));
      if (b.type == BuildingType.dam) dams.add(key(b.position));
    }
    final closed = TerritoryRules.closedLand(state, playerId);
    return (target) {
      if (closed.closedAt(target.x, target.y)) return false;
      final k = key(target);
      if (!state.map.getTile(target).isWalkable && !dams.contains(k)) {
        return false;
      }
      return !standing.contains(k) && !foreign.contains(k);
    };
  }

  static List<Unit> cargoOf(GameState state, String boatId) {
    final ids = state.cargo[boatId] ?? const <String>[];
    if (ids.isEmpty) return <Unit>[];
    // The places of the passengers by the id index, in list order, each once
    // (what a look through all units for their ids gives).
    final units = state.units;
    final places = <int>[];
    for (final id in ids) {
      places.addAll(GameState.placesOf(units, id));
    }
    places.sort();
    return [
      for (var k = 0; k < places.length; k++)
        if (k == 0 || places[k] != places[k - 1]) units[places[k]],
    ];
  }

  /// A land unit next to a boat of its owner steps on board and uses up its turn.
  static ActionResult embark(
      GameState state, String playerId, String unitId, String boatId) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    final (boat, boatErr) = RuleLookup.ownedUnit(state, playerId, boatId);
    if (boat == null) return ActionResult.fail(state, boatErr!);
    // A stealth unit is never carried (no cargo, 6.2.2 rule 12): a partisan would otherwise cross a closed sea in a galley without the covert flag.
    if (unit.isNaval ||
        unit.isAir ||
        unit.spec.stealth != null ||
        capacity(boat.type) == 0) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    if (state.isEmbarked(unit.id)) {
      return ActionResult.fail(state, ActionError.embarked);
    }
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (runwayMissing(state, boat)) {
      return ActionResult.fail(state, ActionError.noRunway);
    }
    // Next to the transport, or on its tile (units trained at an airfield stand there).
    if (unit.position.manhattanDistance(boat.position) > 1) {
      return ActionResult.fail(state, ActionError.notAdjacent);
    }
    final onBoard = state.cargo[boat.id] ?? const <String>[];
    if (onBoard.length >= capacity(boat.type)) {
      return ActionResult.fail(state, ActionError.boatFull);
    }
    final units = state.units
        .map((u) => u.id == unit.id
            ? u.copyWith(position: boat.position, actionsLeft: 0, halfPoint: false)
            : u)
        .toList();
    return ActionResult.ok(state.copyWith(
      units: units,
      cargo: {
        ...state.cargo,
        boat.id: [...onBoard, unit.id]
      },
    ));
  }

  /// A passenger steps off the boat onto land right next to it, where [canLandOn] lets it.
  static ActionResult disembark(
      GameState state, String playerId, String unitId, Position target) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    final boatId = state.cargo.entries
        .where((e) => e.value.contains(unit.id))
        .map((e) => e.key)
        .firstOrNull;
    if (boatId == null) {
      return ActionResult.fail(state, ActionError.notEmbarked);
    }
    final boat = state.units.where((u) => u.id == boatId).firstOrNull;
    if (boat == null) return ActionResult.fail(state, ActionError.notEmbarked);
    final reach = boat.position.manhattanDistance(target);
    // A plane is left on its runway onto the tile beside it: dropping farther is the jump order.
    if (reach < 1 || reach > (boat.spec.runway ? 1 : unit.spec.dropRange)) {
      return ActionResult.fail(state, ActionError.notAdjacent);
    }
    if (!state.map.getTile(target).isWalkable && !state.hasDamAt(target)) {
      return ActionResult.fail(state, ActionError.notWalkable);
    }
    if (TerritoryRules.isClosedAt(state, playerId, target)) {
      return ActionResult.fail(state, ActionError.borderClosed);
    }
    if (!canLandOn(state, playerId, target)) {
      return ActionResult.fail(state, ActionError.occupied);
    }
    if (runwayMissing(state, boat)) {
      return ActionResult.fail(state, ActionError.noRunway);
    }
    final remaining =
        unit.spec.amphibious && unit.actionsLeft > 0 ? unit.actionsLeft - 1 : 0;
    final rest = (state.cargo[boatId] ?? const <String>[])
        .where((id) => id != unit.id)
        .toList();
    final cargo = {...state.cargo};
    rest.isEmpty ? cargo.remove(boatId) : cargo[boatId] = rest;
    final units = state.units
        .map((u) => u.id == unit.id
            ? u.copyWith(position: target, actionsLeft: remaining, halfPoint: unit.spec.amphibious && unit.halfPoint)
            : u)
        .toList();
    return ActionResult.ok(state.copyWith(units: units, cargo: cargo));
  }
}
