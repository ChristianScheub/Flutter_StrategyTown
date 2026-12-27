import '../../models/combat/combat_role.dart';
import '../../models/combat/combat_system.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/same_sort.dart';
import '../../models/units/air_order.dart';
import '../../models/units/unit.dart';
import '../territory.dart';
import '../territory_rules.dart';
import '../diplomacy_rules.dart';
import 'air_defence.dart';
import 'air_patrols.dart';
import 'air_report.dart';

/// What happens to aircraft on their way: the air defence they pass fires, patrolling fighters intercept, escorts hit
/// back (concept "Air force with home bases", 6.2). All of it is worked out at once, inside the order.
class AirApproach {
  AirApproach._();

  /// The tiles around the centre of its patrol a fighter intercepts in.
  static const int interceptRadius = 3;

  /// Whether a patrolling [unit] intercepts: fighters do.
  static bool intercepts(Unit unit) => unit.spec.role == CombatRole.fighter && unit.spec.airOrders.contains(AirOrder.patrol);

  /// [state] with an incident for every player over whose closed land [flyer] is found on [path]: a stealth aircraft may
  /// fly there (D-37), but one that is found is an intrusion (P-16). One incident per pair and window; nobody is expelled.
  static GameState overflown(GameState state, Unit flyer, List<Position> path) {
    if (flyer.spec.stealth == null) return state;
    final closed = TerritoryRules.closedLand(state, flyer.ownerID);
    if (closed.isEmpty) return state;
    final land = Territory.of(state);
    var s = state;
    for (final p in path) {
      if (!closed.closedAt(p.x, p.y)) continue;
      final owner = land.ownerAt(p);
      if (owner == null || !AirDefence.sees(state, owner, flyer, p)) continue;
      s = DiplomacyRules.recordCovertIntrusion(s, flyer.ownerID, owner);
    }
    return s;
  }

