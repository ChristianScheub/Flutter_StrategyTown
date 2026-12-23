import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';

/// What happened to the player when a round ended (not what the computer logic
/// did): research finished, units promoted, an era reached. Pure.
class RoundNews {
  final List<String> researchDone;
  final int veterans, elites;

  /// "III" when an era was reached, else null.
  final String? era;

  const RoundNews({this.researchDone = const [], this.veterans = 0, this.elites = 0, this.era});

  bool get isEmpty => researchDone.isEmpty && veterans == 0 && elites == 0 && era == null;

  /// What the end of the round brought to [me]: the game just before the round
  /// ended ([before]) and just after ([after]).
  static RoundNews between(GameState before, GameState after, String me) {
    String tech(String id) => TechTree.standard.byId(id)?.name ?? id;
    final done = after.researchOf(me).completed.difference(before.researchOf(me).completed);
    final promos = [for (final p in VeteranRules.promotionsOf(after, before.turn)) if (p.owner == me) p];
    final eraBefore = EraRules.eraOf(before, me), eraAfter = EraRules.eraOf(after, me);
    return RoundNews(
      researchDone: [for (final id in done) tech(id)]..sort(),
      veterans: promos.where((p) => p.rank == UnitRank.veteran).length,
      elites: promos.where((p) => p.rank == UnitRank.elite).length,
      era: eraAfter > eraBefore ? EraRules.romanOf(eraAfter) : null,
    );
  }
}

/// What the computer logic did for the player in one round, worked out from the
/// game before and after it: only what happened, not why. Pure.
class RoundDigest {
  final int round;

  /// The first round of a digest that sums several rounds (null: just [round]).
  final int? fromRound;

  /// What the end of the round brought (research finished, promotions, an era).
  final RoundNews news;

  /// Units trained, by unit name.
  final Map<String, int> trained;

  /// Buildings built, by building name.
  final Map<String, int> built;

  /// Names of the technologies started and finished.
  final List<String> researchStarted;
  final List<String> researchDone;

  /// How many of the player's units changed place.
  final int moved;

  /// Units of the player lost, and units of others gone from the map.
  final int lost;
  final int enemiesGone;

  /// Cities of the player before and after.
  final int citiesBefore, citiesAfter;

  /// Changes of relations: "Rival 1: peace → war".
  final List<String> diplomacy;

  /// Resource change over the turn (after minus before).
  final Map<ResourceType, int> resources;

  /// Fighters of others standing near the player's cities, by owner name.
  final Map<String, int> threats;

  const RoundDigest({
    required this.round,
    this.fromRound,
    this.news = const RoundNews(),
    this.trained = const {},
    this.built = const {},
    this.researchStarted = const [],
    this.researchDone = const [],
    this.moved = 0,
    this.lost = 0,
    this.enemiesGone = 0,
    this.citiesBefore = 0,
    this.citiesAfter = 0,
    this.diplomacy = const [],
    this.resources = const {},
    this.threats = const {},
  });

  /// How near (tiles) a fighter of another player counts as a threat to a city.
  static const int nearCity = 6;

  /// "'Round 92'" or "'Rounds 92–96'".
  String get title => fromRound == null || fromRound == round
      ? tr('digestLines:digestRound', args: {'round': round})
      : tr('digestLines:digestRounds', args: {'from': fromRound!, 'to': round});

  /// How many rounds the digest sums up.
  int get rounds => fromRound == null ? 1 : round - fromRound! + 1;

  RoundDigest withNews(RoundNews n) => RoundDigest(
        round: round,
        fromRound: fromRound,
        news: n,
        trained: trained,
        built: built,
        researchStarted: researchStarted,
        researchDone: researchDone,
        moved: moved,
        lost: lost,
        enemiesGone: enemiesGone,
        citiesBefore: citiesBefore,
        citiesAfter: citiesAfter,
        diplomacy: diplomacy,
        resources: resources,
        threats: threats,
      );

