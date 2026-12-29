import '../../models/game/air_state.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/units/air_order.dart';
import '../../models/units/unit.dart';
import '../action_result.dart';
import '../combat_rules.dart';
import '../diplomacy_rules.dart';
import '../fog_of_war.dart';
import '../stealth_rules.dart';
import '../territory_rules.dart';
import 'air_approach.dart';
import 'air_flight.dart';
import 'air_orders.dart';
import 'air_patrols.dart';
import 'air_report.dart';

/// The result of an order: what the rules do with it, and what happened on the way.
typedef AirOutcome = (ActionResult, AirReport?);

/// The flights of the orders that leave the base: attack, scout, patrol, jump and airlift. Each is worked out in one step:
/// the way there, the fire on the way, the effect, and home again. A preview asks the same functions about the state as
/// the player sees it.
class AirMissions {
  AirMissions._();

  /// The tiles around its target a scouting aircraft without sight of its own uncovers.
  static const int leastReveal = 6;

  static AirOutcome _no(GameState state, ActionError error) => (ActionResult.fail(state, error), null);

  /// The aircraft [ids], checked for [order] as a squad: own, one type and one base.
  static (List<Unit>, ActionError?) _squad(GameState state, String playerId, List<String> ids, AirOrder order) {
    final out = <Unit>[];
    if (ids.isEmpty || ids.toSet().length != ids.length) return (out, ActionError.unitNotFound);
    for (final id in ids) {
      final unit = GameState.unitById(state.units, id);
      if (unit == null) return (out, ActionError.unitNotFound);
      if (unit.ownerID != playerId) return (out, ActionError.notOwner);
      final error = AirOrders.cannotOrder(state, unit, order);
      if (error != null) return (out, error);
      if (out.isNotEmpty && (unit.type != out.first.type || unit.position != out.first.position)) {
        return (out, ActionError.wrongUnitType);
      }
      out.add(unit);
    }
    return (out, null);
  }

  /// The way of [unit] from its base to [target], or the reason there is none within its radius.
  static (List<Position>?, ActionError?) pathTo(GameState state, Unit unit, Position target, {Position? from}) {
    final start = from ?? unit.position;
    final radius = AirFlight.radiusOf(state, unit);
    if (unit.position.manhattanDistance(target) > radius) return (null, ActionError.outOfRange);
    final path = AirFlight.path(state, unit, start, target, 2 * radius);
    if (path == null) return (null, ActionError.noOverflight);
    if (from == null && path.length - 1 > radius) return (null, ActionError.outOfRange);
    return (path, null);
  }

  /// Whether [player] may aim at [target]: what it sees, or a building it remembers.
  static bool knows(GameState state, String player, Position target) =>
      sees(state, player, target) || Perception.remembered(state, player).any((m) => m.building.position == target);

  /// Whether [player] sees [target] now.
  static bool sees(GameState state, String player, Position target) =>
      !state.fogOfWar || Vision.of(state, player).sees(target);

  /// The players who saw [at] as the flight of [owner] set out or see it once it is over: a strike that takes the only
  /// observer does not take what it saw. Computer players count when they are at war with [owner]: they remember the
  /// aircraft that struck them (6.5).
  static List<String> _witnesses(GameState before, GameState after, String owner, Position at) => [
        if (before.fogOfWar)
          for (final p in before.playerManager.allPlayers)
            if ((!p.isAI || DiplomacyRules.atWar(before, p.id, owner)) &&
                (Vision.of(before, p.id).sees(at) || Vision.of(after, p.id).sees(at)))
              p.id,
      ];

  /// [state] with the flight noted for the round report. [before] is the state it set out from.
  static GameState _noted(
          GameState before, GameState state, AirOrder order, Unit unit, int count, Position to, AirReport report) =>
      state.copyWith(
          events: state.events.withAirFlight(AirFlightRecord(
              round: state.turn,
              owner: unit.ownerID,
              order: order,
              unitType: unit.type,
              count: count,
              from: unit.position,
              to: to,
              sawFrom: _witnesses(before, state, unit.ownerID, unit.position),
              sawTo: _witnesses(before, state, unit.ownerID, to),
              hits: [for (final h in report.hits) h.seenBy(_witnesses(before, state, unit.ownerID, h.at))])));

  /// The aircraft [ids] after their order: spent and at home.
  static GameState _flown(GameState state, Iterable<String> ids, Map<String, Position> bases) {
    final flew = ids.toSet();
    return state.copyWith(units: [
      for (final u in state.units)
        if (flew.contains(u.id)) u.spent().copyWith(position: bases[u.id]) else u,
    ]);
  }

