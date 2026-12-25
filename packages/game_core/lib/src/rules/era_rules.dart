import 'dart:math';
import '../models/game/deal.dart';
import '../models/game/game_state.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import '../models/map/position.dart';
import 'city_area.dart';
import 'fog_of_war.dart';
import 'research_rules.dart';
import 'stealth_rules.dart';

/// One era of the research tree. The era of a technology is only a field
/// ([Technology.era]); everything that depends on the era is in the table
/// [EraRules.eras], so an era can be added (a Stone Age before the first, a
/// Digitalisation after the last) by one more row and its technologies.
class EraInfo {
  /// The number stored in [Technology.era] (1 is the first era).
  final int number;
  final String roman;
  final String name;

  /// The base cost of every technology of the era is multiplied by this.
  final int costFactor;

  /// What a technology of the era is worth in a trade is its research time times this times [EraRules.valuePerRoundAndFactor]
  /// ([EraRules.valueOf]). It is the [costFactor] (the default, and what eras I to V use) while the base costs of the era follow the
  /// scale of the table; an era whose base costs do not sets its own, so that the worth of a technology stays near the price of its
  /// research: see the row of era VI.
  final int tradeFactor;

  /// The research time of the technologies of the era lies in this band (in
  /// rounds, both ends included).
  final int minTurns;
  final int maxTurns;

  const EraInfo(this.number, this.roman, this.name,
      {required this.costFactor, int? tradeFactor, required this.minTurns, required this.maxTurns})
      : tradeFactor = tradeFactor ?? costFactor;
}

/// What a player may know of another one's research and how it helps (catch
/// up): see [EraRules.catchUpShare].
enum CatchUp { none, rival, ally }

/// Research eras: the one place where the numbers of the eras are
/// defined (cost factors, research time bands, key technologies, catch-up,
/// the defence of the one who is behind, technology trade). Research rules,
/// combat, deals, events, the score and the computer players all go through
/// these numbers (docs/era-research.md).
class EraRules {
  EraRules._();

  // ---- the eras ------------------------------------------------------------------

  /// The eras, first to last (six: the Digital Age follows the Modern one). The technologies of an era are those of
  /// [Technology.era]; the next era opens at [TechTree.eraProgress] of the
  /// technologies of the current one plus its key technology. Every count of eras and of technologies is read from
  /// this table and from [TechTree.standard]: nothing else spells out how many there are.
  static const List<EraInfo> eras = [
    EraInfo(1, 'I', 'Antiquity', costFactor: 1, minTurns: 3, maxTurns: 6),
    EraInfo(2, 'II', 'Middle Ages', costFactor: 3, minTurns: 6, maxTurns: 9),
    EraInfo(3, 'III', 'Gunpowder Age', costFactor: 20, minTurns: 8, maxTurns: 12),
    EraInfo(4, 'IV', 'Industrialisation', costFactor: 200, minTurns: 10, maxTurns: 14),
    EraInfo(5, 'V', 'Modern', costFactor: 150, minTurns: 12, maxTurns: 16),
    // Era VI trades at 75, not at its cost factor 1500. The worth of a technology (research time x trade factor x 20, `valueOf`)
    // follows the price of its research in eras I to V: 0.35 to 0.93 of the summed cost of a technology (0.81 on average in era I,
    // then 0.52, 0.61, 0.44 and 0.39 in eras II to V). The base costs of era VI are about a nineteenth of those of era V (14 / 12 / 11
    // for `computers` against about 280 / 240 / 220, decision D-46), so at 1500 the worth was 7.9 to 8.5 times the price: 450 000 for
    // `computers`, whose research costs 55 500, and a computer player offers 1.6 times the worth, 720 000, for it. 1500 / 20 = 75 undoes
    // that cut: the worth is 0.39 to 0.43 of the price (22 500 for `computers`), the band of eras IV and V. `era_rules_test` holds
    // every era to one band; a technology of a later stage whose base cost leaves it moves the test, not the table.
    EraInfo(6, 'VI', 'Digital Age', costFactor: 1500, tradeFactor: 75, minTurns: 14, maxTurns: 18),
  ];

  /// The technology that must be researched to leave each era. The last era has none: there is no era after it.
  static const Map<int, String> keyTechs = {
    1: 'bronze_weapons',
    2: 'ironworking',
    3: 'engineering',
    4: 'electricity',
    5: 'radar',
  };

