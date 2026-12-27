import '../../commands/game_command.dart';
import '../../models/research/technology.dart';
import '../../rules/espionage_rules.dart';
import '../../rules/research_rules.dart';
import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../models/units/stealth.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/fog_of_war.dart';
import '../../rules/path_finder.dart';
import '../../rules/stealth_rules.dart';
import '../../rules/territory_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'unit_places.dart';
import '../../models/same_sort.dart';

/// The covert crossing of the computer player (arsenal concept 6.5, stage 2 in a minimal form): its **only distinct verb is the covert move**,
/// and only at `advanced` (`ArsenalSkill.crossesCovertly`). In the attack phase against a neighbour it moves its stealth units (the
/// submarines of stage 2) next to the cities of the target before the declaration of war, so that the first strike comes from concealment (the
/// stealth strike, 6.2.2 rule 9); and it walks a covert unit that stands on closed land and is exposed back out over the open tiles between the
/// buildings, with the flag, because an ordinary move from closed land finds every neighbour closed (6.2.3 rule 9). The module is the **only** AI
/// code that sends `MoveUnit(covert: true)` and plans with `PathFinder.path(..., covert: true)`, and it sends a unit only when the attack phase
/// is on or no detector that the AI can see covers the way (`StealthRules.detectionRisk` on its own perception). Below `advanced` every module plans
/// a stealth unit as any ordinary unit, so Very easy, Easy and Medium never create an incident by themselves.
///
/// [note] keeps `AiMemory.stealthSeen`, which the fleet (a destroyer) and the research (`sonar`) read from `basic`. Nothing here draws a random number.
class CovertModule {
  final AgentSession s;
  final AiPlan plan;
  final AiMemory mem;

  CovertModule(this.s, this.plan, this.mem);

  /// How long a stealth unit that was seen keeps the wish for detectors, in rounds.
  static const int memoryRounds = 60;

  /// How many rounds ago a stealth unit was seen counts as recent.
  static bool recent(AiMemory mem, int turn) =>
      mem.stealthSeen > 0 && turn - mem.stealthSeen < memoryRounds;

  // ---- the hooks of the fleet and of the research ------------------------------------------------

  /// What the research wants of [techId] (a technology that the list of `ResearchModule` leaves to the end, so a score bonus would not move it):
  /// [wishNone], [wishPlanned] (a place after the army, where the sea opens up: `submarines` and the two technologies that it needs, for a level
  /// that crosses covertly) or [wishSighted] (a place among the first of the later ages: those three and `sonar` for a level from `basic`
  /// while it remembers a stealth unit that it has seen).
  static int researchWish(ArsenalSkill skill, bool seen, String techId) {
    const line = {'submarines', 'naval_mines', 'steel_hulls'};
    const detectors = {
      'sonar',
      'radar',
      'aesa_radar',
      'sonar_networks',
      'counter_intelligence',
    };
    if (skill.wantsDetectors &&
        seen &&
        (line.contains(techId) || detectors.contains(techId))) {
      return wishSighted;
    }
    if (skill.crossesCovertly && line.contains(techId)) return wishPlanned;
    return wishNone;
  }

  static const int wishNone = 0, wishPlanned = 1, wishSighted = 2;

  // ---- the turn -----------------------------------------------------------------------------------

  void run({bool combatOnly = false}) {
    note();
    if (plan.profile.arsenal.wantsDetectors) _coverCity(AiView(s.state, s.playerId));
    if (!plan.profile.arsenal.crossesCovertly) return;
    final v = AiView(s.state, s.playerId);
    if (!combatOnly && plan.profile.arsenal.spies) _spy(v);
    for (final u in v.myUnits.toList()) {
      if (u.type == UnitType.spy) continue;
      if (u.spec.stealth == null || !u.canAct || s.state.isEmbarked(u.id)) {
        continue;
      }
      final live = GameState.unitById(s.real.units, u.id);
      if (live == null || !live.canAct) continue;
      if (live.type == UnitType.specialForces && _sabotage(v, live)) continue;
      if (TerritoryRules.isClosedAt(s.real, s.playerId, live.position)) {
        if (StealthRules.isExposed(s.real, live) ||
            plan.phase != AiPhase.attack) {
          _leave(live);
        }
        continue;
      }
      if (plan.phase == AiPhase.attack && plan.targetOwner != null) {
        _approach(live);
      }
    }
  }

