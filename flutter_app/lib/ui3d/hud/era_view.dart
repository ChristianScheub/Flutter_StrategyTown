import 'package:game_core/game_core.dart';

import 'tech_tree_3d.dart' show TechStatus, TechTree3D;
import '../../l10n/app_texts.dart';
import '../../l10n/player_names.dart';

/// What the era and research screens show, worked out from the game state
/// only (nothing here changes the game): the gate to the next era, the
/// recommended technology, the research time with catch-up, and how the other
/// players stand. Kept apart from the widgets so it can be tested alone.
abstract final class EraView {
  /// The technologies of [era] in the standard tree.
  static List<Technology> techsOf(int era) => [
        for (final t in TechTree.standard.technologies)
          if (t.era == era) t,
      ];

  /// Whether [t] is a military one (land, defence, naval, air) for the
  /// filter; economy and science count as economy.
  static bool isMilitary(Technology t) => switch (t.branch) {
        TechBranch.land || TechBranch.defence || TechBranch.naval || TechBranch.air => true,
        TechBranch.economy || TechBranch.science => false,
      };

  /// The gate that leads out of [era]: the next era opens at
  /// [TechTree.eraProgress] of the technologies of [era] plus its key
  /// technology. Null for the last era.
  static EraGate? gateOf(GameState state, String me, int era) {
    final next = era + 1;
    // (none out of the last era, and none beyond the era a mission is set in)
    if (next > ResearchRules.eraCap(state)) return null;
    final done = state.researchOf(me).completed;
    final techs = techsOf(era);
    final have = techs.where((t) => done.contains(t.id)).length;
    final needed = (techs.length * TechTree.eraProgress).ceil();
    final keyId = TechTree.eraKeys[era];
    final key = keyId == null ? null : TechTree.standard.byId(keyId);
    final status = key == null ? null : TechTree3D.statusOf(state, me, key);
    return EraGate(
      era: era,
      next: next,
      have: have,
      total: techs.length,
      needed: needed,
      key: key,
      keyStatus: status,
      open: ResearchRules.eraUnlocked(state, me, next),
    );
  }

  /// Rounds [t] takes for [me]: before and after catching up, and which
  /// catch-up applies.
  static TechTime timeOf(GameState state, String me, Technology t, {Set<String>? visible}) {
    final vis = visible ?? EraRules.visibleRivals(state, me);
    final base = ResearchRules.turnsFor(state, me, t, visibleRivals: vis, catchUp: false);
    final now = ResearchRules.turnsFor(state, me, t, visibleRivals: vis);
    return TechTime(base, now, EraRules.catchUpOf(state, me, t.id, visible: vis));
  }

  /// The share the catch-up takes off, as the label of a chip: "seen: -30%"
  /// (a rival you see knows it) or "ally: -50%".
  static String? catchUpLabel(CatchUp c) => switch (c) {
        CatchUp.none => null,
        CatchUp.rival => tr('eraView:catchUpSeen', args: {'percent': (EraRules.rivalShare * 100).round()}),
        CatchUp.ally => tr('eraView:catchUpAlly', args: {'percent': (EraRules.allyShare * 100).round()}),
      };

  /// The visible rivals that already know [techId], by name.
  static List<String> knownBy(GameState state, String me, String techId, {Set<String>? visible}) {
    final vis = visible ?? EraRules.visibleRivals(state, me);
    return [
      for (final id in vis)
        if (state.researchOf(id).completed.contains(techId)) playerNameIn(state, id),
    ];
  }

