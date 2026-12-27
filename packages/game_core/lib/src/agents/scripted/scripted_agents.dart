import 'dart:math' as math;

import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/combat/combat_system.dart';
import '../../models/game/game_state.dart';
import '../../models/game/objective_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../commands/game_command.dart';
import '../../models/units/air_order.dart';
import '../../rules/air/air_approach.dart';
import '../../rules/air/air_bases.dart';
import '../../rules/air/air_flight.dart';
import '../../rules/air/air_missions.dart';
import '../../models/units/unit.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/naval_rules.dart';
import '../../rules/objectives/conditions.dart';
import '../../rules/objectives/objective_library.dart';
import '../../rules/objectives/objectives.dart';
import '../../rules/objectives/orders.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import '../player_agent.dart';
import '../rule_based/ai_view.dart';
import '../../models/same_sort.dart';

/// The one place that turns a seat role of a mission into its behaviour. Scripted agents keep no memory, so a loaded
/// game plays on exactly as it would have.
PlayerAgent scriptedAgentFor(SeatRole role) => ScriptedAgent(role);

/// A computer side of a mission: each unit follows the first order of the mission that applies to it (see [Order]),
/// else the role of the side.
final class ScriptedAgent implements PlayerAgent {
  const ScriptedAgent(this.role);

  final SeatRole role;

  @override
  void playTurn(AgentSession session) {
    // The orders are read once, so the units of a side do not change their minds in the middle of its turn.
    final orders = _orders(session);
    final fighters = _fighters(session);
    for (final id in _units(session, orders)) {
      if (session.real.isEmbarked(id)) continue;
      final order = orders[id];
      final unit = _unit(session, id);
      if (unit != null && unit.isAir && unit.combatCapability != null) {
        _fly(session, unit, strike: order is Assault || order == null && role == SeatRole.assault);
      } else if (order == null) {
        if (fighters.contains(id)) _byRole(session, id);
      } else {
        _byOrder(session, id, order);
      }
    }
  }

  /// An aircraft does not move: it takes an order from its base. It strikes where it is sent to storm and can see
  /// something in its radius; else a fighter patrols over its base. A badly damaged one rests to be repaired.
  void _fly(AgentSession session, Unit unit, {required bool strike}) {
    if (!unit.canAct || !AirBases.hasBaseAt(session.real, session.playerId, unit.position)) return;
    if (unit.currentHealth < unit.maxHealth / 2) return;
    if (strike && _strikeByAir(session, unit)) return;
    if (AirApproach.intercepts(unit) && _patrolsAt(session, unit.position) < _standingPatrol) {
      session.issue(AirPatrol(session.playerId, [unit.id], unit.position));
    }
  }

  /// A side keeps one fighter up over each of its bases; the others wait parked until they are sent to storm.
  static const int _standingPatrol = 1;

  int _patrolsAt(AgentSession session, Position base) =>
      session.real.patrols.where((p) => p.ownerId == session.playerId && p.centre == base).length;

  /// Attacks the nearest enemy in sight that the flight of [unit] gets to.
  bool _strikeByAir(AgentSession session, Unit unit) {
    final state = session.state;
    final me = session.playerId;
    if (!unit.spec.airOrders.contains(AirOrder.attack)) return false;
    final radius = AirFlight.radiusOf(state, unit);
    final targets = [
      for (final p in _enemyPositions(state, me, hunter: unit))
        if (unit.position.manhattanDistance(p) <= radius && AirMissions.sees(state, me, p)) p,
    ]..sortSame((a, b) => _nearer(unit.position, a, b));
    for (final target in targets.toSet().take(_tries)) {
      final (result, report) = AirMissions.attack(state, me, [unit.id], target);
      if (!result.ok || report!.shotDown.contains(unit.id)) continue;
      if (session.issue(AirAttack(me, [unit.id], target)).ok) return true;
    }
    return false;
  }

  void _byRole(AgentSession session, String id) {
    if (role == SeatRole.guard) {
      _attackInReach(session, id);
    } else {
      _storm(session, id);
    }
  }

  /// What the `assault` role does, for fighters only: a cart with an order of its own never charges the enemy.
  void _storm(AgentSession session, String id) {
    if (_unit(session, id)?.combatCapability == null) return;
    if (_attackInReach(session, id)) return;
    _march(session, id);
    _attackInReach(session, id);
  }

