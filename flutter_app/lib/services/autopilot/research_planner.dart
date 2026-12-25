import 'package:game_core/game_core.dart';

import '../../ui3d/hud/era_view.dart';
import '../../ui3d/hud/mastery_panel.dart' show MasteryView;
import '../../ui3d/hud/era_gift.dart' show EraGiftDialog;
import 'research_settings.dart';
import 'savings.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/engine_labels.dart';

/// One technology the autopilot would start, and why.
class ResearchPick {
  final Technology tech;
  final String reason;
  const ResearchPick(this.tech, this.reason);
}

/// The thinking part of the research autopilot: which technologies come next
/// under the settings. Pure: it changes nothing, the runner and the screen
/// both use it (so the preview is the plan).
class ResearchPlanner {
  ResearchPlanner._();

  /// The technologies that come next, best first (all that can be started
  /// now and fit the goal).
  static List<ResearchPick> ranked(GameState state, String me, ResearchSettings s) {
    final r = state.researchOf(me);
    if (!ResearchRules.hasLibrary(state, me)) return const [];
    final open = ResearchRules.available(state, me);
    if (open.isEmpty) return const [];
    final era = EraRules.eraOf(state, me);
    final tree = TechTree.standard;

    // Which of the open technologies serve the goal.
    Set<String>? wanted;
    switch (s.goal) {
      case ResearchGoal.recommended:
        break;
      case ResearchGoal.era:
        // (an era the mission does not reach is no goal: research what there is)
        if (s.era > ResearchRules.eraCap(state)) break;
        if (era >= s.era) return const [];
        // Everything of the eras below the target that can be started.
        wanted = {for (final t in open) if (t.era < s.era) t.id};
      case ResearchGoal.tech:
        final id = s.techId;
        if (id == null || r.completed.contains(id) || tree.byId(id) == null) return const [];
        if (ResearchRules.closedByMission(state, me, tree.byId(id)!)) break;
        final needed = neededFor(state, me, id, s.preference);
        wanted = {for (final t in open) if (needed.contains(t.id)) t.id};
    }
    final pool = [for (final t in open) if (wanted == null || wanted.contains(t.id)) t];
    if (pool.isEmpty) return const [];

    final keyId = TechTree.eraKeys[era];
    final star = s.goal == ResearchGoal.recommended ? EraView.recommended(state, me) : null;
    final vis = EraRules.visibleRivals(state, me);
    int order(Technology t) => tree.technologies.indexOf(t);
    final scored = <(Technology, int, int, int, int)>[];
    for (final t in pool) {
      final time = EraView.timeOf(state, me, t, visible: vis);
      final saved = s.preferRival ? time.base - time.now : 0;
      // (a key opens nothing where the mission ends in its era)
      final cap = ResearchRules.eraCap(state);
      final isKey = t.id == keyId && era < cap || t.id == TechTree.eraKeys[t.era] && t.era < cap;
      final fit = _fit(t, s.preference);
      final rank = t.id == star ? -2 : (isKey ? -1 : 0);
      scored.add((t, rank, -saved, fit, time.now));
    }
    scored.sortSame((a, b) {
      for (final c in [a.$2.compareTo(b.$2), a.$3.compareTo(b.$3), a.$4.compareTo(b.$4), a.$5.compareTo(b.$5)]) {
        if (c != 0) return c;
      }
      return order(a.$1).compareTo(order(b.$1));
    });
    return [
      for (final e in scored)
        ResearchPick(
          e.$1,
          e.$2 == -2
              ? tr('researchPlanner:recommended')
              : e.$2 == -1
                  ? tr('researchPlanner:opensEra')
                  : e.$3 < 0
                      ? tr('researchPlanner:catchUp')
                      : s.goal == ResearchGoal.tech
                          ? tr('researchPlanner:onTheWay',
                              args: {'name': tree.byId(s.techId!)?.nameIn(null) ?? tr('researchPlanner:theGoal')})
                          : tr('researchPlanner:fitsGoal'),
        ),
    ];
  }

