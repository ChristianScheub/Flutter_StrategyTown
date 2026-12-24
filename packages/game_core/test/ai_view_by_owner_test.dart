import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:test/test.dart';

import 'support/games.dart';

/// [AiView] answers what it knows about one player (where to attack it, its cities, its fighters, its barracks) from the
/// enemy lists grouped by owner. The answers must be those of a look through the whole lists, which is written out here
/// as the reference, for every player, in a planning view and in one of the wars only, on real games and on random ones.

List<Building> _cities(AiView v, String owner) =>
    [for (final b in v.enemyBuildings) if (b.type == BuildingType.cityCenter && b.ownerID == owner) b];

Position? _target(AiView v, String owner, Position from) {
  Position nearest(Iterable<Position> ps) {
    var best = ps.first;
    for (final p in ps) {
      if (p.manhattanDistance(from) < best.manhattanDistance(from)) best = p;
    }
    return best;
  }

  // The own captured capital comes before all, and the capital of the owner counts as nearer.
  Position building(Iterable<Building> of) {
    final claim = CapitalRules.claimOf(v.state, v.me);
    final capital = v.enemyCapitalOf(owner);
    int away(Building b) => b.position.manhattanDistance(from) - (b.id == capital ? AiPlan.capitalBonus : 0);
    Building? best;
    for (final b in of) {
      if (claim != null && b.id == claim.cityId) return b.position;
      if (best == null || away(b) < away(best)) best = b;
    }
    return best!.position;
  }

  final buildings = v.enemyBuildings.where((b) => b.ownerID == owner).toList();
  for (final kind in [BuildingType.cityCenter, BuildingType.barracks]) {
    final of = buildings.where((b) => b.type == kind);
    if (of.isNotEmpty) return building(of);
  }
  if (buildings.isNotEmpty) return building(buildings);
  final fighters = v.enemyUnits.where((u) => u.ownerID == owner && u.isCombatUnit);
  return fighters.isEmpty ? null : nearest(fighters.map((u) => u.position));
}

int? _cityDistance(AiView v, String owner) {
  int? best;
  for (final mine in v.myBuildings.where((b) => b.type == BuildingType.cityCenter)) {
    for (final theirs in _cities(v, owner)) {
      final d = mine.position.manhattanDistance(theirs.position);
      if (best == null || d < best) best = d;
    }
  }
  return best;
}

/// How often something was found, so the comparison is not one of empty answers.
class _Found {
  var targets = 0, fighters = 0, barracks = 0, commanders = 0, distances = 0, fallbacks = 0;
}

void _compare(GameState state, String me, {required bool planning, required _Found found}) {
  final v = AiView(state, me, planning: planning);
  final why = 'me $me, planning $planning, turn ${state.turn}';

  expect(v.enemyOwners, {
    for (final b in v.enemyBuildings) b.ownerID,
    for (final u in v.enemyUnits) u.ownerID,
  }.toList(), reason: why);
  expect(v.enemyOwnersWithCities, {
    for (final b in v.enemyBuildings) b.ownerID,
    for (final u in v.enemyUnits)
      if (u.isCombatUnit) u.ownerID,
  }.toList(), reason: why);

  final froms = <Position>[
    for (final c in v.myCities.take(6)) c.position,
    for (final u in v.myUnits.take(4)) u.position,
    const Position(x: 0, y: 0),
  ];
  for (final owner in [...state.playerManager.playerIds, 'nobody']) {
    final of = '$why, owner $owner';
    expect(v.citiesOf(owner), _cities(v, owner), reason: of);
    final distance = v.cityDistanceTo(owner);
    expect(distance, _cityDistance(v, owner), reason: of);
    if (distance != null) found.distances++;
    for (final from in froms) {
      final target = v.attackTargetOf(owner, from);
      expect(target, _target(v, owner, from), reason: '$of from $from');
      if (target != null) found.targets++;
    }
    if (v.enemyBuildings.any((b) => b.ownerID == owner) &&
        !v.enemyBuildings.any(
            (b) => b.ownerID == owner && (b.type == BuildingType.cityCenter || b.type == BuildingType.barracks))) {
      found.fallbacks++;
    }

    final seen = v.visibleEnemyUnits.where((u) => u.ownerID == owner).toList();
    final fighters = seen.where((u) => u.isCombatUnit && u.type != UnitType.commander).toList();
    expect(v.seenFightersOf(owner), fighters, reason: of);
    found.fighters += fighters.length;
    expect(v.armySizeOf(owner), seen.where((u) => u.isCombatUnit).length, reason: of);
    expect(v.armyStrengthOf(owner),
        seen.where((u) => u.isCombatUnit).fold(0.0, (s, u) => s + AiView.powerOf(state, u)),
        reason: of);

    final barracks = v.anyVisibleEnemyBuilding((b) => b.ownerID == owner && b.type == BuildingType.barracks);
    expect(v.seesBarracksOf(owner), barracks, reason: of);
    if (barracks) found.barracks++;
    final commander = v.enemyUnits.any((u) => u.ownerID == owner && u.type == UnitType.commander);
    expect(v.hasCommander(owner), commander, reason: of);
    if (commander) found.commanders++;
  }
}