  void _byOrder(AgentSession session, String id, Behaviour behaviour) {
    switch (behaviour) {
      case Assault():
        _storm(session, id);
      case Hold(:final area):
        if (_attackInReach(session, id)) return;
        final unit = _unit(session, id);
        if (unit == null || area.contains(unit.position)) return;
        _moveInto(session, id, area);
        _attackInReach(session, id);
      case Land(:final beach):
        _land(session, id, beach);
      case Advance(:final area):
        if (_attackInReach(session, id)) return;
        _moveInto(session, id, area);
        _attackInReach(session, id);
      case Flee(:final area):
        _moveInto(session, id, area);
      case Protect(:final group, :final reach):
        final ward = _ward(session, group, id);
        if (ward == null) return _byRole(session, id);
        if (_attackInReach(session, id)) return;
        final at = ward.position;
        final unit = _unit(session, id);
        if (unit == null || unit.position.manhattanDistance(at) <= reach) return;
        _moveInto(session, id, Area(at.x - reach, at.y - reach, at.x + reach, at.y + reach), near: at);
        _attackInReach(session, id);
    }
  }

  /// Puts the passengers of the boat [id] onto the beach, sailing towards it first where none can step off yet. Where
  /// the whole beach is taken it sails up to it all the same; a boat that cannot put ashore attacks what is in reach.
  void _land(AgentSession session, String id, Area beach) {
    // (who carries nobody in an order for the boats and their passengers goes by the side's role)
    final carrier = _unit(session, id);
    if (carrier == null) return;
    if (NavalRules.capacity(carrier.type) == 0) return _byRole(session, id);
    if (_passengers(session, id).isEmpty) return;
    _putAshore(session, id, beach);
    final boat = _unit(session, id);
    if (boat == null || _passengers(session, id).isEmpty) return;
    if (boat.canMove) {
      final state = session.real;
      // The water next to free tiles of the beach; where there is none, next to any of it.
      var goals = _offShore(state, boat, beach, (p) => NavalRules.canLandAlone(state, session.playerId, p));
      if (goals.isEmpty) goals = _offShore(state, boat, beach, (p) => state.map.getTile(p).isWalkable);
      _sail(session, boat, goals);
      _putAshore(session, id, beach);
    }
    if (_passengers(session, id).isNotEmpty) _attackInReach(session, id);
  }

  /// The water tiles beside those tiles of [beach] that are [wanted].
  Set<Position> _offShore(GameState state, Unit boat, Area beach, bool Function(Position) wanted) => {
        for (var y = beach.top; y <= beach.bottom; y++)
          for (var x = beach.left; x <= beach.right; x++)
            if (state.map.isValidPosition(Position(x: x, y: y)) && wanted(Position(x: x, y: y)))
              for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
                if (_fits(state, boat, Position(x: x + dx, y: y + dy))) Position(x: x + dx, y: y + dy),
      };

