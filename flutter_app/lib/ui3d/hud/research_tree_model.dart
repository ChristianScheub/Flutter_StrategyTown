import 'package:game_core/game_core.dart';

import '../../services/autopilot/research_planner.dart';
import '../../services/autopilot/research_settings.dart';

/// What the phone research screen (the tree that only scrolls down) shows,
/// worked out from the game state: the list of an era as a tree, why a
/// technology cannot be started, and the way to a goal. Nothing here changes
/// the game, and the way to a goal is the autopilot's own
/// ([ResearchPlanner.neededFor]).

/// One card of the list of an era. [level] is how far it is indented (0 to 2):
/// indented means "builds on the card above".
class ResearchNode {
  final Technology tech;
  final int level;

  /// The requirement it hangs under (null: none still open in this list).
  final String? parent;

  /// The other requirements, said in words ("also needs X").
  final List<String> also;

  const ResearchNode(this.tech, this.level, this.parent, this.also);
}

/// Why a technology that could be researched cannot be started right now.
enum ResearchBlock { none, mission, noLibrary, noUniversity, busy, resources }

/// The deepest indentation of the list.
const int maxResearchLevel = 2;

abstract final class ResearchTree {
  static List<Technology> techsOf(int era) => [
    for (final t in TechTree.standard.technologies)
      if (t.era == era) t,
  ];