  // One mission at a time. Use only visible city locations and the same checks as the human panel.
  void _spy(AiView view) {
    final me = s.playerId;
    final spy = view.unitsOf(UnitType.spy).firstOrNull;
    if (spy == null && !ResearchRules.canTrain(s.state, me, UnitType.spy)) return;
    if (spy != null && (!spy.canAct || s.state.isEmbarked(spy.id))) return;
    final here = spy == null ? null : EspionageRules.targetOf(s.state, spy);
    final cities = s.state.buildings.where((b) => b.type == BuildingType.cityCenter && b.ownerID != me &&
        s.state.diplomacy.status(me, b.ownerID) != DiplomaticStatus.alliance);
    for (final city in [if (here != null) ...cities.where((c) => c.ownerID == here), ...cities.where((c) => c.ownerID != here)]) {
      final owner = city.ownerID;
      final known = s.state.researchOf(owner).completed;
      final tech = TechTree.standard.technologies.where((t) => known.contains(t.id) &&
          EspionageRules.problem(s.state, me, owner, t.id) == null).firstOrNull;
      if (tech == null) continue;
      if (spy == null) {
        for (final home in view.myCities) {
          if (s.train(home.id, UnitType.spy)) return;
        }
        return;
      }
      if (here != owner) {
        final reach = PathFinder.reachable(s.state, spy, spy.actionsLeft, covert: true);
        Position? best;
        var distance = spy.position.manhattanDistance(city.position);
        for (final e in reach.entries) {
          final d = e.key.manhattanDistance(city.position);
          if (d >= distance || d < EspionageRules.reach) continue;
          if (d == EspionageRules.reach && e.value >= spy.actionsLeft && distance > d + 1) continue;
          best = e.key;
          distance = d;
        }
        if (best == null || !s.move(spy.id, best, covert: true)) continue;
      }
      final live = UnitPlaces.find(s.state.units, spy.id);
      if (live != null && live.canAct && EspionageRules.targetOf(s.state, live) == owner) {
        s.issue(StealTechnology(me, spy.id, tech.id));
      }
      return;
    }
  }

  /// Remembers that a stealth unit of another player was seen: one that the perception holds (it is exposed or found), or a covert intrusion
  /// that this player suffered (it has a detector at work, and the intruder was found).
  void note() {
    final state = s.state;
    for (final u in StealthRules.stealthUnits(state.units)) {
      if (u.spec.stealth?.medium == StealthMedium.submerged && DiplomacyRules.atWar(state, s.playerId, u.ownerID)) {
        mem.submarineSeen = (u.position, state.turn);
        break;
      }
    }
    for (final u in StealthRules.stealthUnits(state.units)) {
      if (u.ownerID != s.playerId &&
          !Vision.sideOf(state, s.playerId).contains(u.ownerID)) {
        mem.stealthSeen = state.turn;
        return;
      }
    }
    for (final i in state.diplomacy.incidents) {
      if ((i.kind == IncidentKind.covertIntrusion || i.kind == IncidentKind.espionage) &&
          i.victim == s.playerId &&
          state.turn - i.turn < memoryRounds) {
        mem.stealthSeen = i.turn > mem.stealthSeen ? i.turn : mem.stealthSeen;
      }
    }
  }

