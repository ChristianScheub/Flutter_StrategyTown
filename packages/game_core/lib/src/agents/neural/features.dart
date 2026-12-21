import 'dart:math';

import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_events.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/research/mastery.dart';
import '../../models/units/unit.dart';
import '../../rules/diplomacy_opinion.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/event_rules.dart';
import '../../rules/mastery_rules.dart';
import '../../rules/veteran_rules.dart';
import '../../services/stats_service.dart';
import '../rule_based/ai_view.dart';
import 'legacy_techs.dart';

/// The inputs of the extended network, on top of `Observation`: more about the
/// own empire ([EmpireFeatures]) and a description of every single rival
/// ([RivalFeatures]).
///
/// Everything about rivals is only what a person in the same seat could know:
/// with fog of war units and buildings come from the player's own perception
/// (the state the agent gets), research only of rivals in sight
/// ([EraRules.visibleRivals]), and score, cities and economy from the
/// statistics, which show them to everybody.
///
/// Encoding only reads: it uses no random numbers and changes neither the game
/// nor the memory of the rule AI.

/// What a player has seen of the others' armies over time.
class Sightings {
  final Map<String, Sighting> byRival = {};

  /// Notes what [me] sees of the rivals now.
  void look(GameState state, String me) {
    final seen = <String, List<Unit>>{};
    for (final u in state.units) {
      if (u.ownerID != me && u.isCombatUnit && u.type != UnitType.commander) {
        (seen[u.ownerID] ??= []).add(u);
      }
    }
    if (seen.isEmpty) return;
    final view = AiView(state, me);
    for (final e in seen.entries) {
      var strength = 0.0;
      var nearest = 1 << 20;
      for (final u in e.value) {
        strength += AiView.powerOf(state, u);
        final d = view.distToNearestOwn(u.position);
        if (d < nearest) nearest = d;
      }
      final before = byRival[e.key];
      byRival[e.key] = Sighting(state.turn, strength, nearest,
          before == null || before.turn == state.turn ? before?.previousDistance ?? nearest : before.distance);
    }
  }
}

/// The last sight of one rival's army.
class Sighting {
  final int turn;
  final double strength;

  /// Tiles from its closest fighter to my nearest unit or building, now and
  /// the time before.
  final int distance, previousDistance;

  const Sighting(this.turn, this.strength, this.distance, this.previousDistance);

  /// What is left of [strength] in mind after the rounds since.
  double strengthAt(int now) => strength * pow(0.99, max(0, now - turn));
}

double _squash(num v) => v / (1 + v.abs());
double _log(num v) => log(1 + max(0, v)) / ln10 / 5;
double _ratio(num a, num b) => _squash(log((a + 1) / (b + 1)) / ln2);

/// How many rounds back the trends look.
const int trendRounds = 30;

PlayerStatsNow? _statsNow(GameState state, String id) {
  if (state.history.isEmpty) return null;
  final s = state.history.last.players[id];
  return s == null ? null : PlayerStatsNow(s.score, s.production, s.cities);
}

/// Score, economy and cities of a player as the statistics show them.
class PlayerStatsNow {
  final int score, production, cities;
  const PlayerStatsNow(this.score, this.production, this.cities);
}

({int score, int cities, int army})? _past(GameState state, String id) {
  final h = state.history;
  if (h.isEmpty) return null;
  final s = h[max(0, h.length - 1 - trendRounds)].players[id];
  return s == null ? null : (score: s.score, cities: s.cities, army: s.army);
}

List<String> _rivals(GameState state, String me) => [
      for (final id in state.activePlayerIds)
        if (id != me) id,
    ];

/// The score total of a player with its research part frozen like the other research inputs (N-05): the points for the
/// technologies and the era count the 59 legacy technologies and the legacy era rule (`LegacyTechs`), whatever the live era rule
/// and the tree hold now. For a player that knows only legacy technologies at the legacy thresholds it is `stats.total` of the
/// game the networks were trained on, so the golden vectors stay valid.
int _frozenTotal(PlayerStats stats, Set<String> completed) =>
    stats.total -
    (stats.score[ScoreCategory.research] ?? 0) +
    LegacyTechs.doneCount(completed) * StatsService.pointsPerTechnology +
    (LegacyTechs.eraOf(completed) - 1) * StatsService.pointsPerEra;