  /// Whether [me] has neither a library nor a university: research needs both, so the texts then name both.
  static bool lacksBoth(GameState state, String me) =>
      !ResearchRules.hasLibrary(state, me) && !state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.university);

  /// Whether [t] needs the whole of its era (the last technologies of the tree).
  static bool needsWholeEra(Technology t) => t.chapterCostShare > 0 && t.requires.length > 1;

  /// The [techs] (of one era) that are not researched, as a tree in the order
  /// of the list: each under one of the requirements that is still open and in
  /// [techs] (the last of them in the tree).
  static List<ResearchNode> forest(List<Technology> techs, Set<String> completed) {
    final order = TechTree.standard.technologies;
    final open = [
      for (final t in techs)
        if (!completed.contains(t.id)) t,
    ];
    final ids = {for (final t in open) t.id};
    final parent = <String, String?>{};
    for (final t in open) {
      String? under;
      var at = -1;
      if (!needsWholeEra(t)) {
        for (final r in t.requires) {
          if (!ids.contains(r)) continue;
          final i = order.indexWhere((o) => o.id == r);
          if (i > at) (under, at) = (r, i);
        }
      }
      parent[t.id] = under;
    }
    final children = <String?, List<Technology>>{};
    for (final t in open) {
      (children[parent[t.id]] ??= []).add(t);
    }
    final out = <ResearchNode>[];
    void walk(Technology t, int level, int parentLevel) {
      out.add(
        ResearchNode(t, level, parent[t.id], [
          if (!needsWholeEra(t))
            for (final r in t.requires)
              // Where the indentation is at its limit, the line cannot show the parent: it is said too.
              if (r != parent[t.id] || level == parentLevel) r,
        ]),
      );
      for (final c in children[t.id] ?? const <Technology>[]) {
        walk(c, level < maxResearchLevel ? level + 1 : maxResearchLevel, level);
      }
    }

    for (final t in children[null] ?? const <Technology>[]) {
      walk(t, 0, -1);
    }
    return out;
  }

  /// Why [t], whose requirements are met, cannot be started now.
  static ResearchBlock blockOf(GameState state, String me, Technology t) {
    if (ObjectiveLibrary.locksOf(state, me)?.techs.contains(t.id) ?? false) return ResearchBlock.mission;
    if (!ResearchRules.hasLibrary(state, me)) return ResearchBlock.noLibrary;
    if (ResearchPlanner.freeUniversities(state, me).isEmpty) {
      return state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.university)
          ? ResearchBlock.busy
          : ResearchBlock.noUniversity;
    }
    if (!state.getPlayerResources(me).hasEnoughMultiple(t.cost)) return ResearchBlock.resources;
    return ResearchBlock.none;
  }

  /// What is still missing to pay [t], per resource.
  static Map<ResourceType, int> shortOf(GameState state, String me, Technology t) {
    final have = state.getPlayerResources(me);
    return {
      for (final e in t.cost.entries)
        if (have.getAmount(e.key) < e.value) e.key: e.value - have.getAmount(e.key),
    };
  }

  /// The universities of [me], in the order they are numbered in.
  static List<Building> universities(GameState state, String me) => [
    for (final b in state.buildings)
      if (b.ownerID == me && b.type == BuildingType.university) b,
  ];

  /// The rounds until the next university is free (null: one is free, or there
  /// is none).
  static int? nextFreeIn(GameState state, String me) {
    final unis = universities(state, me);
    if (unis.isEmpty) return null;
    final r = state.researchOf(me);
    final left = [for (final u in unis) ?(r.active[u.id]?.turnsLeft ?? r.masteryActive[u.id]?.turnsLeft)];
    if (left.isEmpty) return null;
    return left.reduce((a, b) => a < b ? a : b);
  }

  /// The technology the research autopilot goes to (null: no technology goal,
  /// or it is reached).
  static Technology? goalOf(GameState state, String me, ResearchSettings s) {
    if (s.goal != ResearchGoal.tech || s.techId == null) return null;
    final t = TechTree.standard.byId(s.techId!);
    if (t == null || state.researchOf(me).completed.contains(t.id)) return null;
    // A goal the mission closes (also one kept from an earlier game) is none.
    if (ResearchRules.closedByMission(state, me, t)) return null;
    return t;
  }

  /// The way to [target]: every technology still to be finished for it, the
  /// running ones included, in an order in which each follows what it needs.
  static List<Technology> wayTo(GameState state, String me, String target, ResearchPreference preference) {
    final needed = ResearchPlanner.neededFor(state, me, target, preference);
    needed.addAll(_runningOnWay(state, me, target, needed));
    final tree = TechTree.standard;
    final out = <Technology>[];
    final placed = <String>{};
    void place(Technology t) {
      if (!placed.add(t.id)) return;
      for (final q in t.requires) {
        if (needed.contains(q)) place(tree.byId(q)!);
      }
      out.add(t);
    }

    for (var era = 1; era <= tree.maxEra; era++) {
      // The key technology of an era leads its part.
      final keyId = TechTree.eraKeys[era];
      if (keyId != null && needed.contains(keyId)) place(tree.byId(keyId)!);
      for (final t in tree.technologies) {
        if (t.era == era && needed.contains(t.id)) place(t);
      }
    }
    return out;
  }

  /// The running researches that are part of the way. The planner counts them as done already and so does not name them:
  /// those the target, a key of a closed era or a named step needs, and those that count towards opening a closed era.
  static Iterable<String> _runningOnWay(GameState state, String me, String target, Set<String> needed) {
    final tree = TechTree.standard;
    final running = {for (final a in state.researchOf(me).active.values) a.techId};
    if (running.isEmpty) return const [];
    final goal = tree.byId(target)!;
    final closed = {
      for (var era = 1; era < goal.era; era++)
        if (!ResearchRules.eraUnlocked(state, me, era + 1)) era,
    };
    final seen = <String>{};
    void walk(String id) {
      if (!seen.add(id)) return;
      for (final q in tree.byId(id)?.requires ?? const <String>[]) {
        walk(q);
      }
    }

    walk(target);
    needed.forEach(walk);
    for (final era in closed) {
      final key = TechTree.eraKeys[era];
      if (key != null) walk(key);
    }
    final completed = state.researchOf(me).completed;
    final out = {
      for (final id in running)
        if (seen.contains(id)) id,
    };
    for (final era in closed) {
      final ofEra = [
        for (final t in tree.technologies)
          if (t.era == era) t.id,
      ];
      // As many of the others as the share that opens the next era still lacks.
      final lacking =
          (ofEra.length * TechTree.eraProgress).ceil() -
          ofEra.where((id) => completed.contains(id) || needed.contains(id) || out.contains(id)).length;
      if (lacking > 0) out.addAll(ofEra.where((id) => running.contains(id) && !out.contains(id)).take(lacking));
    }
    return out;
  }

  /// The step the autopilot takes next towards [target] (null: nothing can be
  /// started). Without a library or a free university it is the first step of
  /// the way whose requirements are met.
  static Technology? nextStep(GameState state, String me, String target, ResearchPreference preference) {
    final settings = ResearchSettings(goal: ResearchGoal.tech, techId: target, preference: preference);
    final pick = ResearchPlanner.ranked(state, me, settings).firstOrNull?.tech;
    if (pick != null) return pick;
    final r = state.researchOf(me);
    final running = {for (final a in r.active.values) a.techId};
    for (final t in wayTo(state, me, target, preference)) {
      if (running.contains(t.id)) continue;
      if (t.requires.every(r.completed.contains) && ResearchRules.eraUnlocked(state, me, t.era)) return t;
    }
    return null;
  }
}