  static AirOutcome attack(GameState state, String playerId, List<String> ids, Position target,
      {List<String> escortIds = const []}) {
    final (squad, error) = _squad(state, playerId, ids, AirOrder.attack);
    if (error != null) return _no(state, error);
    final escorts = <Unit>[];
    if (escortIds.isNotEmpty) {
      final (found, escortError) = _squad(state, playerId, escortIds, AirOrder.attack);
      if (escortError != null) return _no(state, escortError);
      if (found.any((e) => !AirApproach.intercepts(e) || e.position != squad.first.position || ids.contains(e.id))) {
        return _no(state, ActionError.wrongUnitType);
      }
      escorts.addAll(found);
    }
    // One way for the whole flight: that of an aircraft that has to keep out of closed land, when there is one.
    final slowest = [...squad, ...escorts].where((u) => u.spec.stealth == null).firstOrNull ?? squad.first;
    final (path, pathError) = pathTo(state, slowest, target);
    if (path == null) return _no(state, pathError!);
    for (final flyer in [squad.first, ...escorts]) {
      if (path.length - 1 > AirFlight.radiusOf(state, flyer)) return _no(state, ActionError.outOfRange);
    }
    if (!knows(state, playerId, target)) return _no(state, ActionError.nothingToAttack);
    // Refused before anything flies when the strike could not do anything.
    final over = path.length > 1 ? path[path.length - 2] : path.first;
    // What is concealed is settled with the aircraft at their base: a flight finds nothing by coming close.
    final hidden = StealthRules.anyStealth(state.units)
        ? StealthRules.concealedFrom(AirPatrols.deployed(state), Vision.sideOf(state, playerId))
        : const <String>{};
    final tried = _strike(state, playerId, ids.first, over, target, hidden);
    if (!tried.ok) return _no(state, tried.error!);
    final bases = {for (final u in [...squad, ...escorts]) u.id: u.position};
    var (next, report) = AirApproach.fly(state, [...escortIds, ...ids], path, escortIds: escortIds.toSet());
    // The squad strikes one after another; when the target is gone the rest hits what is still there.
    for (final id in ids) {
      if (GameState.unitById(next.units, id) == null) continue;
      final struck = _strike(next, playerId, id, over, target, hidden);
      if (struck.ok) next = AirPatrols.recalled(struck.state, next);
    }
    next = _noted(state, next, AirOrder.attack, squad.first, squad.length + escorts.length, target, report);
    return (ActionResult.ok(_flown(next, bases.keys, bases)), report);
  }

  /// The attack of the aircraft [id] from the tile [over] on [target], on the state as deployed.
  static ActionResult _strike(
      GameState state, String playerId, String id, Position over, Position target, Set<String> hidden) {
    final at = AirPatrols.deployed(state);
    final there = at.copyWith(units: [for (final u in at.units) u.id == id ? u.copyWith(position: over) : u]);
    return CombatRules.attack(there, playerId, id, target, hidden: hidden);
  }

  static AirOutcome scout(GameState state, String playerId, List<String> ids, Position target) {
    final (squad, error) = _squad(state, playerId, ids, AirOrder.scout);
    if (error != null) return _no(state, error);
    final (path, pathError) = pathTo(state, squad.first, target);
    if (path == null) return _no(state, pathError!);
    final bases = {for (final u in squad) u.id: u.position};
    var (next, report) = AirApproach.fly(state, ids, path);
    var radius = 0;
    for (final id in ids) {
      final unit = GameState.unitById(next.units, id);
      if (unit == null) continue;
      final sees = unit.spec.vision > 0 ? unit.spec.vision : leastReveal;
      if (sees > radius) radius = sees;
    }
    if (radius > 0) {
      next = next.copyWith(reveals: [...next.reveals, Reveal(playerId: playerId, centre: target, radius: radius)]);
    }
    next = _noted(state, next, AirOrder.scout, squad.first, squad.length, target, report);
    return (ActionResult.ok(_flown(next, ids, bases)), report);
  }

  static AirOutcome patrol(GameState state, String playerId, List<String> ids, Position centre) {
    final (squad, error) = _squad(state, playerId, ids, AirOrder.patrol);
    if (error != null) return _no(state, error);
    final (path, pathError) = pathTo(state, squad.first, centre);
    if (path == null) return _no(state, pathError!);
    final bases = {for (final u in squad) u.id: u.position};
    var (next, report) = AirApproach.fly(state, ids, path);
    next = next.copyWith(patrols: [
      ...next.patrols,
      for (final id in ids)
        if (GameState.unitById(next.units, id) != null) Patrol(unitId: id, ownerId: playerId, centre: centre),
    ]);
    next = _noted(state, next, AirOrder.patrol, squad.first, squad.length, centre, report);
    return (ActionResult.ok(_flown(next, ids, bases)), report);
  }