  /// The era [number]: the nearest listed one if it is outside the table.
  static EraInfo info(int number) {
    if (number <= eras.first.number) return eras.first;
    if (number >= eras.last.number) return eras.last;
    return eras[number - eras.first.number];
  }

  static String nameOf(int era) => info(era).name;
  static String romanOf(int era) => info(era).roman;

  // ---- costs and durations ----------------------------------------------------------

  /// What [tech] costs: its base cost times the cost factor of its era.
  /// Only technologies of [TechTree.standard] are scaled; the ones of other
  /// trees (scenarios, tests) cost what they say.
  static Map<ResourceType, int> costOf(Technology tech) => _scaled(tech)?.cost ?? tech.baseCost;

  /// The rounds a university needs for [tech] before any saving: the base
  /// time of the technology placed in the time band of its era (the shortest
  /// of the era stays the shortest, the longest the longest).
  static int turnsOf(Technology tech) => _scaled(tech)?.turns ?? tech.baseTurns;

  /// The price of [base] in the era [era], never above the store limit.
  static int scaledAmount(int base, int era) {
    final v = base * info(era).costFactor;
    return v > Resource.maxAmount ? Resource.maxAmount : v;
  }

  static Map<Technology, _Scaled>? _table;

  static _Scaled? _scaled(Technology tech) {
    var table = _table;
    if (table == null) {
      table = Map.identity();
      final byEra = <int, List<Technology>>{};
      for (final t in TechTree.standard.technologies) {
        (byEra[t.era] ??= []).add(t);
      }
      for (final e in byEra.entries) {
        final era = info(e.key);
        var lo = e.value.first.baseTurns, hi = lo;
        for (final t in e.value) {
          if (t.baseTurns < lo) lo = t.baseTurns;
          if (t.baseTurns > hi) hi = t.baseTurns;
        }
        for (final t in e.value) {
          final span = era.maxTurns - era.minTurns;
          // Rounded to the nearest round (halves up): the order of the times is kept.
          final turns = hi == lo
              ? era.minTurns
              : era.minTurns + ((t.baseTurns - lo) * span * 2 + (hi - lo)) ~/ (2 * (hi - lo));
          table[t] = _Scaled(turns, {for (final c in t.baseCost.entries) c.key: scaledAmount(c.value, e.key)});
        }
        for (final t in e.value.where((t) => t.chapterCostShare > 0)) {
          final cost = <ResourceType, int>{};
          for (final ordinary in e.value.where((t) => t.chapterCostShare == 0)) {
            for (final c in table[ordinary]!.cost.entries) {
              cost[c.key] = (cost[c.key] ?? 0) + c.value * t.chapterCostShare;
            }
          }
          table[t] = _Scaled(table[t]!.turns, cost);
        }
      }
      _table = table;
    }
    return table[tech];
  }

  // ---- the era of a player ------------------------------------------------------------

  /// The era [playerId] stands in: the highest era that is open to it (see
  /// [ResearchRules.eraUnlocked]). Era 1 at the start.
  static int eraOf(GameState state, String playerId, {TechTree tree = TechTree.standard}) {
    // Worked out once per set of completed technologies (a state's sets are
    // never changed), as the unlocking itself is.
    final done = state.researchOf(playerId).completed;
    final cap = ResearchRules.eraCap(state, tree: tree);
    if (!identical(tree, TechTree.standard)) return min(cap, _eraOf(state, playerId, tree));
    // The last few sets asked for (a fight asks for both sides' eras, again and
    // again) are found by a look through four places, before the weak table.
    for (var i = 0; i < 4; i++) {
      if (identical(_recentDone[i], done)) return min(cap, _recentEra[i]);
    }
    final era = _eraKept[done] ??= _eraOf(state, playerId, tree);
    _recentDone[_recentNext] = done;
    _recentEra[_recentNext] = era;
    _recentNext = (_recentNext + 1) & 3;
    return min(cap, era);
  }

  static final Expando<int> _eraKept = Expando();
  static final List<Set<String>?> _recentDone = List.filled(4, null);
  static final List<int> _recentEra = List.filled(4, 0);
  static int _recentNext = 0;