  /// Flies [flyerIds] (escorts first) along [path] from [from]-th tile on. Returns the state after the fire and the hits.
  static (GameState, AirReport) fly(GameState state, List<String> flyerIds, List<Position> path,
      {Set<String> escortIds = const {}}) {
    var s = state;
    final hits = <AirHit>[];
    final shotDown = <String>{};
    final shotsUsed = Map<String, int>.of(state.shotsUsed);
    final incidents = <(String, String)>{};
    if (flyerIds.isEmpty) return (s, AirReport(path: path));
    final flyerOwner = GameState.unitById(s.units, flyerIds.first)!.ownerID;

    /// The flyers still in the air: escorts first, then the one with the most health.
    List<Unit> alive() {
      final out = [
        for (final id in flyerIds)
          if (GameState.unitById(s.units, id) case final u?) u,
      ];
      out.sortSame((a, b) {
        final escort = (escortIds.contains(b.id) ? 1 : 0) - (escortIds.contains(a.id) ? 1 : 0);
        if (escort != 0) return escort;
        final health = b.currentHealth.compareTo(a.currentHealth);
        return health != 0 ? health : a.id.compareTo(b.id);
      });
      return out;
    }

    /// The first tile of the path where [defender] can fire at [flyer] with a reach of [reaches], or -1.
    int entry(String defender, bool Function(Position) reaches, Unit flyer) {
      for (var i = 0; i < path.length; i++) {
        if (reaches(path[i]) && AirDefence.sees(s, defender, flyer, path[i])) return i;
      }
      return -1;
    }

    /// Where [defender], at peace, may fire: at a detected stealth aircraft over the defender's own closed land.
    int peaceEntry(String defender, bool Function(Position) reaches, Unit flyer) {
      if (flyer.spec.stealth == null || defender == flyerOwner) return -1;
      if (!TerritoryRules.isClosed(s, flyerOwner, defender)) return -1;
      final land = Territory.of(s);
      return entry(defender, (p) => land.ownerAt(p) == defender && reaches(p), flyer);
    }

    void hit(Unit target, int damage, String shooterId, String shooterOwner, String shooterType, Position at,
        {bool byTower = true}) {
      // The unit as the list has it: its position stays that of its base.
      s = CombatSystem.damageUnit(s, GameState.unitById(s.units, target.id)!, damage, shooterOwner, isTower: byTower);
      final killed = GameState.unitById(s.units, target.id) == null;
      if (killed) shotDown.add(target.id);
      hits.add(AirHit(
          shooterId: shooterId,
          shooterOwner: shooterOwner,
          shooterType: shooterType,
          targetId: target.id,
          targetOwner: target.ownerID,
          targetType: target.type,
          at: at,
          damage: damage,
          killed: killed));
    }

    // Emplacements, in the order the path enters their reach.
    final entered = <(int, AirEmplacement, bool)>[];
    for (final e in AirDefence.ready(s)) {
      final war = AirDefence.hostile(s, e.ownerId, flyerOwner);
      int? first;
      for (final flyer in alive()) {
        final i = war ? entry(e.ownerId, e.reaches, flyer) : peaceEntry(e.ownerId, e.reaches, flyer);
        if (i >= 0 && (first == null || i < first)) first = i;
      }
      if (first != null) entered.add((first, e, !war));
    }
    entered.sortSame((a, b) {
      if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
      if (a.$2.attack != b.$2.attack) return b.$2.attack.compareTo(a.$2.attack);
      return a.$2.id.compareTo(b.$2.id);
    });
    for (final (_, e, peaceful) in entered) {
      final already = <String>{};
      int at(Unit f) => peaceful ? peaceEntry(e.ownerId, e.reaches, f) : entry(e.ownerId, e.reaches, f);
      for (var shot = 0; shot < e.shots; shot++) {
        final reachable = [for (final f in alive()) if (at(f) >= 0) f];
        if (reachable.isEmpty) break;
        var target = reachable.where((f) => !already.contains(f.id)).firstOrNull;
        if (target == null) {
          already.clear();
          target = reachable.first;
        }
        already.add(target.id);
        shotsUsed[e.id] = (shotsUsed[e.id] ?? 0) + 1;
        if (peaceful) incidents.add((flyerOwner, e.ownerId));
        final where = path[at(target)];
        // (worked out where it is met, not where its base is)
        hit(target, e.damage(s, target.copyWith(position: where), true), e.id, e.ownerId, e.type, where);
      }
    }

    // Patrolling fighters, each once per round.
    final met = <(int, Unit, Position)>[];
    for (final patrol in state.patrols) {
      final fighter = GameState.unitById(s.units, patrol.unitId);
      if (fighter == null || !intercepts(fighter) || (shotsUsed[fighter.id] ?? 0) > 0) continue;
      if (!AirDefence.hostile(s, fighter.ownerID, flyerOwner)) continue;
      bool reaches(Position p) => patrol.centre.manhattanDistance(p) <= interceptRadius;
      int? first;
      for (final flyer in alive()) {
        final i = entry(fighter.ownerID, reaches, flyer);
        if (i >= 0 && (first == null || i < first)) first = i;
      }
      if (first != null) met.add((first, fighter, patrol.centre));
    }
    met.sortSame((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.id.compareTo(b.$2.id));
    final fought = <String>[];
    for (final (_, fighter, centre) in met) {
      bool reaches(Position p) => centre.manhattanDistance(p) <= interceptRadius;
      final target = alive().where((f) => entry(fighter.ownerID, reaches, f) >= 0).firstOrNull;
      if (target == null) continue;
      shotsUsed[fighter.id] = 1;
      fought.add(fighter.id);
      final where = path[entry(fighter.ownerID, reaches, target)];
      hit(target, CombatSystem.attackDamage(s, fighter, target.copyWith(position: where), airborne: true), fighter.id, fighter.ownerID,
          fighter.type.name, where, byTower: false);
    }

    // Each surviving escort hits one interceptor once: each another one while there are enough.
    final struck = <String, int>{};
    for (final escort in alive().where((f) => escortIds.contains(f.id))) {
      final left = [
        for (final id in fought)
          if (GameState.unitById(s.units, id) case final u?) u,
      ];
      if (left.isEmpty) break;
      // The one hit least so far, the first of those.
      var target = left.first;
      for (final other in left) {
        if ((struck[other.id] ?? 0) < (struck[target.id] ?? 0)) target = other;
      }
      struck[target.id] = (struck[target.id] ?? 0) + 1;
      final centre = AirPatrols.of(state, target)!.centre;
      hit(target, CombatSystem.attackDamage(s, escort, target.copyWith(position: centre), airborne: true), escort.id, escort.ownerID,
          escort.type.name, centre, byTower: false);
    }

    s = s.copyWith(shotsUsed: shotsUsed);
    for (final (actor, victim) in incidents) {
      s = DiplomacyRules.recordCovertIntrusion(s, actor, victim);
    }
    // Detected over closed land, whether or not anything there could fire (D-37).
    for (final id in flyerIds) {
      final flyer = GameState.unitById(state.units, id);
      if (flyer == null) continue;
      // One that was shot down got no farther than where it fell.
      var end = path.length;
      if (shotDown.contains(id)) {
        final fell = path.indexOf(hits.lastWhere((h) => h.targetId == id && h.killed).at);
        if (fell >= 0) end = fell + 1;
      }
      s = overflown(s, flyer, path.sublist(0, end));
    }
    return (s, AirReport(path: path, hits: hits, shotDown: shotDown.intersection(flyerIds.toSet())));
  }
}
