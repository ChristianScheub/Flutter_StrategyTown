import '../models/buildings/building.dart';
import '../models/game/diplomacy.dart';
import '../models/game/diplomacy_factors.dart';
import '../models/game/game_state.dart';
import '../models/game/text_ref.dart';
import '../models/map/position.dart';
import 'army_strengths.dart';
import 'diplomacy_rules.dart';

/// What a player takes into account when it forms an opinion: which kinds of
/// incident it remembers, whether it weighs the situation (strength, a common
/// enemy, a war on two fronts, a long war) and whether it counts the others'
/// reputation. The computer levels differ in this (see `AiProfile.diplomacyMemory`).
class DiplomacyMemory {
  final Set<IncidentKind> kinds;
  final bool situation;
  final bool reputation;

  const DiplomacyMemory(this.kinds, {this.situation = false, this.reputation = false});

  /// Remembers nothing: no opinion at all.
  static const none = DiplomacyMemory({});

  /// Only conquests and betrayal.
  static const conquestAndBetrayal =
      DiplomacyMemory({IncidentKind.cityTaken, IncidentKind.allianceLeft}, reputation: true);

  /// Everything.
  static final all = DiplomacyMemory({...IncidentKind.values}, situation: true, reputation: true);

  bool get isNone => kinds.isEmpty && !situation && !reputation;
}

/// What one player thinks of another: a list of factors (the incidents that
/// still count, the situation, the other's reputation) and their sum from -100
/// to +100. A pure function of the game state, used by the computer players to
/// answer and to choose targets and by the windows to show why.
class DiplomacyOpinion {
  /// The value is kept between these.
  static const double limit = 100;

  /// What an opinion at or below this means (the AI may take revenge) and at or above (a friend).
  static const double hostile = -40;
  static const double friendly = 40;

  /// Situation numbers (opinion points).
  static const double respectMax = 10;
  static const double commonEnemy = 8;
  static const double stretchedThin = 6;
  static const double weariness = 10;

  /// Land competition (in the situation): cities close
  /// together are a pressure. The nearest pair of cities of the two players
  /// closer than the reference gap (the game's city gap when one is set,
  /// else [landReference]; see [referenceGap]) costs up to [landCloseMax] points,
  /// growing as they come nearer; each city of the other within [landRadius]
  /// tiles of one of mine costs [landCrowdEach], at most [landCrowdMax].
  /// First values, not measured.
  static const int landReference = 12;

  /// The gap the closeness of cities is measured against: the game's city gap
  /// when the game has one, else [landReference].
  static int referenceGap(GameState state) => state.cityGap > 0 ? state.cityGap : landReference;
  static const double landCloseMax = 10;
  static const int landRadius = 15;
  static const double landCrowdEach = 2;
  static const double landCrowdMax = 6;

  /// A war must be this old (rounds) before it tires.
  static const int wearinessFrom = 40;

  final String holder;
  final String about;
  final List<DiplomacyFactor> factors;

  const DiplomacyOpinion(this.holder, this.about, this.factors);

  /// The sum of the factors, from -100 to +100.
  double get value => raw.clamp(-limit, limit).toDouble();

  double get raw => factors.fold(0.0, (a, f) => a + f.value);

  /// "hostile", "unfriendly", "neutral", "friendly" ...
  String get word => value <= -60
      ? 'hostile'
      : value <= -20
          ? 'unfriendly'
          : value < 20
              ? 'neutral'
              : value < 60
                  ? 'friendly'
                  : 'devoted';