  /// Sails [boat] as far as this turn reaches towards the one of [goals] with the shortest way over open water. Water
  /// that cannot be reached (a pond, a blockade) is passed over; where none can be, the boat comes as close as the water
  /// lets it, near enough to attack what bars the way.
  void _sail(AgentSession session, Unit boat, Set<Position> goals) {
    if (goals.isEmpty || goals.contains(boat.position)) return;
    final state = session.real;
    final held = _held(state, boat);
    int short(Position p) => goals.map(p.manhattanDistance).reduce(math.min);
    // One flood over the water from the boat, nearest first, until a goal is met.
    final seen = <Position>{boat.position};
    final queue = <Position>[boat.position];
    var closest = boat.position;
    var gap = short(closest);
    for (var i = 0; i < queue.length && i < _flood; i++) {
      final from = queue[i];
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final next = Position(x: from.x + dx, y: from.y + dy);
        if (seen.contains(next) || held.contains(next) || !_fits(state, boat, next)) continue;
        seen.add(next);
        queue.add(next);
        if (goals.contains(next) && _towards(session, boat, next)) return;
        final left = short(next);
        // (the first of equals in the order of the flood, the same in every run)
        if (left < gap) (closest, gap) = (next, left);
      }
    }
    if (closest != boat.position) _towards(session, boat, closest);
  }

  /// Moves [boat] as far along its way to [goal] as this turn reaches; false where there is no way.
  bool _towards(AgentSession session, Unit boat, Position goal) {
    final path = PathFinder.path(session.real, boat, goal);
    if (path == null) return false;
    for (var step = path.length - 1; step >= 0; step--) {
      if (session.move(boat.id, path[step])) break;
    }
    return true;
  }

  /// How many water tiles a boat looks over for its way to a beach.
  static const int _flood = 4000;

  List<String> _passengers(AgentSession session, String boatId) => session.real.cargo[boatId] ?? const [];

  void _putAshore(AgentSession session, String id, Area beach) {
    for (final passenger in [..._passengers(session, id)]) {
      final boat = _unit(session, id);
      final unit = _unit(session, passenger);
      if (boat == null || unit == null) return;
      final reach = unit.spec.dropRange;
      final at = boat.position;
      final shores = [
        for (var y = at.y - reach; y <= at.y + reach; y++)
          for (var x = at.x - reach; x <= at.x + reach; x++)
            if (beach.contains(Position(x: x, y: y)) &&
                at.manhattanDistance(Position(x: x, y: y)) >= 1 &&
                at.manhattanDistance(Position(x: x, y: y)) <= reach)
              Position(x: x, y: y),
      ]..sortSame((a, b) => _nearer(at, a, b));
      for (final shore in shores) {
        if (NavalRules.canLandAlone(session.real, session.playerId, shore) && session.disembark(passenger, shore)) break;
      }
    }
  }

  /// The order that applies to each unit of the side that has one.
  Map<String, Behaviour> _orders(AgentSession session) {
    final state = session.real;
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null) return const {};
    final all = ObjectiveLibrary.of(scenario!.id).orders;
    final side = scenario.factionOf[session.playerId];
    final view = ObjectiveView(state, progress, state.turn);
    final active = [for (final o in all) if (o.side == side && (o.when?.holds(view) ?? true)) o];
    if (active.isEmpty) return const {};
    final members = [
      for (final o in active) o.groups == null ? null : {for (final g in o.groups!) ...?progress.tags[g]},
    ];
    final result = <String, Behaviour>{};
    for (final u in state.units) {
      if (u.ownerID != session.playerId) continue;
      for (var i = 0; i < active.length; i++) {
        if (members[i] == null || members[i]!.contains(u.id)) {
          result[u.id] = active[i].behaviour;
          break;
        }
      }
    }
    return result;
  }

  /// The units that act, in the order of the state: the fighters and everybody with an order.
  List<String> _units(AgentSession session, Map<String, Behaviour> orders) => [
        for (final u in session.real.units)
          if (u.ownerID == session.playerId && (u.combatCapability != null || orders.containsKey(u.id))) u.id,
      ];

  /// How many targets, nearest first, a unit looks for a way to.
  static const int _tries = 4;

  void _march(AgentSession session, String id) {
    final unit = _unit(session, id);
    if (unit == null || !unit.canAct) return;
    final state = session.real;
    // Nobody marches after what it cannot hit: troops under a parked plane would stand there for good.
    final targets = _enemyPositions(state, session.playerId, hunter: unit).toList()
      ..sortSame((a, b) => _nearer(unit.position, a, b));
    var path = _wayToNearest(state, session.playerId, unit, targets);
    // All of the nearest lie out at sea: troops go for the nearest they can walk up to.
    if (path == null && !unit.isNaval) {
      path = _wayToNearest(state, session.playerId, unit, targets.where((t) => _byLand(state, t)));
    }
    if (path == null) {
      // All of the nearest lie inland: a ship makes for water it can shoot one of them from, however far down the list.
      if (unit.isNaval && unit.canMove) _sail(session, unit, _firingWater(state, unit, targets));
      return;
    }
    // As far along the way as this turn reaches.
    for (var i = path.length - 1; i >= 0; i--) {
      if (session.move(id, path[i])) return;
    }
  }

  /// The way towards the nearest of [targets] that can be reached; past a plugged ford the next one is taken.
  List<Position>? _wayToNearest(GameState state, String me, Unit unit, Iterable<Position> targets) {
    for (final goal in targets.take(_tries)) {
      var path = _wayTo(state, unit, goal);
      if (path == null) {
        final wall = AiView(state, me).findBreach(unit, goal);
        if (wall != null) path = _wayTo(state, unit, wall.position);
      }
      if (path != null) return path;
    }
    return null;
  }

  /// Whether troops can stand on [target] or right beside it.
  bool _byLand(GameState state, Position target) => [
        for (final (dx, dy) in const [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]) Position(x: target.x + dx, y: target.y + dy),
      ].any((p) => state.map.isValidPosition(p) && state.map.getTile(p).isWalkable);

  /// The water tiles from which [boat] reaches one of [targets] with its guns. Buildings it cannot damage do not count.
  Set<Position> _firingWater(GameState state, Unit boat, List<Position> targets) {
    final guns = boat.combatCapability!;
    final reach = guns.attackRange;
    final spared = {
      for (final b in state.buildings)
        if (b is! Wall && !CombatRules.fallsByDamage(b) && !boat.isSiege) b.position,
    }..removeAll([for (final u in state.units) u.position]);
    return {
      for (final t in targets)
        if (!spared.contains(t))
          for (var y = t.y - reach; y <= t.y + reach; y++)
            for (var x = t.x - reach; x <= t.x + reach; x++)
              if (guns.canAttackAt(Position(x: x, y: y), t) && _fits(state, boat, Position(x: x, y: y)))
                Position(x: x, y: y),
    };
  }

  /// Moves [id] as far as this turn reaches towards [area]: its tile nearest to [near] (to the unit when null) that has
  /// a way there.
  void _moveInto(AgentSession session, String id, Area area, {Position? near}) {
    final unit = _unit(session, id);
    if (unit == null || !unit.canMove) return;
    final state = session.real;
    final from = near ?? unit.position;
    final goals = [
      for (var y = area.top; y <= area.bottom; y++)
        for (var x = area.left; x <= area.right; x++)
          if (_fits(state, unit, Position(x: x, y: y))) Position(x: x, y: y),
    ]..sortSame((a, b) => _nearer(from, a, b));
    if (goals.contains(unit.position) && near == null) return;
    final held = _held(state, unit);
    List<Position>? path;
    for (final goal in goals.where((g) => !held.contains(g)).take(_tries)) {
      if (goal == unit.position) return;
      path = PathFinder.path(state, unit, goal);
      if (path != null) break;
    }
    // All of it is held: march up to it.
    if (path == null && goals.isNotEmpty && held.contains(goals.first)) path = _wayTo(state, unit, goals.first);
    if (path == null) return;
    final reachable = PathFinder.moveCosts(state, unit);
    for (var i = path.length - 1; i >= 0; i--) {
      if (reachable.containsKey(path[i]) && session.move(id, path[i])) return;
    }
  }

  /// The tiles [unit] cannot enter because an enemy stands or has built there.
  Set<Position> _held(GameState state, Unit unit) {
    bool enemy(String owner) => owner != unit.ownerID && DiplomacyRules.atWar(state, unit.ownerID, owner);
    return {
      for (final u in state.units)
        if (enemy(u.ownerID)) u.position,
      for (final b in state.buildings)
        if (enemy(b.ownerID) && (!unit.canCapture || b is Wall || CombatRules.fallsByDamage(b))) b.position,
    };
  }

  /// The first living unit of [group] of this side other than [id].
  Unit? _ward(AgentSession session, String group, String id) {
    for (final member in session.real.scenario!.objectives!.tags[group] ?? const <String>[]) {
      if (member == id) continue;
      final unit = _unit(session, member);
      if (unit != null && unit.ownerID == session.playerId) return unit;
    }
    return null;
  }
}

