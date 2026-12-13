import '../models/game/game_state.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import 'research_rules.dart';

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

  /// The research time of the technologies of the era lies in this band (in
  /// rounds, both ends included).
  final int minTurns;
  final int maxTurns;

  const EraInfo(this.number, this.roman, this.name,
      {required this.costFactor, required this.minTurns, required this.maxTurns});
}

/// Research eras: the one place where the numbers of the five eras are
/// defined (cost factors, research time bands, key technologies, catch-up,
/// the defence of the one who is behind, technology trade). Research rules,
/// combat, deals, events, the score and the computer players all go through
/// these numbers (docs/era-research.md).
class EraRules {
  EraRules._();

  // ---- the eras ------------------------------------------------------------------

  /// The five eras, first to last. The technologies of an era are those of
  /// [Technology.era]; the next era opens at [TechTree.eraProgress] of the
  /// technologies of the current one plus its key technology.
  static const List<EraInfo> eras = [
    EraInfo(1, 'I', 'Antiquity', costFactor: 1, minTurns: 3, maxTurns: 6),
    EraInfo(2, 'II', 'Middle Ages', costFactor: 3, minTurns: 6, maxTurns: 9),
    EraInfo(3, 'III', 'Gunpowder Age', costFactor: 10, minTurns: 8, maxTurns: 12),
    EraInfo(4, 'IV', 'Industrialisation', costFactor: 120, minTurns: 10, maxTurns: 14),
    EraInfo(5, 'V', 'Modern', costFactor: 150, minTurns: 12, maxTurns: 16),
  ];

  /// The cost factor planned for a sixth era (Digitalisation): only kept
  /// here for later, no technology belongs to it yet.
  static const int plannedCostFactorVI = 1500;

  /// The technology that must be researched to leave each era.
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
    if (!identical(tree, TechTree.standard)) return _eraOf(state, playerId, tree);
    return _eraKept[done] ??= _eraOf(state, playerId, tree);
  }

  static final Expando<int> _eraKept = Expando();

  static int _eraOf(GameState state, String playerId, TechTree tree) {
    final top = tree.maxEra;
    var era = 1;
    while (era < top && ResearchRules.eraUnlocked(state, playerId, era + 1, tree: tree)) {
      era++;
    }
    return era;
  }

  // ---- events: what "era 2" means ----------------------------------------------------

  /// The era in which the remedies against the full events exist: trade (the
  /// market) and hydraulics (the dam). The events of the rules asked for
  /// "era 2" of three, where these two were researched; with five eras
  /// they are in the third one (Gunpowder Age), so that is the era now.
  static const int remediesEra = 3;

  // ---- score and doctrines -----------------------------------------------------------

  /// A computer player turns to sea and air after this many technologies.
  /// It was 30 with three eras; the air opens with the last era now, about
  /// ten technologies later than before.
  static const int skyAndSeaTechs = 40;
}

class _Scaled {
  final int turns;
  final Map<ResourceType, int> cost;
  const _Scaled(this.turns, this.cost);
}