  static int _eraOf(GameState state, String playerId, TechTree tree) {
    final top = tree.maxEra;
    var era = 1;
    // (kept by the set of completed technologies: without the cap of the game)
    while (era < top && ResearchRules.eraResearched(state, playerId, era + 1, tree: tree)) {
      era++;
    }
    return era;
  }

  // ---- events: what "era 2" means ----------------------------------------------------

  /// The era in which the full events open (with the round limit): the
  /// market (trade) is researched in it. The dam (hydraulics) is one era
  /// earlier, so the flood remedy can be there before the events turn full.
  /// The events of the rules asked for "era 2" of three; with five eras it
  /// was the third one (Gunpowder Age), and it stays that one.
  static const int remediesEra = 3;

  // ---- score and doctrines -----------------------------------------------------------

  /// A computer player turns to sea and air after this many technologies.
  /// It was 30 with three eras; the air opens with the last era now, about
  /// ten technologies later than before.
  ///
  /// **Derived** (arsenal concept, 6.2.4 rule 6): the number of technologies of eras I to III in [TechTree.standard]
  /// plus [skyAndSeaMargin] (37 + 3 = 40 today). A raw 40 would move relative to the content as technologies are added to
  /// the early eras: the AI would turn to sea and sky in late era III, before flight exists.
  static final int skyAndSeaTechs = TechTree.standard.technologies.where((t) => t.era <= skyAndSeaEras).length + skyAndSeaMargin;

  /// The eras whose technologies [skyAndSeaTechs] counts (I to III), and what it adds to their number.
  static const int skyAndSeaEras = 3, skyAndSeaMargin = 3;

  // ---- catch up ------------------------------------------------------------------------

  /// A technology that a rival you can see already knows takes this much
  /// less time (a share of the rounds), and one an ally knows this much less.
  /// The cost stays as it is.
  static const double rivalShare = 0.30;
  static const double allyShare = 0.50;

  /// The research time never falls below this many rounds by catching up (a
  /// technology that is shorter than this keeps its own time).
  static const int minTurns = 2;

  /// Rounds of a research that takes [turns] after [share] of them are saved.
  static int shortened(int turns, double share) {
    if (share <= 0 || turns <= minTurns) return turns;
    final t = (turns * (1 - share)).round();
    return t < minTurns ? minTurns : (t > turns ? turns : t);
  }

  /// The rivals [viewer] can see, for the catch-up and the comparison of
  /// eras: without fog of war every other player still in the game. With
  /// fog of war only those whose research is shared with [viewer] (allies,
  /// partners of a deal to share sight) and those one of whose units or
  /// buildings stands in [viewer]'s sight now.
  static Set<String> visibleRivals(GameState state, String viewer) {
    final others = [
      for (final id in state.playerManager.playerIds)
        if (id != viewer && !state.isEliminated(id)) id,
    ];
    if (!state.fogOfWar) return others.toSet();
    final side = Vision.sideOf(state, viewer);
    final seen = <String>{for (final id in others) if (side.contains(id)) id};
    final rest = others.where((id) => !seen.contains(id)).toSet();
    if (rest.isEmpty) return seen;
    final vision = Vision.of(state, viewer);
    // A stealth unit that no detector of the viewer's side found does not make its owner seen (6.2.2 rule 8): a submarine in a
    // neighbour's sight neither lets that neighbour research faster nor lets it compare eras with the submarine's owner.
    final concealed = StealthRules.anyStealth(state.units) ? StealthRules.concealedFrom(state, side) : const <String>{};
    for (final u in state.units) {
      if (rest.contains(u.ownerID) && !seen.contains(u.ownerID) && vision.sees(u.position)) {
        if (concealed.isNotEmpty && concealed.contains(u.id)) continue;
        seen.add(u.ownerID);
      }
    }
    for (final b in state.buildings) {
      if (rest.contains(b.ownerID) && !seen.contains(b.ownerID) && vision.sees(b.position)) seen.add(b.ownerID);
    }
    return seen;
  }

  /// Which catch-up helps [playerId] with [techId]: an ally knows it, a
  /// visible rival knows it, or nobody who counts.
  /// [visible] may be given to ask for many technologies (see [visibleRivals]).
  static CatchUp catchUpOf(GameState state, String playerId, String techId, {Set<String>? visible}) {
    if (state.playerManager.playerIds.length < 2) return CatchUp.none;
    for (final ally in state.diplomacy.alliesOf(playerId)) {
      if (!state.isEliminated(ally) && state.researchOf(ally).completed.contains(techId)) return CatchUp.ally;
    }
    final rivals = visible ?? visibleRivals(state, playerId);
    for (final id in rivals) {
      if (state.researchOf(id).completed.contains(techId)) return CatchUp.rival;
    }
    return CatchUp.none;
  }