/// Whether [unit] could stand on [p] at all: water for a ship, open ground for everybody else.
bool _fits(GameState state, Unit unit, Position p) {
  if (!state.map.isValidPosition(p)) return false;
  final tile = state.map.getTile(p);
  return unit.isNaval ? tile.type == TileType.water : tile.isWalkable;
}

int _nearer(Position from, Position a, Position b) {
  final d = from.manhattanDistance(a).compareTo(from.manhattanDistance(b));
  if (d != 0) return d;
  return a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x);
}

/// The way onto [goal] or, when it cannot be entered (a wall, a city), to the nearest tile beside it.
List<Position>? _wayTo(GameState state, Unit unit, Position goal) {
  final direct = PathFinder.path(state, unit, goal);
  if (direct != null) return direct;
  List<Position>? best;
  for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
    final beside = Position(x: goal.x + dx, y: goal.y + dy);
    if (beside == unit.position) return const [];
    final way = PathFinder.path(state, unit, beside);
    if (way != null && (best == null || way.length < best.length)) best = way;
  }
  return best;
}

Set<String> _fighters(AgentSession session) => {
      for (final u in session.real.units)
        if (u.ownerID == session.playerId && u.combatCapability != null) u.id,
    };

Unit? _unit(AgentSession session, String id) {
  for (final u in session.real.units) {
    if (u.id == id) return u;
  }
  return null;
}

/// Where the enemies' units and buildings stand (walls are no target of their own); with a [hunter], only the units it
/// can hit.
Iterable<Position> _enemyPositions(GameState state, String me, {Unit? hunter}) sync* {
  bool enemy(String owner) => owner != me && DiplomacyRules.atWar(state, me, owner);
  for (final Building b in state.buildings) {
    if (b is! Wall && enemy(b.ownerID)) yield b.position;
  }
  for (final u in state.units) {
    if (enemy(u.ownerID) && !state.isEmbarked(u.id) && (hunter == null || CombatSystem.canHit(hunter, u))) yield u.position;
  }
}

/// Attacks an enemy unit or building (walls too) that is in reach; true if it did.
bool _attackInReach(AgentSession session, String id) {
  final unit = _unit(session, id);
  if (unit == null || !unit.canAct || unit.combatCapability == null) return false;
  final state = session.real;
  final targets = [
    ..._enemyPositions(state, session.playerId),
    for (final b in state.buildings)
      if (b is Wall && DiplomacyRules.atWar(state, session.playerId, b.ownerID)) b.position,
  ];
  for (final target in targets) {
    if (CombatRules.canAttack(state, unit, target) && session.attack(id, target)) return true;
  }
  return false;
}