  /// Several rounds in one digest: the sums, the research of all of them, the
  /// cities from the first to the last, the threats of the last.
  static RoundDigest combine(List<RoundDigest> all) {
    if (all.length == 1) return all.first;
    Map<String, int> sum(Map<String, int> Function(RoundDigest) f) {
      final out = <String, int>{};
      for (final d in all) {
        f(d).forEach((k, v) => out[k] = (out[k] ?? 0) + v);
      }
      return out;
    }

    final res = <ResourceType, int>{};
    for (final d in all) {
      d.resources.forEach((k, v) => res[k] = (res[k] ?? 0) + v);
    }
    List<String> uniq(Iterable<String> l) => {...l}.toList();
    return RoundDigest(
      round: all.last.round,
      fromRound: all.first.fromRound ?? all.first.round,
      news: RoundNews(
        researchDone: uniq(all.expand((d) => d.news.researchDone)),
        veterans: all.fold(0, (a, d) => a + d.news.veterans),
        elites: all.fold(0, (a, d) => a + d.news.elites),
        era: all.map((d) => d.news.era).whereType<String>().lastOrNull,
      ),
      trained: sum((d) => d.trained),
      built: sum((d) => d.built),
      researchStarted: uniq(all.expand((d) => d.researchStarted)),
      researchDone: uniq(all.expand((d) => d.researchDone)),
      moved: all.fold(0, (a, d) => a + d.moved),
      lost: all.fold(0, (a, d) => a + d.lost),
      enemiesGone: all.fold(0, (a, d) => a + d.enemiesGone),
      citiesBefore: all.first.citiesBefore,
      citiesAfter: all.last.citiesAfter,
      diplomacy: all.expand((d) => d.diplomacy).toList(),
      resources: res,
      threats: all.last.threats,
    );
  }

  bool get isEmpty =>
      news.isEmpty &&
      trained.isEmpty &&
      built.isEmpty &&
      researchStarted.isEmpty &&
      researchDone.isEmpty &&
      moved == 0 &&
      lost == 0 &&
      enemiesGone == 0 &&
      citiesBefore == citiesAfter &&
      diplomacy.isEmpty;

  /// What changed for [me] between [before] and [after].
  static RoundDigest between(GameState before, GameState after, String me) {
    String unitName(UnitType t) => UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: '').spec.name;
    // Only my units and buildings can be trained or built: their ids are looked up in the state before, so that no
    // map or set of everything on the map is made each round.
    final myUnitIds = {for (final u in after.units) if (u.ownerID == me) u.id};
    final knownUnits = {for (final u in before.units) if (myUnitIds.contains(u.id)) u.id: u};
    final trained = <String, int>{};
    var moved = 0;
    for (final u in after.units) {
      if (u.ownerID != me) continue;
      final was = knownUnits[u.id];
      if (was == null) {
        trained[unitName(u.type)] = (trained[unitName(u.type)] ?? 0) + 1;
      } else if (was.position != u.position) {
        moved++;
      }
    }
    final afterIds = {for (final u in after.units) u.id};
    final lost = before.units.where((u) => u.ownerID == me && !afterIds.contains(u.id)).length;
    final enemiesGone = before.units.where((u) => u.ownerID != me && !afterIds.contains(u.id)).length;

    // My buildings that did not stand before, whoever held them then (a captured one was not built).
    final newIds = {for (final b in after.buildings) if (b.ownerID == me) b.id};
    for (final b in before.buildings) {
      newIds.remove(b.id);
    }
    final built = <String, int>{};
    for (final b in after.buildings) {
      if (b.ownerID == me && newIds.contains(b.id)) {
        final name = BuildingSpecs.of(b.type).name;
        built[name] = (built[name] ?? 0) + 1;
      }
    }

    String tech(String id) => TechTree.standard.byId(id)?.name ?? id;
    final r0 = before.researchOf(me), r1 = after.researchOf(me);
    final startedIds = {for (final a in r1.active.values) a.techId}..removeAll({for (final a in r0.active.values) a.techId});
    final doneIds = r1.completed.difference(r0.completed);