  /// The recommended technology (the star in the tree), by this simple rule,
  /// the first that applies:
  ///  1. the key technology of the player's era, as it opens the next era;
  ///  2. the technology that catching up shortens most (rounds saved);
  ///  3. the one that takes the fewest rounds.
  /// Only technologies that can be started now count, those of the player's
  /// era first, then earlier ones; ties go to the order of the tree. Null when
  /// nothing can be started.
  static String? recommended(GameState state, String me) {
    final era = EraRules.eraOf(state, me);
    final open = [
      for (final t in TechTree.standard.technologies)
        if (TechTree3D.statusOf(state, me, t) == TechStatus.available) t,
    ];
    if (open.isEmpty) return null;
    // The player's own era first, then the earlier ones, then whatever is open.
    final own = open.where((t) => t.era == era).toList();
    final older = open.where((t) => t.era < era).toList();
    final pool = own.isNotEmpty ? own : (older.isNotEmpty ? older : open);
    final keyId = TechTree.eraKeys[era];
    for (final t in pool) {
      if (t.id == keyId) return t.id;
    }
    final vis = EraRules.visibleRivals(state, me);
    Technology? best;
    var bestSaved = -1, bestTurns = 0;
    for (final t in pool) {
      final time = timeOf(state, me, t, visible: vis);
      final saved = time.base - time.now;
      if (best == null || saved > bestSaved || (saved == bestSaved && time.now < bestTurns)) {
        best = t;
        bestSaved = saved;
        bestTurns = time.now;
      }
    }
    return (best ?? pool.first).id;
  }

  /// Where [me] and the rivals [me] may see stand: own era first, then every
  /// other player still in the game, the ones not seen only as "not seen".
  static List<EraStanding> standings(GameState state, String me) {
    final vis = EraRules.visibleRivals(state, me);
    EraStanding of(String id, {required bool seen}) {
      final name = playerNameIn(state, id);
      if (!seen) return EraStanding(id: id, name: name, seen: false);
      final era = EraRules.eraOf(state, id);
      final techs = state.researchOf(id).completed.length;
      final gate = gateOf(state, id, era);
      final have = techsOf(era).where((t) => state.researchOf(id).completed.contains(t.id)).length;
      final total = techsOf(era).length;
      return EraStanding(
        id: id,
        name: name,
        seen: true,
        era: era,
        techs: techs,
        percent: total == 0 ? 0 : (have * 100 / total).round(),
        next: gate?.next,
      );
    }

    return [
      of(me, seen: true),
      for (final id in state.playerManager.playerIds)
        if (id != me && !state.isEliminated(id)) of(id, seen: vis.contains(id)),
    ];
  }

  /// "Compared with you": -1 behind, 0 level, 1 ahead (null: not seen).
  static int? against(EraStanding mine, EraStanding other) {
    if (!other.seen || mine.era == null || other.era == null) return null;
    return other.era!.compareTo(mine.era!);
  }

  /// The era mark of [id] as roman numerals for the player list, or null
  /// when [me] may not see it.
  static String? markOf(GameState state, String me, String id) {
    if (id != me && !EraRules.visibleRivals(state, me).contains(id)) return null;
    return EraRules.romanOf(EraRules.eraOf(state, id));
  }
}

/// The gate out of an era: [have] of [needed] technologies (60% of [total])
/// and the key technology.
class EraGate {
  final int era, next, have, total, needed;
  final Technology? key;
  final TechStatus? keyStatus;

  /// The next era is open to the player.
  final bool open;

  const EraGate({
    required this.era,
    required this.next,
    required this.have,
    required this.total,
    required this.needed,
    required this.key,
    required this.keyStatus,
    required this.open,
  });

  /// The share of the era researched (0..100).
  int get percent => total == 0 ? 0 : (have * 100 / total).round();

  /// The share that opens the next era (60).
  int get goalPercent => (TechTree.eraProgress * 100).round();

  bool get keyDone => keyStatus == TechStatus.researched;
}

/// A research time before and after catching up.
class TechTime {
  final int base, now;
  final CatchUp catchUp;
  const TechTime(this.base, this.now, this.catchUp);

  bool get shortened => now < base;
}

/// One row of the comparison of eras.
class EraStanding {
  final String id, name;

  /// False for a rival the player may not see: nothing else is known.
  final bool seen;
  final int? era, techs, percent, next;

  const EraStanding({required this.id, required this.name, required this.seen, this.era, this.techs, this.percent, this.next});
}