/// The rank of [me] by score among those still in, from 0 (first) to 1 (last).
double _scoreRank(GameState state, String me) {
  final mine = _statsNow(state, me)?.score ?? 0;
  final rivals = _rivals(state, me);
  if (rivals.isEmpty) return 0;
  return rivals.where((id) => (_statsNow(state, id)?.score ?? 0) > mine).length / rivals.length;
}

/// The share of water among tiles sampled around [centres].
double _water(GameState state, Iterable<Position> centres, {int radius = 8, int step = 4}) {
  var water = 0, all = 0;
  for (final c in centres) {
    for (var dx = -radius; dx <= radius; dx += step) {
      for (var dy = -radius; dy <= radius; dy += step) {
        final p = Position(x: c.x + dx, y: c.y + dy);
        if (!state.map.isValidPosition(p)) continue;
        all++;
        if (state.map.getTile(p).type == TileType.water) water++;
      }
    }
  }
  return all == 0 ? 0 : water / all;
}

/// The share of water on the straight line from [a] to [b].
double _waterBetween(GameState state, Position a, Position b) {
  final steps = max((a.x - b.x).abs(), (a.y - b.y).abs());
  if (steps == 0) return 0;
  var water = 0, all = 0;
  for (var i = 1; i < steps; i += max(1, steps ~/ 24)) {
    final p = Position(x: a.x + (b.x - a.x) * i ~/ steps, y: a.y + (b.y - a.y) * i ~/ steps);
    if (!state.map.isValidPosition(p)) continue;
    all++;
    if (state.map.getTile(p).type == TileType.water) water++;
  }
  return all == 0 ? 0 : water / all;
}

/// Numbers about the own empire that `Observation` does not have.
class EmpireFeatures {
  EmpireFeatures._();

  static const int size = 40;

  static List<double> encode(GameState state, String me) {
    final v = AiView(state, me);
    final stats = StatsService.of(state, me);
    final research = state.researchOf(me);
    final rivals = _rivals(state, me);
    final cities = v.myCities;
    // The research inputs are frozen to the 59 technologies and the era rule of the game they were trained on.
    final era = LegacyTechs.eraOf(research.completed);
    final total = _frozenTotal(stats, research.completed);

    // Reich.
    var levelSum = 0, levelMax = 0;
    for (final c in cities) {
      levelSum += c.level;
      if (c.level > levelMax) levelMax = c.level;
    }
    final income = stats.production.values.toList();
    final out = <double>[
      _log(total),
      _scoreRank(state, me),
      cities.isEmpty ? 0 : _squash(levelSum / cities.length / 5),
      _squash(levelMax / 10),
      for (var i = 0; i < 4; i++) _log(i < income.length ? income[i] : 0),
      state.diplomacyDeep ? DiplomacyOpinion.reputationOf(state, me) / 100 : 0,
    ];

    // Research.
    final ofEra = LegacyTechs.byEra[era - 1];
    final done = LegacyTechs.doneInEra(research.completed, era);
    final universities = v.buildingCount(BuildingType.university);
    out.addAll([
      era / 5,
      ofEra.isEmpty ? 1 : done / ofEra.length,
      universities == 0 ? 0 : min(1.0, research.busyCount / universities),
      for (final line in MasteryLine.values) _squash((research.mastery[line] ?? 0) / 10),
    ]);

    // Military.
    final ranks = VeteranRules.armyRanks(state, me).total;
    var towers = 0, towerLevels = 0;
    for (final b in v.myBuildings) {
      if (b.type == BuildingType.defensiveTower) {
        towers++;
        towerLevels += b.level;
      }
    }
    out.addAll([
      ranks.share(UnitRank.veteran),
      ranks.share(UnitRank.elite),
      _squash(towers / 20),
      towers == 0 ? 0 : _squash(towerLevels / towers / 10),
      _log(v.armyPower),
    ]);

    // Trend.
    final past = _past(state, me);
    final now = state.history.isEmpty ? null : state.history.last.players[me];
    var best = 0;
    for (final id in rivals) {
      best = max(best, _statsNow(state, id)?.score ?? 0);
    }
    out.addAll([
      past == null || now == null ? 0 : _squash((now.cities - past.cities) / 3),
      past == null || now == null ? 0 : _ratio(now.army, past.army),
      past == null || now == null ? 0 : _ratio(now.score, past.score),
      _ratio(best, total),
    ]);

    // Map and events.
    final centres = [for (final c in cities.take(4)) c.position];
    var free = 0, sampled = 0;
    for (final c in centres) {
      for (var dx = -12; dx <= 12; dx += 6) {
        for (var dy = -12; dy <= 12; dy += 6) {
          final p = Position(x: c.x + dx, y: c.y + dy);
          if (!state.map.isValidPosition(p)) continue;
          sampled++;
          if (state.map.getTile(p).type == TileType.grass && state.getBuildingAt(p) == null) free++;
        }
      }
    }
    var reachable = 0;
    for (final id in rivals) {
      final gap = _cityPair(v, id);
      if (gap != null && _waterBetween(state, gap.$1, gap.$2) == 0) reachable++;
    }
    final coming = EventRules.upcoming(state, me);
    double announced(EventKind kind) => coming.any((f) => f.kind == kind && f.happens) ? 1 : 0;
    out.addAll([
      sampled == 0 ? 0 : free / sampled,
      _water(state, centres),
      rivals.isEmpty ? 0 : reachable / rivals.length,
      announced(EventKind.plague),
      announced(EventKind.drought),
      announced(EventKind.flood),
      state.eventFrequency.isOn && EventRules.activeFor(state, me).isNotEmpty ? 1 : 0,
      state.eventFrequency.isOn && EventRules.visibleSites(state, me).isNotEmpty ? 1 : 0,
    ]);

    // Options.
    out.addAll([
      state.fogOfWar ? 1 : 0,
      state.eventFrequency.isOn ? 1 : 0,
      state.diplomacyDeep ? 1 : 0,
    ]);
    assert(out.length == size, 'empire features: ${out.length} numbers, not $size');
    return out;
  }
}

