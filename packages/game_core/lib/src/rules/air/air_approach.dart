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

    /// Whether [defender], at peace, fires at [flyer] over its own closed land (a detected stealth aircraft).
    bool overOwnLand(String defender, Unit flyer, bool Function(Position) reaches) {
      if (flyer.spec.stealth == null || defender == flyerOwner) return false;
      final land = Territory.of(s);
      if (!TerritoryRules.isClosed(s, flyerOwner, defender)) return false;
      return path.any((p) => land.ownerAt(p) == defender && reaches(p) && AirDefence.sees(s, defender, flyer, p));
    }

    void hit(Unit target, int damage, String shooterId, String shooterOwner, String shooterType, Position at,
        {bool byTower = true}) {
      s = CombatSystem.damageUnit(s, target, damage, shooterOwner, isTower: byTower);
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
      var peaceful = false;
      for (final flyer in alive()) {
        if (!war) {
          if (!overOwnLand(e.ownerId, flyer, e.reaches)) continue;
          peaceful = true;
        }
        final i = entry(e.ownerId, e.reaches, flyer);
        if (i >= 0 && (first == null || i < first)) first = i;
      }
      if (first != null) entered.add((first, e, peaceful));
    }
    entered.sortSame((a, b) {
      if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
      if (a.$2.attack != b.$2.attack) return b.$2.attack.compareTo(a.$2.attack);
      return a.$2.id.compareTo(b.$2.id);
    });
    for (final (_, e, peaceful) in entered) {
      final already = <String>{};
      for (var shot = 0; shot < e.shots; shot++) {
        final reachable = [for (final f in alive()) if (entry(e.ownerId, e.reaches, f) >= 0) f];
        if (reachable.isEmpty) break;
        var target = reachable.where((f) => !already.contains(f.id)).firstOrNull;
        if (target == null) {
          already.clear();
          target = reachable.first;
        }
        already.add(target.id);
        shotsUsed[e.id] = (shotsUsed[e.id] ?? 0) + 1;
        if (peaceful) incidents.add((flyerOwner, e.ownerId));
        hit(target, e.damage(s, target), e.id, e.ownerId, e.type, path[entry(e.ownerId, e.reaches, target)]);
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
      hit(target, CombatSystem.attackDamage(s, fighter, target), fighter.id, fighter.ownerID, fighter.type.name,
          path[entry(fighter.ownerID, reaches, target)], byTower: false);
    }

    // Each surviving escort hits one interceptor once.
    for (final escort in alive().where((f) => escortIds.contains(f.id))) {
      final target = fought
          .map((id) => GameState.unitById(s.units, id))
          .whereType<Unit>()
          .firstOrNull;
      if (target == null) break;
      fought.remove(target.id);
      final centre = AirPatrols.of(state, target)!.centre;
      hit(target, CombatSystem.attackDamage(s, escort, target), escort.id, escort.ownerID, escort.type.name, centre,
          byTower: false);
    }

    s = s.copyWith(shotsUsed: shotsUsed);
    for (final (actor, victim) in incidents) {
      s = DiplomacyRules.recordCovertIntrusion(s, actor, victim);
    }
    return (s, AirReport(path: path, hits: hits, shotDown: shotDown.intersection(flyerIds.toSet())));
  }
}
