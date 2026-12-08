import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/research/player_research.dart';
import '../models/research/technology.dart';
import 'action_result.dart';
import 'rule_helpers.dart';

/// Research: a library stores the knowledge, a university does the work (one
/// research at a time per university). Without a library everything that was
/// researched is forgotten.
class ResearchRules {
  ResearchRules._();

  static bool hasLibrary(GameState state, String playerId) => state.buildings
      .any((b) => b.ownerID == playerId && b.type == BuildingType.library);

  /// Whether [playerId] may build [type] (some buildings need a technology).
  static bool canBuild(GameState state, String playerId, BuildingType type,
      {TechTree tree = TechTree.standard}) {
    final needed = buildingRequiresTech[type];
    return needed == null || state.researchOf(playerId).completed.contains(needed);
  }

  /// Output multiplier for farms (food), lumber camps (wood) or mines
  /// (minerals): technologies add their bonus, and each bonus building
  /// (mill, sawmill, mason's lodge; up to three) adds 15%.
  static double yieldMultiplier(GameState state, String playerId, YieldKind kind,
      {TechTree tree = TechTree.standard}) {
    var m = 1.0;
    for (final id in state.researchOf(playerId).completed) {
      m += tree.byId(id)?.yieldBonus[kind] ?? 0;
    }
    final building = switch (kind) {
      YieldKind.food => BuildingType.mill,
      YieldKind.wood => BuildingType.sawmill,
      YieldKind.minerals => BuildingType.masonsLodge,
    };
    final count = state.buildings.where((b) => b.ownerID == playerId && b.type == building).length;
    return m + 0.15 * (count > 3 ? 3 : count);
  }

  /// Share of maximum health that [playerId]'s units recover per round.
  static double healFraction(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    var best = 0.2;
    for (final id in state.researchOf(playerId).completed) {
      final f = tree.byId(id)?.healFraction;
      if (f != null && f > best) best = f;
    }
    return best;
  }

  /// Rounds a research of [tech] takes for [playerId] (research technologies
  /// shorten it, but never below 2 rounds, or the technology's own length if
  /// that is shorter).
  static int turnsFor(GameState state, String playerId, Technology tech,
      {TechTree tree = TechTree.standard}) {
    var saved = 0;
    for (final id in state.researchOf(playerId).completed) {
      saved += tree.byId(id)?.researchTurnsSaved ?? 0;
    }
    final floor = tech.turns < 2 ? tech.turns : 2;
    final turns = tech.turns - saved;
    return turns < floor ? floor : turns;
  }

  /// Technologies [playerId] could start right now (known, not researched, not
  /// running, prerequisites done).
  static List<Technology> available(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    final running = r.active.values.map((a) => a.techId).toSet();
    return tree.technologies
        .where((t) =>
            t.implemented &&
            !r.completed.contains(t.id) &&
            !running.contains(t.id) &&
            t.requires.every(r.completed.contains))
        .toList();
  }

  static ActionResult startResearch(
      GameState state, String playerId, String universityId, String techId,
      {TechTree tree = TechTree.standard}) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, universityId);
    if (building == null) return ActionResult.fail(state, err!);
    if (building.type != BuildingType.university) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    if (!hasLibrary(state, playerId)) return ActionResult.fail(state, ActionError.noLibrary);

    final tech = tree.byId(techId);
    if (tech == null) return ActionResult.fail(state, ActionError.unknownTechnology);
    if (!tech.implemented) return ActionResult.fail(state, ActionError.notAvailableYet);

    final r = state.researchOf(playerId);
    if (r.active.containsKey(universityId)) {
      return ActionResult.fail(state, ActionError.universityBusy);
    }
    if (r.completed.contains(techId) || r.active.values.any((a) => a.techId == techId)) {
      return ActionResult.fail(state, ActionError.alreadyResearched);
    }
    if (!tech.requires.every(r.completed.contains)) {
      return ActionResult.fail(state, ActionError.missingPrerequisite);
    }
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnoughMultiple(tech.cost)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }

    final paid = state.updatePlayerResources(playerId, resources.subtractMultiple(tech.cost));
    final next = r.copyWith(active: {...r.active, universityId: ActiveResearch(techId, turnsFor(state, playerId, tech, tree: tree))});
    return ActionResult.ok(paid.copyWith(research: {...paid.research, playerId: next}));
  }

  /// End of a round: forget everything without a library, otherwise let every
  /// running research move on and finish what is done.
  static GameState advance(GameState state, {TechTree tree = TechTree.standard}) {
    if (state.research.isEmpty) return state;
    final out = <String, PlayerResearch>{};
    for (final e in state.research.entries) {
      final playerId = e.key;
      var r = e.value;
      if (!hasLibrary(state, playerId)) {
        r = PlayerResearch.none;
      } else {
        final universities = state.buildings
            .where((b) => b.ownerID == playerId && b.type == BuildingType.university)
            .map((b) => b.id)
            .toSet();
        final completed = {...r.completed};
        final active = <String, ActiveResearch>{};
        for (final a in r.active.entries) {
          if (!universities.contains(a.key)) continue; // university lost: work lost
          final ticked = a.value.ticked();
          if (ticked.turnsLeft <= 0) {
            completed.add(ticked.techId);
          } else {
            active[a.key] = ticked;
          }
        }
        r = PlayerResearch(completed: completed, active: active);
      }
      if (!r.isEmpty) out[playerId] = r;
    }
    return state.copyWith(research: out);
  }
}