void _compareAll(GameState state, _Found found, {required bool fog}) {
  final real = state.copyWith(fogOfWar: fog);
  for (final id in real.playerManager.playerIds) {
    // What the player sees (with fog of war its own picture of the game, as an agent is given it).
    final seen = Perception.of(real, id);
    for (final planning in [false, true]) {
      _compare(seen, id, planning: planning, found: found);
    }
  }
}

/// A random world of [players] players: cities, barracks and other buildings, fighters, commanders and workers, with
/// some players lacking a city or barracks or any building, and random relations between them.
GameState _randomWorld(int seed, {int players = 12}) {
  final random = Random(seed);
  GameRng.seed(seed);
  final ids = [for (var i = 0; i < players; i++) 'p$i'];
  Position spot() => Position(x: random.nextInt(90), y: random.nextInt(90));
  const buildingTypes = [
    BuildingType.cityCenter,
    BuildingType.barracks,
    BuildingType.farm,
    BuildingType.defensiveTower,
  ];
  const unitTypes = [UnitType.soldierTroop, UnitType.archer, UnitType.commander, UnitType.farmer];
  final buildings = <Building>[];
  final units = <Unit>[];
  for (var i = 0; i < players; i++) {
    // Player i % 6 == 3 has no city, i % 6 == 4 neither city nor barracks, i % 6 == 5 no building at all.
    for (var n = random.nextInt(30); n > 0 && i % 6 != 5; n--) {
      final type = buildingTypes[random.nextInt(buildingTypes.length)];
      if ((i % 6 == 3 || i % 6 == 4) && type == BuildingType.cityCenter) continue;
      if (i % 6 == 4 && type == BuildingType.barracks) continue;
      buildings.add(Building.create(type, spot(), ownerID: ids[i]));
    }
    for (var n = random.nextInt(12); n > 0; n--) {
      units.add(UnitFactory.createUnit(unitTypes[random.nextInt(unitTypes.length)], spot(), ownerID: ids[i]));
    }
  }
  // The entries of one player do not stand together in a real list either.
  buildings.shuffle(random);
  units.shuffle(random);
  var diplomacy = GameState.empty().diplomacy;
  const statuses = [DiplomaticStatus.war, DiplomaticStatus.peace, DiplomaticStatus.pact, DiplomaticStatus.alliance];
  for (var a = 0; a < players; a++) {
    for (var b = a + 1; b < players; b++) {
      diplomacy = diplomacy.withRelation(
          ids[a], ids[b], Relation(statuses[random.nextInt(statuses.length)], since: 1));
    }
  }
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: ids.first,
    turn: 30,
    diplomacy: diplomacy,
    buildings: buildings,
    units: units,
  );
}

void main() {
  for (final fog in [false, true]) {
    test('the answers by owner are those of the whole lists, random worlds, fog $fog', () {
      final found = _Found();
      for (var seed = 1; seed <= 8; seed++) {
        _compareAll(_randomWorld(seed), found, fog: fog);
      }
      expect(found.targets, greaterThan(100));
      expect(found.fighters, greaterThan(100));
      expect(found.distances, greaterThan(50));
      expect(found.commanders, greaterThan(20));
      expect(found.barracks, greaterThan(0));
      expect(found.fallbacks, greaterThan(0));
    });

    test('the answers by owner are those of the whole lists in a game, round after round, fog $fog', () {
      final game = startAiOnly(players: 5, seed: 3);
      expect(game.ok, isTrue);
      final orchestrator = TurnOrchestrator();
      var state = game.live.copyWith(fogOfWar: fog);
      final found = _Found();
      for (var round = 1; round <= 90; round++) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state), recordRound: true);
        game.notifier.updateState(state);
        if (round % 30 == 0) _compareAll(state, found, fog: fog);
        if (state.isGameOver) break;
      }
      expect(found.targets, greaterThan(0));
      expect(found.distances, greaterThan(0));
      expect(found.fighters, greaterThan(0));
      expect(found.barracks, greaterThan(0));
      expect(found.commanders, greaterThan(0));
    });

    test('the answers by owner are those of the whole lists on the map of Europe, fog $fog', () {
      final game = startScenario(fog: fog);
      expect(game.ok, isTrue);
      final found = _Found();
      _compareAll(game.live, found, fog: fog);
      expect(found.targets, greaterThan(0));
      expect(found.distances, greaterThan(0));
    });
  }
}