/// The closest pair of my city and a known city of [rival].
(Position, Position)? _cityPair(AiView v, String rival) {
  (Position, Position)? best;
  var gap = 1 << 30;
  for (final theirs in v.citiesOf(rival)) {
    for (final mine in v.myCities) {
      final d = mine.position.manhattanDistance(theirs.position);
      if (d < gap) {
        gap = d;
        best = (mine.position, theirs.position);
      }
    }
  }
  return best;
}

/// The description of one rival.
class RivalFeatures {
  RivalFeatures._();

  static const int size = 45;

  /// Where [status] sits among the numbers of [encode] (war, pact, alliance).
  static const int status = 28;

  /// The strength of [rival]'s army as [me] knows it: what it sees, or with
  /// fog of war also what it remembers of an earlier sight.
  static double knownStrength(GameState state, String me, String rival, Sightings seen) {
    var visible = 0.0;
    for (final u in state.units) {
      if (u.ownerID == rival && u.isCombatUnit && u.type != UnitType.commander) visible += AiView.powerOf(state, u);
    }
    if (!state.fogOfWar) return visible;
    return max(visible, seen.byRival[rival]?.strengthAt(state.turn) ?? 0);
  }

  static List<double> encode(GameState state, String me, String rival, Sightings seen, {String? ruleTarget}) {
    final v = AiView(state, me);
    final d = state.diplomacy;
    final theirs = _statsNow(state, rival);
    final mine = _statsNow(state, me);
    final past = _past(state, rival);
    final rivals = _rivals(state, me);
    final knows = EraRules.visibleRivals(state, me).contains(rival);
    final myEra = LegacyTechs.eraOf(state.researchOf(me).completed);

    final out = <double>[
      // Standing.
      _log(theirs?.score ?? 0),
      _scoreRank(state, rival),
      _squash((theirs?.cities ?? 0) / 10),
      _squash(((theirs?.cities ?? 0) - (mine?.cities ?? 0)) / 5),
      _log(theirs?.production ?? 0),
      past == null || theirs == null ? 0 : _ratio(theirs.score, past.score),
      past == null || theirs == null ? 0 : _squash((theirs.cities - past.cities) / 3),
      knows ? (LegacyTechs.eraOf(state.researchOf(rival).completed) - myEra) / 4 : 0,
    ];

    // Military, from what is in sight.
    final units = [
      for (final u in state.units)
        if (u.ownerID == rival && u.isCombatUnit && u.type != UnitType.commander) u,
    ];
    final lines = <MasteryLine, int>{};
    var veterans = 0;
    for (final u in units) {
      final line = MasteryRules.lineOf(u.type);
      if (line != null) lines[line] = (lines[line] ?? 0) + 1;
      if (VeteranRules.rankOf(u) != UnitRank.recruit) veterans++;
    }
    double share(List<MasteryLine> which) =>
        units.isEmpty ? 0 : which.fold(0, (a, l) => a + (lines[l] ?? 0)) / units.length;
    final strength = knownStrength(state, me, rival, seen);
    var walls = 0;
    for (final b in state.buildings) {
      if (b.ownerID == rival && (b.type == BuildingType.defensiveTower || b.type == BuildingType.wall)) walls++;
    }
    out.addAll([
      _log(strength),
      _ratio(strength, v.armyPower),
      _squash(units.length / 30),
      share(const [MasteryLine.infantry, MasteryLine.cavalry, MasteryLine.armour]),
      share(const [MasteryLine.ranged]),
      share(const [MasteryLine.siege]),
      share(const [MasteryLine.air]),
      share(const [MasteryLine.navy]),
      units.isEmpty ? 0 : veterans / units.length,
      _squash(walls / 20),
    ]);

    // Where its troops stand.
    final pair = _cityPair(v, rival);
    final theirCities = v.citiesOf(rival);
    var atMine = 0.0, between = 0.0, atHome = 0.0;
    for (final u in units) {
      var toMine = 1 << 20, toTheirs = 1 << 20;
      for (final c in v.myCities) {
        toMine = min(toMine, c.position.manhattanDistance(u.position));
      }
      for (final c in theirCities) {
        toTheirs = min(toTheirs, c.position.manhattanDistance(u.position));
      }
      final power = AiView.powerOf(state, u);
      if (toMine <= 8) {
        atMine += power;
      } else if (toTheirs <= 8) {
        atHome += power;
      } else {
        between += power;
      }
    }
    final last = seen.byRival[rival];
    out.addAll([
      pair == null ? 1 : min(1.0, pair.$1.manhattanDistance(pair.$2) / 80),
      _ratio(atMine, v.armyPower / 4),
      _ratio(between, v.armyPower / 4),
      _ratio(atHome, v.armyPower / 4),
      last == null ? 1 : min(1.0, last.distance / 80),
      last == null ? 0 : _squash((last.previousDistance - last.distance) / 5),
      pair == null ? 0 : _waterBetween(state, pair.$1, pair.$2),
    ]);

    // Sight.
    out.addAll([
      units.isEmpty ? 0 : 1,
      last == null ? 1 : min(1.0, (state.turn - last.turn) / 100),
      last == null ? 0 : _log(last.strength),
    ]);

    // Relation.
    final relation = d.relation(me, rival);
    final deep = state.diplomacyDeep;
    final techsOfTheirs = knows ? state.researchOf(rival).completed : const <String>{};
    final myTechs = state.researchOf(me).completed;
    bool warBetween(String a, String b) => DiplomacyRules.atWar(state, a, b);
    final enemies = [for (final id in rivals) if (id != rival && warBetween(me, id)) id];
    final allies = d.alliesOf(me);
    assert(out.length == status);
    out.addAll([
      relation.status == DiplomaticStatus.war ? 1 : 0,
      relation.status == DiplomaticStatus.pact ? 1 : 0,
      relation.status == DiplomaticStatus.alliance ? 1 : 0,
      min(1.0, (state.turn - relation.since) / 200),
      deep ? DiplomacyOpinion.of(state, rival, me).value / 100 : 0,
      deep ? DiplomacyOpinion.reputationOf(state, rival) / 100 : 0,
      d.traitors.contains(rival) ? 1 : 0,
      _squash(d.deals.where((x) => x.involves(me) && x.involves(rival) && x.until >= state.turn).length / 2),
      d.proposals.any((p) => p.from == rival && p.to == me) ? 1 : 0,
      _squash(LegacyTechs.missingIn(techsOfTheirs, myTechs) / 5),
      knows ? _squash(LegacyTechs.missingIn(myTechs, techsOfTheirs) / 5) : 0,
      enemies.any((e) => warBetween(rival, e)) ? 1 : 0,
      allies.any((a) => a != rival && warBetween(rival, a)) ? 1 : 0,
      ruleTarget == rival ? 1 : 0,
    ]);

    // Compared.
    var stronger = 0;
    for (final id in rivals) {
      if (id != rival && knownStrength(state, me, id, seen) > strength) stronger++;
    }
    out.addAll([
      _squash(rivals.where((id) => warBetween(me, id)).length / 2),
      _scoreRank(state, me),
      rivals.length <= 1 ? 0 : stronger / (rivals.length - 1),
    ]);
    assert(out.length == size, 'rival features: ${out.length} numbers, not $size');
    return out;
  }
}