  // CombatRules checks war, range and the actual target. Do not query
  // hidden buildings or declare a war solely to sabotage one.
  bool _sabotage(AiView view, Unit squad) {
    final targets =
        view.visibleEnemyBuildings
            .where(
              (building) =>
                  (building.type == BuildingType.defensiveTower ||
                      building.type == BuildingType.flakTower ||
                      building.type == BuildingType.dataCentre) &&
                  plan.mayTarget(s.state, s.playerId, building.position),
            )
            .toList()
          ..sortSame(
            (a, b) => a.position
                .manhattanDistance(squad.position)
                .compareTo(b.position.manhattanDistance(squad.position)),
          );
    for (final building in targets) {
      final live = GameState.unitById(s.real.units, squad.id);
      if (live == null || !live.canAct) return false;
      if (CombatRules.canAttack(s.real, live, building.position) &&
          s.attack(live.id, building.position)) {
        return true;
      }

      // Keep one action for the sabotage itself.  The attack tile is selected
      // from the actual covert reach, so a closer city cannot steal this turn
      // from a visible tower or data centre.
      final range = live.combatCapability?.attackRange ?? 0;
      if (range <= 0 || live.actionsLeft <= 1) continue;
      final reach = PathFinder.reachable(
        s.real,
        live,
        live.actionsLeft - 1,
        covert: true,
      );
      Position? best;
      var bestCost = 1 << 30;
      for (final entry in reach.entries) {
        if (entry.value >= bestCost || entry.key == live.position) continue;
        if (entry.key.manhattanDistance(building.position) > range) continue;
        final candidate = live.copyWith(
          position: entry.key,
          actionsLeft: live.actionsLeft - entry.value,
        );
        if (CombatRules.canAttack(s.real, candidate, building.position)) {
          best = entry.key;
          bestCost = entry.value;
        }
      }
      if (best == null || !s.move(live.id, best, covert: true)) continue;
      final after = GameState.unitById(s.real.units, live.id);
      if (after != null &&
          CombatRules.canAttack(s.real, after, building.position)) {
        return s.attack(after.id, building.position);
      }
      return true;
    }
    return false;
  }

  /// A covert unit on closed land walks out to the nearest tile that is not closed to it (the open tiles between the buildings).
  void _leave(Unit u) {
    if (u.isAir) return; // aircraft stand on their base and fly orders
    final reach = PathFinder.reachable(s.state, u, u.actionsLeft, covert: true);
    Position? best;
    var cost = 1 << 30;
    for (final entry in reach.entries) {
      final tile = entry.key;
      if (entry.value > cost || TerritoryRules.isClosedAt(s.state, s.playerId, tile)) continue;
      if (entry.value < cost || best == null || _before(tile, best)) {
        best = tile;
        cost = entry.value;
      }
    }
    if (best != null) s.move(u.id, best, covert: true);
  }

  /// Cover the city closest to a sighted enemy aircraft. Never move a detector into tower fire.
  void _coverCity(AiView view) {
    final aircraft = view.visibleEnemyUnits.where((u) => u.isAir).toList();
    if (aircraft.isEmpty || view.myCities.isEmpty) return;
    int threat(Building city) => aircraft.map((u) => city.position.manhattanDistance(u.position)).reduce((a,b) => a < b ? a : b);
    final city = view.myCities.reduce((a,b) => threat(a) <= threat(b) ? a : b);
    for (final radar in view.unitsOf(UnitType.mobileRadar)) {
      if (!radar.canAct || s.state.isEmbarked(radar.id)) continue;
      var distance = radar.position.manhattanDistance(city.position);
      if (distance <= 1) continue;
      Position? best;
      for (final tile in PathFinder.reachable(s.state, radar, radar.actionsLeft).keys) {
        final d = tile.manhattanDistance(city.position);
        if (d >= distance || view.underTowerFire(tile)) continue;
        distance = d;
        best = tile;
      }
      if (best != null) s.move(radar.id, best);
    }
  }

  /// The reachable tile (with the covert flag) nearest to a city of the target that is not a building tile of it, when the way is not covered
  /// by a detector that the AI can see, or the attack is on.
  void _approach(Unit u) {
    if (u.isAir) return;
    // The target may still be at peace (that is the point), so the cities come from a planning view: every player who is not allied counts.
    final cities = AiView(
      s.state,
      s.playerId,
      planning: true,
    ).citiesOf(plan.targetOwner!);
    if (cities.isEmpty) return;
    final reach = PathFinder.reachable(s.real, u, u.actionsLeft, covert: true);
    Position? best;
    var bestDistance = 1 << 30;
    for (final city in cities) {
      for (final e in reach.entries) {
        final d = e.key.manhattanDistance(city.position);
        if (d < bestDistance ||
            (d == bestDistance && best != null && _before(e.key, best))) {
          best = e.key;
          bestDistance = d;
        }
      }
    }
    if (best == null || best == u.position) return;
    final route = PathFinder.path(s.real, u, best, covert: true);
    if (route == null) return;
    // In the attack phase the unit goes whatever is seen; the risk is read for the record of the decision only.
    if (plan.phase != AiPhase.attack &&
        StealthRules.detectionRisk(s.state, u, route) > 0) {
      return;
    }
    s.move(u.id, best, covert: true);
  }

  static bool _before(Position a, Position b) =>
      a.x != b.x ? a.x < b.x : a.y < b.y;
}