  /// What is still to be researched to get [target]: the technology and what
  /// it requires, and for every closed era on the way the key technology of
  /// the era before with what that requires, filled up with more of that era
  /// until its share opens the next one.
  static Set<String> neededFor(GameState state, String me, String target, ResearchPreference preference) {
    final tree = TechTree.standard;
    final r = state.researchOf(me);
    // What is running counts as known: it opens eras as soon as it is done.
    final known = {...r.completed, for (final a in r.active.values) a.techId};
    final needed = <String>{};
    Set<String> missing(String id) {
      final out = <String>{};
      void walk(String t) {
        if (known.contains(t) || needed.contains(t) || !out.add(t)) return;
        for (final q in tree.byId(t)?.requires ?? const <String>[]) {
          walk(q);
        }
      }

      walk(id);
      return out;
    }

    needed.addAll(missing(target));
    final closed = [
      for (var era = 1; era < tree.byId(target)!.era; era++)
        if (!ResearchRules.eraUnlocked(state, me, era + 1)) era,
    ];
    for (final era in closed) {
      final key = TechTree.eraKeys[era];
      if (key != null) needed.addAll(missing(key));
    }

    // Latest era first: what a filler requires counts for the earlier ones.
    final locked = ObjectiveLibrary.locksOf(state, me)?.techs ?? const <String>{};
    for (final era in closed.reversed) {
      final ofEra = [for (final t in tree.technologies) if (t.era == era) t];
      final quota = (ofEra.length * TechTree.eraProgress).ceil();
      while (ofEra.where((t) => known.contains(t.id) || needed.contains(t.id)).length < quota) {
        // The one that fits the preference and takes the fewest rounds with
        // what it still requires; the first in the tree on a tie.
        Set<String>? best;
        var bestFit = 0, bestTurns = 0;
        for (final t in ofEra) {
          if (known.contains(t.id) || needed.contains(t.id)) continue;
          final chain = missing(t.id);
          if (chain.any((id) => locked.contains(id) || !tree.byId(id)!.implemented)) continue;
          final fit = _fit(t, preference);
          final turns = chain.fold<int>(0, (sum, id) => sum + tree.byId(id)!.turns);
          if (best == null || fit < bestFit || (fit == bestFit && turns < bestTurns)) {
            best = chain;
            bestFit = fit;
            bestTurns = turns;
          }
        }
        if (best == null) break;
        needed.addAll(best);
      }
    }
    return needed;
  }

  /// 0 when [t] is what [preference] looks for, 1 when not.
  static int _fit(Technology t, ResearchPreference preference) => switch (preference) {
        ResearchPreference.balanced => 0,
        ResearchPreference.economy => EraView.isMilitary(t) ? 1 : 0,
        ResearchPreference.military => EraView.isMilitary(t) ? 0 : 1,
      };

  /// The universities that are free to start something now.
  static List<Building> freeUniversities(GameState state, String me) {
    final r = state.researchOf(me);
    return [
      for (final b in state.buildings)
        if (b.ownerID == me && b.type == BuildingType.university && !r.busy(b.id)) b,
    ]..sort((a, b) => a.id.compareTo(b.id));
  }

  /// The commands of one round, in order: gift, technologies, mastery. Each
  /// step is paid from [state] as the steps before it left it; the technology
  /// list stops at the first one that cannot be paid (the autopilot saves up
  /// for it instead of spending on smaller ones).
  static List<(GameCommand, String)> steps(GameState state, String me, ResearchSettings s,
      {Map<ResourceType, int> held = const {}}) {
    final out = <(GameCommand, String)>[];
    if (s.pickGift && state.researchOf(me).giftsPending > 0) {
      final line = EraGiftDialog.recommended(state, me);
      if (line != null) out.add((ChooseEraGift(me, line.name), tr('researchPlanner:eraGift', args: {'name': masteryLineName(line)})));
    }
    final free = freeUniversities(state, me);
    final picks = ranked(state, me, s);
    var have = Savings.without(state.getPlayerResources(me), held);
    var i = 0;
    var used = 0;
    for (final u in free) {
      if (i >= picks.length) break;
      final p = picks[i];
      if (!have.hasEnoughMultiple(p.tech.cost)) break;
      have = have.subtractMultiple(p.tech.cost);
      out.add((StartResearch(me, u.id, p.tech.id), tr('researchPlanner:pick', args: {'name': p.tech.nameIn(null), 'reason': p.reason})));
      i++;
      used++;
    }
    if (s.mastery && free.length > used && i >= picks.length) {
      final lines = [
        for (final i in MasteryRules.lines)
          if (i.available) i.line,
      ]..sortSame((a, b) => MasteryView.unitsInLine(state, me, b).compareTo(MasteryView.unitsInLine(state, me, a)));
      // The runner tries them in this order and stops at the first that works.
      for (final line in lines) {
        if (held.isNotEmpty && !have.hasEnoughMultiple(MasteryRules.costOf(line, state.researchOf(me).levelOf(line) + 1))) continue;
        out.add((BuyMastery(me, line.name), tr('researchPlanner:mastery', args: {'name': masteryLineName(line)})));
      }
    }
    return out;
  }
}
