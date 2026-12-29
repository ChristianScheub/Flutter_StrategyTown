import 'package:game_core/ai_support.dart';

import '../actions/engagement.dart';
import '../actions/march.dart';
import '../dials/ai_profile.dart';
import '../perception/ai_view.dart';
import '../perception/unit_places.dart';
import '../session/ai_directive.dart';

/// Carries out the orders of a directed side, one unit after the other in the order of the state. The orders differ in
/// four things only (where a unit goes, where it may stand, what it strikes, what it does without a target), so there is
/// one table here and no class per order. Whom a unit strikes and from where is [Engagement], as for a free unit; how it
/// gets to a place is [March].
///
/// It judges the game as the side sees it (the session of a directed side leaves out only what stealth hides).
final class OrderExecutor {
  OrderExecutor(this.session, AiProfile profile)
      : _engagement = Engagement(session, profile, mayBreak: (_) => true);

  final PlayerSession session;

  /// An ordered unit takes every tower in reach: nothing is left to a comrade, who may be under an order too.
  final Engagement _engagement;

  static const March _march = March(look: _seen);
  static GameState _seen(PlayerSession session) => session.state;

  /// A side keeps one fighter up over each of its bases; the others wait parked until they are sent to storm.
  static const int standingPatrol = 1;

  /// Carries out [directive]. Units aboard a boat wait.
  void run(AiDirective directive) {
    final ids = [
      for (final u in session.state.units)
        if (u.ownerID == session.playerId && directive.orders.containsKey(u.id)) u.id,
    ];
    for (final id in ids) {
      if (session.state.isEmbarked(id)) continue;
      final order = directive.orders[id]!;
      final unit = _unit(id);
      if (unit == null) continue;
      if (unit.combatCapability == null) {
        _marchOnly(id, order);
      } else if (unit.isAir) {
        _fly(unit, strike: order is Assault);
      } else {
        _carryOut(id, order);
      }
    }
  }

  void _carryOut(String id, Behaviour order) {
    switch (order) {
      case Stand(:final holdFire):
        if (holdFire) return;
        final post = _unit(id)!.position;
        _strike(id, (p) => p == post);
      case Hold(:final area, :final leash):
        final allowed = Area(area.left - leash, area.top - leash, area.right + leash, area.bottom + leash);
        // On the way it strikes from where it stands, else from the area and its leash.
        final from = _unit(id)!.position;
        bool mayStand(Position p) => allowed.contains(p) || p == from;
        final struck = _strike(id, mayStand);
        final unit = _unit(id);
        if (unit == null || area.contains(unit.position)) return;
        _march.into(session, id, area);
        if (!struck) {
          final now = _unit(id);
          if (now != null) _strike(id, (p) => allowed.contains(p) || p == now.position);
        }
      case Assault():
        if (_strike(id, _anywhere)) return;
        _march.toEnemy(session, id);
        _strike(id, _anywhere);
      case Advance(:final area):
        if (_strike(id, _anywhere)) return;
        _march.into(session, id, area);
        _strike(id, _anywhere);
      case Flee(:final area):
        _march.into(session, id, area);
      case Protect(:final group, :final reach):
        final ward = OrderRules.wardOf(session.state, session.playerId, group, id);
        if (ward == null) return;
        final at = ward.position;
        final from = _unit(id)!.position;
        bool near(Position p) => p.manhattanDistance(at) <= reach;
        if (_strike(id, (p) => near(p) || p == from)) return;
        if (near(_unit(id)!.position)) return;
        _march.into(session, id, _around(at, reach), near: at);
        final now = _unit(id);
        if (now != null) _strike(id, (p) => near(p) || p == now.position);
      case Free():
        break; // not under an order: the computer player decides for it
    }
  }

  /// An unarmed unit (a cart) only marches: it never charges the enemy.
  void _marchOnly(String id, Behaviour order) {
    switch (order) {
      case Hold(:final area):
        _march.into(session, id, area);
      case Advance(:final area):
        _march.into(session, id, area);
      case Flee(:final area):
        _march.into(session, id, area);
      case Protect(:final group, :final reach):
        final ward = OrderRules.wardOf(session.state, session.playerId, group, id);
        final unit = _unit(id);
        if (ward == null || unit == null || unit.position.manhattanDistance(ward.position) <= reach) return;
        _march.into(session, id, _around(ward.position, reach), near: ward.position);
      case Stand() || Assault() || Free():
        break;
    }
  }

  static bool _anywhere(Position p) => true;

  static Area _around(Position at, int reach) => Area(at.x - reach, at.y - reach, at.x + reach, at.y + reach);

  /// Strikes the best target [id] can hit from a tile it [mayStand] on; true if it attacked.
  bool _strike(String id, bool Function(Position) mayStand) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct || unit.combatCapability == null) return false;
    final view = _view;
    return _engagement.strike(unit, view.enemyUnits, view.enemyBuildings, mayStand: mayStand) == Struck.hit;
  }

  /// An aircraft does not move: it takes an order from its base. Under `Assault` it strikes what it sees in its radius;
  /// else a fighter patrols over its base. A badly damaged one rests to be repaired.
  void _fly(Unit unit, {required bool strike}) {
    if (!unit.canAct || !AirBases.hasBaseAt(session.state, session.playerId, unit.position)) return;
    if (unit.currentHealth < unit.maxHealth / 2) return;
    if (strike && _strikeByAir(unit)) return;
    if (AirApproach.intercepts(unit) && _patrolsAt(unit.position) < standingPatrol) {
      session.issue(AirPatrol(session.playerId, [unit.id], unit.position));
    }
  }

  int _patrolsAt(Position base) =>
      session.state.patrols.where((p) => p.ownerId == session.playerId && p.centre == base).length;

  /// Attacks the nearest enemy in sight that the flight of [unit] gets to.
  bool _strikeByAir(Unit unit) {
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

  AiView? _kept;

  /// The game as the side sees it now; the same one until a command changes it.
  AiView get _view {
    final state = session.state;
    final kept = _kept;
    if (kept != null && identical(kept.state, state)) return kept;
    return _kept = AiView(state, session.playerId);
  }

  Unit? _unit(String id) => UnitPlaces.find(session.state.units, id);
}