  /// What [a] thinks of [b] in [state].
  static DiplomacyOpinion of(GameState state, String a, String b, {DiplomacyMemory? memory}) {
    final m = memory ?? DiplomacyMemory.all;
    final factors = <DiplomacyFactor>[];
    if (a == b) return DiplomacyOpinion(a, b, factors);
    final turn = state.turn;
    // The incidents between the two, in the order of the list (the sums below add up in that order).
    final incidents = _Incidents.of(state.diplomacy.incidents).between(a, b);

    // What the incidents between them still weigh, one line per kind.
    for (final kind in IncidentKind.values) {
      if (kind != IncidentKind.nuclearStrike && !m.kinds.contains(kind)) continue;
      var sum = 0.0, count = 0, last = -1;
      for (final i in incidents) {
        if (i.kind != kind) continue;
        final between = kind.symmetric
            ? (i.actor == a && i.victim == b) || (i.actor == b && i.victim == a)
            : i.actor == b && i.victim == a;
        if (!between) continue;
        final v = i.influence(turn);
        if (v == 0) continue;
        sum += v;
        count++;
        if (i.turn > last) last = i.turn;
      }
      if (count == 0) continue;
      final left = kind.rounds - (turn - last);
      factors.add(DiplomacyFactor(
          count > 1 ? '${kind.label} (x$count)' : kind.label,
          sum,
          'round $last, fades in $left ${left == 1 ? 'round' : 'rounds'}',
          count > 1
              ? TextRef('opinionFactor:incidentRepeated', {'incident': kind.name, 'times': count})
              : TextRef('incidentKind:${kind.name}'),
          TextRef('opinionFactor:fadesIn', {'round': last}, left)));
    }

    // What they did to others.
    final rep = reputationOf(state, b, memory: m.reputation ? m : DiplomacyMemory.none, except: a);
    if (rep != 0) {
      factors.add(DiplomacyFactor('Reputation', rep, 'conduct affecting other players',
          const TextRef('opinionFactor:reputation'), const TextRef('opinionFactor:reputationHint')));
    }

    if (m.situation) {
      final mine = strengthOf(state, a), theirs = strengthOf(state, b);
      if (mine > 0 || theirs > 0) {
        final respect = mine > 0 ? ((theirs / mine - 1) * 20).clamp(-respectMax, respectMax).toDouble() : respectMax;
        if (respect.abs() >= 0.5) {
          factors.add(DiplomacyFactor(
              respect > 0 ? 'Respect for their army' : 'Weak army',
              respect,
              mine > 0 ? '${(theirs / mine).toStringAsFixed(1)}x their own' : 'they have no army',
              TextRef(respect > 0 ? 'opinionFactor:respectForArmy' : 'opinionFactor:weakArmy'),
              mine > 0
                  ? TextRef('opinionFactor:armyRatio', {'ratio': (theirs / mine).toStringAsFixed(1)})
                  : const TextRef('opinionFactor:noArmy')));
        }
      }
      factors.addAll(_landFactors(state, a, b));
      final warsA = _warsOfHolder(state, a);
      final warsB = _wars(state, b);
      if (warsA.intersection(warsB).isNotEmpty) {
        factors.add(const DiplomacyFactor('Common enemy', commonEnemy, 'they fight the same player',
            TextRef('opinionFactor:commonEnemy'), TextRef('opinionFactor:commonEnemyHint')));
      }
      final war = state.diplomacy.relation(a, b);
      if (war.status == DiplomaticStatus.war) {
        if (warsA.length >= 2) {
          factors.add(DiplomacyFactor('Stretched thin', stretchedThin, 'at war with ${warsA.length} players',
              const TextRef('opinionFactor:stretchedThin'),
              TextRef('opinionFactor:stretchedThinHint', {'players': warsA.length})));
        }
        final age = turn - war.since;
        if (age > wearinessFrom) {
          factors.add(DiplomacyFactor(
              'War weariness',
              ((age - wearinessFrom) / 8).clamp(0, weariness).toDouble(),
              'the war is $age rounds old',
              const TextRef('opinionFactor:warWeariness'),
              TextRef('opinionFactor:warWearinessHint', {'age': age})));
        }
      }
    }
    return DiplomacyOpinion(a, b, factors);
  }