    final diplomacy = <String>[];
    for (final other in after.playerManager.playerIds) {
      if (other == me) continue;
      final a = before.diplomacy.status(me, other), b = after.diplomacy.status(me, other);
      if (a != b) {
        diplomacy.add(tr('digestLines:relation',
            args: {'name': after.playerManager.getPlayer(other)?.name ?? other, 'from': a.name, 'to': b.name}));
      }
    }

    final resources = <ResourceType, int>{};
    final rb = before.getPlayerResources(me), ra = after.getPlayerResources(me);
    for (final t in ResourceType.values) {
      final d = ra.getAmount(t) - rb.getAmount(t);
      if (d != 0) resources[t] = d;
    }

    final cities = [
      for (final b in after.buildings)
        if (b.ownerID == me && b.type == BuildingType.cityCenter) b.position,
    ];
    final threats = <String, int>{};
    for (final u in after.units) {
      if (u.ownerID == me || !u.isCombatUnit) continue;
      if (after.diplomacy.status(me, u.ownerID) != DiplomaticStatus.war) continue;
      if (cities.any((c) => c.manhattanDistance(u.position) <= nearCity)) {
        final name = after.playerManager.getPlayer(u.ownerID)?.name ?? u.ownerID;
        threats[name] = (threats[name] ?? 0) + 1;
      }
    }

    return RoundDigest(
      round: before.turn,
      trained: trained,
      built: built,
      researchStarted: [for (final id in startedIds) tech(id)]..sort(),
      researchDone: [for (final id in doneIds) tech(id)]..sort(),
      moved: moved,
      lost: lost,
      enemiesGone: enemiesGone,
      citiesBefore: before.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter).length,
      citiesAfter: cities.length,
      diplomacy: diplomacy,
      resources: resources,
      threats: threats,
    );
  }

  /// The digest as readable lines, grouped per area (what only).
  List<(String, String)> lines() {
    String list(Map<String, int> m) =>
        m.entries.map((e) => tr('digestLines:countItem', args: {'count': e.value, 'name': e.key})).join(', ');
    return [
      if (trained.isNotEmpty) (tr('digestLines:areaTraining'), list(trained)),
      if (built.isNotEmpty) (tr('digestLines:areaBuilding'), list(built)),
      if (researchStarted.isNotEmpty || researchDone.isNotEmpty || news.researchDone.isNotEmpty)
        (
          tr('digestLines:areaResearch'),
          [
            if (researchStarted.isNotEmpty)
              tr('digestLines:researchStarted', args: {'list': researchStarted.join(', ')}),
            if ({...researchDone, ...news.researchDone}.isNotEmpty)
              tr('digestLines:researchFinished', args: {'list': {...researchDone, ...news.researchDone}.join(', ')}),
          ].join('; ')
        ),
      if (news.veterans > 0 || news.elites > 0)
        (
          tr('digestLines:areaPromotions'),
          [
            if (news.veterans > 0) tr('digestLines:toVeteran', args: {'count': news.veterans}),
            if (news.elites > 0) tr('digestLines:toElite', args: {'count': news.elites}),
          ].join(', ')
        ),
      if (news.era != null) (tr('digestLines:areaEra'), tr('digestLines:reachedEra', args: {'era': news.era!})),
      if (moved > 0 || lost > 0 || enemiesGone > 0)
        (
          tr('digestLines:areaArmy'),
          [
            if (moved > 0) tr('digestLines:unitsMoved', count: moved),
            if (lost > 0) tr('digestLines:lostCount', args: {'count': lost}),
            if (enemiesGone > 0) tr('digestLines:enemiesGone', args: {'count': enemiesGone}),
          ].join(', ')
        ),
      if (citiesBefore != citiesAfter) (tr('digestLines:areaCities'), '$citiesBefore → $citiesAfter'),
      if (diplomacy.isNotEmpty) (tr('digestLines:areaDiplomacy'), diplomacy.join('; ')),
    ];
  }
}