  /// The share of the research time [playerId] saves on [tech] by catching up.
  static double catchUpShare(GameState state, String playerId, Technology tech, {Set<String>? visible}) {
    return switch (catchUpOf(state, playerId, tech.id, visible: visible)) {
      CatchUp.ally => allyShare,
      CatchUp.rival => rivalShare,
      CatchUp.none => 0.0,
    };
  }

  // ---- the era gap in defence ------------------------------------------------------------

  /// A defender in its own city area gets this many defence points for each
  /// era its attacker is ahead of it, up to [gapDefenceMax] points (each
  /// point cuts the damage by 5%, as every point of defence does).
  static const int gapDefencePerEra = 1;
  static const int gapDefenceMax = 3;

  /// Defence points the defender of [defenderOwner] has at [at] against a
  /// unit of [attackerOwner] for the eras it lacks: only on the core of one
  /// of its own cities, 0 anywhere else or when it is not behind.
  static int gapDefence(GameState state, String attackerOwner, String defenderOwner, Position at) {
    if (attackerOwner == defenderOwner) return 0;
    final gap = _gapOf(state, attackerOwner, defenderOwner);
    if (gap <= 0) return 0;
    if (CityArea.of(state).ownerAt(at) != defenderOwner) return 0;
    final points = gap * gapDefencePerEra;
    return points > gapDefenceMax ? gapDefenceMax : points;
  }

  /// How many eras [attackerOwner] is ahead of [defenderOwner] (negative: behind).
  /// Every attack that is looked at asks it for the same few pairs of the same
  /// research, whose eras do not change with it: the last four answers are kept
  /// by the research map and the identity of the two ids.
  static int _gapOf(GameState state, String attackerOwner, String defenderOwner) {
    final research = state.research;
    if (!identical(research, _gapResearch)) {
      _gapResearch = research;
      for (var k = 0; k < 4; k++) {
        _gapAttackers[k] = null;
      }
    } else {
      for (var k = 0; k < 4; k++) {
        if (identical(_gapAttackers[k], attackerOwner) && identical(_gapDefenders[k], defenderOwner)) return _gapValues[k];
      }
    }
    final gap = eraOf(state, attackerOwner) - eraOf(state, defenderOwner);
    final k = _gapNext;
    _gapNext = (k + 1) & 3;
    _gapAttackers[k] = attackerOwner;
    _gapDefenders[k] = defenderOwner;
    _gapValues[k] = gap;
    return gap;
  }

  static Object? _gapResearch;
  static final List<String?> _gapAttackers = List.filled(4, null), _gapDefenders = List.filled(4, null);
  static final List<int> _gapValues = List.filled(4, 0);
  static int _gapNext = 0;

  // ---- technology trade ---------------------------------------------------------------------

  /// A technology is worth this many value points for each round of its
  /// research time and each point of the cost factor of its era (the points
  /// are units of resources, like the payments of a deal).
  static const int valuePerRoundAndFactor = 20;

  /// Rounds before a computer player may take or give a technology again to
  /// or from another computer player (one per computer player in this time).
  static const int aiWindow = 10;

  /// Rounds between two technologies of a pair of which one is a person.
  static const int humanWindow = 3;

  /// Rounds in which a technology that was bought cannot be sold on.
  static const int resaleBan = 20;

  /// The longest time a record of a transfer is kept (the longest window).
  static const int recordRounds = 20;

  /// What [tech] is worth in value points: its research time times the trade
  /// factor of its era ([EraInfo.tradeFactor], the cost factor but for era VI)
  /// times [valuePerRoundAndFactor]. About 0.35 to 0.95 of the price of its research in every era.
  static int valueOf(Technology tech) => tech.turns * info(tech.era).tradeFactor * valuePerRoundAndFactor;

  /// Whether [t] happened in the last [window] rounds before round [now].
  static bool recent(TechTransfer t, int now, int window) => now - t.round < window;
}

class _Scaled {
  final int turns;
  final Map<ResourceType, int> cost;
  const _Scaled(this.turns, this.cost);
}