  /// The pressure of land competition between [a] and [b] (see [referenceGap]).
  static List<DiplomacyFactor> _landFactors(GameState state, String a, String b) {
    final reference = referenceGap(state);
    final cities = _cityPositions[state.buildings] ??= _cityPositionsOf(state.buildings);
    final mine = cities[a], theirs = cities[b];
    if (mine == null || theirs == null) return const [];
    var nearest = 1 << 30;
    final crowding = <int>{};
    for (var j = 0; j < theirs.length; j++) {
      for (final m in mine) {
        final d = m.manhattanDistance(theirs[j]);
        if (d < nearest) nearest = d;
        if (d <= landRadius) crowding.add(j);
      }
    }
    final out = <DiplomacyFactor>[];
    if (nearest < reference) {
      out.add(DiplomacyFactor(
          'Cities close together',
          -landCloseMax * (1 - nearest / reference),
          'the nearest are $nearest tiles apart (usual gap $reference)',
          const TextRef('opinionFactor:citiesClose'),
          TextRef('opinionFactor:citiesCloseHint', {'tiles': nearest, 'gap': reference})));
    }
    if (crowding.isNotEmpty) {
      final v = (crowding.length * landCrowdEach).clamp(0, landCrowdMax).toDouble();
      out.add(DiplomacyFactor(
          'Crowded land',
          -v,
          '${crowding.length} of their cities within $landRadius tiles',
          const TextRef('opinionFactor:crowdedLand'),
          TextRef('opinionFactor:crowdedLandHint', {'cities': crowding.length, 'radius': landRadius})));
    }
    return out;
  }

  /// Where the cities of each player stand, worked out once per list of buildings.
  static Map<String, List<Position>> _cityPositionsOf(List<Building> buildings) {
    final cities = <String, List<Position>>{};
    for (final c in buildings) {
      if (c.type == BuildingType.cityCenter) (cities[c.ownerID] ??= []).add(c.position);
    }
    return cities;
  }

  static final Expando<Map<String, List<Position>>> _cityPositions = Expando();

  /// How the others think of [player]: the reputation weights of what it did
  /// (treaties broken, alliances left) that have not faded, summed (zero or
  /// negative). What it did to [except] is left out (that is in the opinion
  /// of [except] already).
  static double reputationOf(GameState state, String player,
      {DiplomacyMemory? memory, String? except}) {
    final m = memory ?? DiplomacyMemory.all;
    var sum = 0.0;
    for (final i in _Incidents.of(state.diplomacy.incidents).by(player)) {
      if (i.kind != IncidentKind.nuclearStrike &&
          (i.victim == except || !m.kinds.contains(i.kind))) {
        continue;
      }
      if (i.kind == IncidentKind.chemicalAttack && except != null &&
          state.diplomacy.status(except, player) == DiplomaticStatus.alliance) {
        continue;
      }
      sum += i.reputation(state.turn);
    }
    return sum;
  }

  static Set<String> _wars(GameState state, String id) => state.diplomacy.hasNoWar(id)
      ? const {}
      : {
          for (final other in state.playerManager.playerIds)
            if (other != id && DiplomacyRules.atWar(state, id, other) && !state.isEliminated(other)) other,
        };

  /// [_wars] of the one whose opinions are asked for, kept for the last state: the same for its view of every other.
  static Set<String> _warsOfHolder(GameState state, String id) {
    if (identical(state, _warsState) && id == _warsId) return _warsKept;
    _warsState = state;
    _warsId = id;
    return _warsKept = _wars(state, id);
  }

  static GameState? _warsState;
  static String? _warsId;
  static Set<String> _warsKept = const {};

  /// The strength of [id]'s army (the same measure the AI uses), worked out
  /// once per list of units.
  static double strengthOf(GameState state, String id) =>
      (_strengths[state.units] ??= ArmyStrengths.of(state))[id] ?? 0.0;