  /// The tiles [count] paratroopers of [playerId] land on around [target]: the tile and the ones beside it that are free,
  /// seen, walkable and open to the player.
  static List<Position> landing(GameState state, String playerId, Position target, int count) {
    final taken = {for (final u in AirPatrols.deployed(state).units) if (!state.isEmbarked(u.id)) u.position};
    final built = {for (final b in state.buildings) if (b.ownerID != playerId) b.position};
    final out = <Position>[];
    for (final (dx, dy) in const [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (out.length == count) break;
      final p = Position(x: target.x + dx, y: target.y + dy);
      final tile = state.map.getTile(p);
      if (tile.type == TileType.water || !tile.isWalkable || taken.contains(p) || built.contains(p)) continue;
      if (TerritoryRules.isClosedAt(state, playerId, p) || !sees(state, playerId, p)) continue;
      out.add(p);
    }
    return out;
  }

  static AirOutcome jump(GameState state, String playerId, String planeId, Position target) {
    final (squad, error) = _squad(state, playerId, [planeId], AirOrder.jump);
    if (error != null) return _no(state, error);
    final plane = squad.first;
    final jumpers = [
      for (final id in state.cargo[planeId] ?? const <String>[])
        if (GameState.unitById(state.units, id) case final u? when u.spec.dropRange > 1) u,
    ];
    if (jumpers.isEmpty) return _no(state, ActionError.wrongUnitType);
    final (path, pathError) = pathTo(state, plane, target);
    if (path == null) return _no(state, pathError!);
    final tiles = landing(state, playerId, target, jumpers.length);
    if (tiles.length < jumpers.length) return _no(state, ActionError.notEnoughFreeTiles);
    final bases = {planeId: plane.position};
    var (next, report) = AirApproach.fly(state, [planeId], path);
    if (GameState.unitById(next.units, planeId) != null) {
      final places = {for (var i = 0; i < jumpers.length; i++) jumpers[i].id: tiles[i]};
      next = next.copyWith(
        units: [
          for (final u in next.units)
            if (places[u.id] case final at?) u.spent().copyWith(position: at) else u,
        ],
        cargo: {
          for (final e in next.cargo.entries)
            e.key: e.key == planeId ? [for (final id in e.value) if (!places.containsKey(id)) id] : e.value,
        },
      );
    }
    next = _noted(state, next, AirOrder.jump, plane, 1, target, report);
    return (ActionResult.ok(_flown(next, [planeId], bases)), report);
  }

  static AirOutcome lift(
      GameState state, String playerId, String helicopterId, List<String> passengerIds, Position drop) {
    final (squad, error) = _squad(state, playerId, [helicopterId], AirOrder.airlift);
    if (error != null) return _no(state, error);
    final helicopter = squad.first;
    if (passengerIds.isEmpty || passengerIds.length > helicopter.spec.capacity || passengerIds.toSet().length != passengerIds.length) {
      return _no(state, ActionError.wrongUnitType);
    }
    final passengers = <Unit>[];
    for (final id in passengerIds) {
      final u = GameState.unitById(state.units, id);
      if (u == null) return _no(state, ActionError.unitNotFound);
      if (u.ownerID != playerId) return _no(state, ActionError.notOwner);
      if (u.isAir || u.isNaval || state.isEmbarked(id)) return _no(state, ActionError.wrongUnitType);
      if (passengers.isNotEmpty && u.position != passengers.first.position) return _no(state, ActionError.outOfRange);
      passengers.add(u);
    }
    final from = passengers.first.position;
    final (there, thereError) = pathTo(state, helicopter, from);
    if (there == null) return _no(state, thereError!);
    // Pick-up and drop each within the radius of the base, counted around closed land.
    final (_, dropError) = pathTo(state, helicopter, drop);
    if (dropError != null) return _no(state, dropError);
    final (on, onError) = pathTo(state, helicopter, drop, from: from);
    if (on == null) return _no(state, onError!);
    if (landing(state, playerId, drop, 1).firstOrNull != drop) return _no(state, ActionError.notEnoughFreeTiles);
    final path = [...there, ...on.skip(1)];
    final bases = {helicopterId: helicopter.position};
    var (next, report) = AirApproach.fly(state, [helicopterId], path);
    if (GameState.unitById(next.units, helicopterId) != null) {
      final ids = passengerIds.toSet();
      next = next.copyWith(units: [
        for (final u in next.units) ids.contains(u.id) ? u.spent().copyWith(position: drop) : u,
      ]);
    } else {
      // Shot down after the pick-up: they are lost with it; before it: they never boarded.
      final fell = report.hits.lastWhere((h) => h.targetId == helicopterId);
      if (path.indexOf(fell.at) >= there.length - 1) {
        final ids = passengerIds.toSet();
        next = next.copyWith(units: [for (final u in next.units) if (!ids.contains(u.id)) u]);
      }
    }
    next = _noted(state, next, AirOrder.airlift, helicopter, 1, drop, report);
    return (ActionResult.ok(_flown(next, [helicopterId], bases)), report);
  }
}
