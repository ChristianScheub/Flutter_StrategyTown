import 'package:game_core/ai_support.dart';

import '../actions/march.dart';
import '../session/ai_directive.dart';
import '../session/player_agent.dart';

/// The one place that turns a seat role of a mission into its behaviour. Scripted agents keep no memory, so a loaded
/// game plays on exactly as it would have.
PlayerAgent scriptedAgentFor(SeatRole role) => ScriptedAgent(role);

/// A computer side of a mission: each unit follows the first order of the mission that applies to it (see [Order]),
/// else the role of the side.
final class ScriptedAgent implements PlayerAgent {
  const ScriptedAgent(this.role);

  final SeatRole role;

  /// A side of the script judges the real state.
  static const March _march = March(look: _real);
  static GameState _real(PlayerSession session) => session.real;

  @override
  void playTurn(PlayerSession session, AiDirective directive) {
    // The orders are read once, so the units of a side do not change their minds in the middle of its turn.
    final orders = OrderRules.of(session.real, session.playerId);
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

  /// (The executor of the orders flies the same way; this copy goes with the script AI, pull request 8.)
  ///
  /// An aircraft does not move: it takes an order from its base. It strikes where it is sent to storm and can see
  /// something in its radius; else a fighter patrols over its base. A badly damaged one rests to be repaired.
  void _fly(PlayerSession session, Unit unit, {required bool strike}) {
    if (!unit.canAct || !AirBases.hasBaseAt(session.real, session.playerId, unit.position)) return;
    if (unit.currentHealth < unit.maxHealth / 2) return;
    if (strike && _strikeByAir(session, unit)) return;
    if (AirApproach.intercepts(unit) && _patrolsAt(session, unit.position) < _standingPatrol) {
      session.issue(AirPatrol(session.playerId, [unit.id], unit.position));
    }
  }

  /// A side keeps one fighter up over each of its bases; the others wait parked until they are sent to storm.
  static const int _standingPatrol = 1;

  int _patrolsAt(PlayerSession session, Position base) =>
      session.real.patrols.where((p) => p.ownerId == session.playerId && p.centre == base).length;

  /// Attacks the nearest enemy in sight that the flight of [unit] gets to.
  bool _strikeByAir(PlayerSession session, Unit unit) {
    final state = session.state;
    final me = session.playerId;
    if (!unit.spec.airOrders.contains(AirOrder.attack)) return false;
    final radius = AirFlight.radiusOf(state, unit);
    final targets = [
      for (final p in enemyPositions(state, me, hunter: unit))
        if (unit.position.manhattanDistance(p) <= radius && AirMissions.sees(state, me, p)) p,
    ]..sortSame((a, b) => nearerTile(unit.position, a, b));
    for (final target in targets.toSet().take(March.tries)) {
      final (result, report) = AirMissions.attack(state, me, [unit.id], target);
      if (!result.ok || report!.shotDown.contains(unit.id)) continue;
      if (session.issue(AirAttack(me, [unit.id], target)).ok) return true;
    }
    return false;
  }

  void _byRole(PlayerSession session, String id) {
    if (role == SeatRole.guard) {
      _attackInReach(session, id);
    } else {
      _storm(session, id);
    }
  }

  /// What the `assault` role does, for fighters only: a cart with an order of its own never charges the enemy.
  void _storm(PlayerSession session, String id) {
    if (_unit(session, id)?.combatCapability == null) return;
    if (_attackInReach(session, id)) return;
    _march.toEnemy(session, id);
    _attackInReach(session, id);
  }

  void _byOrder(PlayerSession session, String id, Behaviour behaviour) {
    switch (behaviour) {
      case Assault():
        _storm(session, id);
      case Stand(:final holdFire):
        if (!holdFire) _attackInReach(session, id);
      case Free():
        _byRole(session, id);
      case Hold(:final area):
        if (_attackInReach(session, id)) return;
        final unit = _unit(session, id);
        if (unit == null || area.contains(unit.position)) return;
        _march.into(session, id, area);
        _attackInReach(session, id);
      case Advance(:final area):
        if (_attackInReach(session, id)) return;
        _march.into(session, id, area);
        _attackInReach(session, id);
      case Flee(:final area):
        _march.into(session, id, area);
      case Protect(:final group, :final reach):
        final ward = OrderRules.wardOf(session.real, session.playerId, group, id);
        if (ward == null) return _byRole(session, id);
        if (_attackInReach(session, id)) return;
        final at = ward.position;
        final unit = _unit(session, id);
        if (unit == null || unit.position.manhattanDistance(at) <= reach) return;
        _march.into(session, id, Area(at.x - reach, at.y - reach, at.x + reach, at.y + reach), near: at);
        _attackInReach(session, id);
    }
  }

  /// The units that act, in the order of the state: the fighters and everybody with an order.
  List<String> _units(PlayerSession session, Map<String, Behaviour> orders) => [
        for (final u in session.real.units)
          if (u.ownerID == session.playerId && (u.combatCapability != null || orders.containsKey(u.id))) u.id,
      ];
}

Set<String> _fighters(PlayerSession session) => {
      for (final u in session.real.units)
        if (u.ownerID == session.playerId && u.combatCapability != null) u.id,
    };

Unit? _unit(PlayerSession session, String id) {
  for (final u in session.real.units) {
    if (u.id == id) return u;
  }
  return null;
}

/// Attacks an enemy unit or building (walls too) that is in reach; true if it did.
bool _attackInReach(PlayerSession session, String id) {
  final unit = _unit(session, id);
  if (unit == null || !unit.canAct || unit.combatCapability == null) return false;
  final state = session.real;
  final targets = [
    ...enemyPositions(state, session.playerId),
    for (final b in state.buildings)
      if (b is Wall && DiplomacyRules.atWar(state, session.playerId, b.ownerID)) b.position,
  ];
  for (final target in targets) {
    if (CombatRules.canAttack(state, unit, target) && session.attack(id, target)) return true;
  }
  return false;
}