  static final Expando<Map<String, double>> _strengths = Expando();
}

/// What declaring war on a player would bring, for the window that asks
/// before a person declares it: the reputation, what a reason would change,
/// and what the others would think of the one who declares afterwards. The
/// numbers are those the computer players use.
class WarOutlook {
  /// Whether the war breaks a recent peace treaty.
  final bool breaksTreaty;

  /// Whether the target did harm first (a border violation or a conquest
  /// against the declarer, recently): a reason for war.
  final bool hasCause;

  /// What the war does to the declarer's reputation (zero or negative), with
  /// the reason there is (or not).
  final double reputationChange;

  /// What it would be without a reason, and so what a missing reason costs.
  final double reputationWithoutCause;

  /// What each other player thinks of the declarer: before and after.
  final List<OutlookOpinion> opinions;

  const WarOutlook({
    required this.breaksTreaty,
    required this.hasCause,
    required this.reputationChange,
    required this.reputationWithoutCause,
    required this.opinions,
  });

  /// What a missing reason costs in reputation (zero or more).
  double get missingReasonCost => reputationChange - reputationWithoutCause;

  static WarOutlook of(GameState state, String declarer, String target,
      {DiplomacyMemory Function(String player)? memoryOf}) {
    final cause = DiplomacyRules.hasCause(state, declarer, target);
    final breaks = DiplomacyRules.breaksTreaty(state, declarer, target);
    double rep(bool justified) =>
        DiplomacyRules.warIncidents(state, declarer, target, justified: justified)
            .fold(0.0, (a, i) => a + i.reputation(state.turn));
    final result = DiplomacyRules.declareWar(state, declarer, target);
    final after = result.ok ? result.state : state;
    final opinions = [
      for (final id in state.activePlayerIds)
        if (id != declarer)
          OutlookOpinion(
            id,
            DiplomacyOpinion.of(state, id, declarer, memory: memoryOf?.call(id) ?? DiplomacyMemory.all).value,
            DiplomacyOpinion.of(after, id, declarer, memory: memoryOf?.call(id) ?? DiplomacyMemory.all).value,
          ),
    ];
    return WarOutlook(
      breaksTreaty: breaks,
      hasCause: cause,
      reputationChange: rep(cause),
      reputationWithoutCause: rep(false),
      opinions: opinions,
    );
  }
}

/// What [player] thinks of the declarer before and after a war.
class OutlookOpinion {
  final String player;
  final double before;
  final double after;

  const OutlookOpinion(this.player, this.before, this.after);

  double get change => after - before;
}

/// The incidents of one list by who did it, each in the order of the list: every opinion of every player about every
/// other one asks, and a long game holds many incidents.
class _Incidents {
  _Incidents(this._all) {
    for (var i = 0; i < _all.length; i++) {
      (_byActor[_all[i].actor] ??= []).add(i);
    }
  }

  final List<Incident> _all;
  final Map<String, List<int>> _byActor = {};

  static _Incidents of(List<Incident> all) => _kept[all] ??= _Incidents(all);
  static final Expando<_Incidents> _kept = Expando();

  /// What [actor] did.
  List<Incident> by(String actor) => _done[actor] ??= [for (final i in _byActor[actor] ?? const <int>[]) _all[i]];
  final Map<String, List<Incident>> _done = {};

  /// What [a] did to [b] and [b] to [a], in the order of the list ([a] is not [b]).
  List<Incident> between(String a, String b) {
    final first = _byActor[a] ?? const <int>[], second = _byActor[b] ?? const <int>[];
    final out = <Incident>[];
    var i = 0, j = 0;
    while (i < first.length || j < second.length) {
      final fromFirst = j >= second.length || i < first.length && first[i] < second[j];
      final incident = _all[fromFirst ? first[i++] : second[j++]];
      if (incident.victim == (fromFirst ? b : a)) out.add(incident);
    }
    return out;
  }
}
