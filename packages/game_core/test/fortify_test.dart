import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/fortify_module.dart';
import 'package:game_core/src/agents/rule_based/map_scan.dart';
import 'package:game_core/src/agents/rule_based/ring_planner.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';
const rival = 'player';

Tile grass(int x, int y) => Tile(position: pos(x, y), type: TileType.grass);

GameState world({
  Tile Function(int, int)? tileAt,
  int architects = 4,
  List<Building> more = const [],
  int turn = 60,
}) {
  final at = tileAt ?? grass;
  final buildings = [
    Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
    Building.create(BuildingType.cityCenter, pos(50, 0), ownerID: rival),
    // The economy gate: a farm, a lumber camp and a mine.
    Building.create(BuildingType.farm, pos(-8, 8), ownerID: me),
    Building.create(BuildingType.lumberCamp, pos(-8, 10), ownerID: me),
    Building.create(BuildingType.mine, pos(-8, 12), ownerID: me),
    ...more,
  ];
  final built = {for (final b in buildings) b.position};
  final tiles = [
    for (var x = -40; x <= 70; x++)
      for (var y = -40; y <= 40; y++) built.contains(pos(x, y)) ? at(x, y).copyWith(hasBuilding: true) : at(x, y),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap(seed: 1).withTiles(tiles),
        units: [
          for (var i = 0; i < architects; i++) UnitFactory.createUnit(UnitType.architect, pos(i, 1), ownerID: me),
        ],
        buildings: buildings,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: turn,
        research: {me: PlayerResearch(completed: TechTree.standard.technologies.where((t) => t.id != ResearchRules.victoryTech).map((t) => t.id).toSet())},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}

GameState round(GameState s, AiMemory mem) {
  s = s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
  mem.homeBusy.clear();
  final session = AgentSession(s, me);
  final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.mediumEnhanced.profile);
  FortifyModule(session, mem, plan).run();
  return session.state;
}

List<Building> mine(GameState s, BuildingType t) => s.buildings.where((b) => b.ownerID == me && b.type == t).toList();

Building capital(GameState s) => s.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter && b.position == pos(0, 0));

List<Building> citiesOf(GameState s) => [for (final b in s.buildings) if (b.ownerID == me && b.type == BuildingType.cityCenter) b];

/// Rounds until [done] holds, or -1 after [limit].
(GameState, int) until(GameState s, AiMemory mem, bool Function(GameState) done, {int limit = 150}) {
  for (var i = 1; i <= limit; i++) {
    s = round(s, mem);
    if (done(s)) return (s, i);
  }
  return (s, -1);
}

void main() {
  setUp(() => GameRng.seed(1));

  test('a turtle walls in its capital: a ring that is closed on the map', () {
    final mem = AiMemory();
    final start = world();
    expect(RingPlanner.isClosed(start, me, [capital(start)]), isFalse);
    final (s, rounds) = until(start, mem, (s) => RingPlanner.isClosed(s, me, [capital(s)]));
    expect(rounds, greaterThan(0), reason: 'the ring is closed');
    expect(rounds, lessThanOrEqualTo(90));
    expect(mem.fort.closed, isNotEmpty);
    // Walkers of the enemy cannot reach the capital without breaking a wall.
    final probe = UnitFactory.createUnit(UnitType.soldierTroop, pos(40, 0), ownerID: rival);
    expect(PathFinder.path(s.copyWith(units: [probe]), probe, pos(0, 0)), isNull);
  });

  test('the ring follows the land: through a wood, round a field of stone, along a lake', () {
    Tile land(int x, int y) {
      if (x >= -12 && x <= -8 && y >= -3 && y <= 3) return Tile(position: pos(x, y), type: TileType.water);
      if (x >= 6 && x <= 8 && y >= -2 && y <= 2) {
        return Tile(position: pos(x, y), type: TileType.grass, resourceType: ResourceType.stone, resourceAmount: 20);
      }
      if (x.abs() + y.abs() > 3 && (x * 7 + y * 13) % 5 == 0) {
        return Tile(position: pos(x, y), type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: 30);
      }
      return grass(x, y);
    }

    final mem = AiMemory();
    final (s, rounds) = until(world(tileAt: land), mem, (s) => RingPlanner.isClosed(s, me, [capital(s)]));
    expect(rounds, greaterThan(0), reason: 'the ring is closed');
    // The wall lies on open grass where the land allows it.
    final walls = mine(s, BuildingType.wall);
    final onResources = walls.where((w) => s.map.getTile(w.position).resourceType != null || s.map.getTile(w.position).type == TileType.forest);
    expect(onResources.length, lessThan(walls.length ~/ 2 + 1));
  });

  test('farms and houses are no part of the wall', () {
    // A row of farms right where a ring would be cheapest.
    final farms = [for (var x = 5; x <= 8; x++) Building.create(BuildingType.farm, pos(x, 0), ownerID: me)];
    final mem = AiMemory();
    final (s, rounds) = until(world(more: farms), mem, (s) => RingPlanner.isClosed(s, me, [capital(s)]));
    expect(rounds, greaterThan(0));
    for (final f in farms) {
      expect(s.buildings.any((b) => b.position == f.position && b.type == BuildingType.wall), isFalse);
    }
  });

  test('towers come behind the closed wall and cover all of it', () {
    final mem = AiMemory();
    var (s, rounds) = until(world(), mem, (s) => RingPlanner.isClosed(s, me, [capital(s)]));
    expect(rounds, greaterThan(0));
    for (var i = 0; i < 40; i++) {
      s = round(s, mem);
    }
    final towers = mine(s, BuildingType.defensiveTower);
    expect(towers, isNotEmpty);
    expect(towers.length, lessThanOrEqualTo(RingPlanner.maxTowers));
    expect(RingPlanner.towerSites(s, me, [capital(s)]), isEmpty, reason: 'every wall is in reach of a tower');
    // A tower stands inside the wall, not in it.
    final walls = mine(s, BuildingType.wall);
    final wallNearest = walls.map((w) => w.position.manhattanDistance(pos(0, 0))).reduce((a, b) => a < b ? a : b);
    for (final t in towers) {
      expect(t.position.manhattanDistance(pos(0, 0)), lessThan(wallNearest + 1));
    }
  });

  test('cities near each other share a ring', () {
    final second = Building.create(BuildingType.cityCenter, pos(6, 2), ownerID: me);
    final mem = AiMemory();
    final (s, rounds) = until(world(more: [second]), mem, (s) {
      final cs = citiesOf(s).where((c) => c.position.x < 20).toList();
      return RingPlanner.isClosed(s, me, cs);
    });
    expect(rounds, greaterThan(0));
    expect(mem.fort.closed.values.any((r) => r.cities.length == 2), isTrue, reason: 'one ring for both');
    expect(mine(s, BuildingType.wall).length, lessThan(70));
  });

  test('the crew keeps to its ring and does not run about', () {
    var s = world(architects: 3);
    final mem = AiMemory();
    var far = 0;
    for (var i = 0; i < 60; i++) {
      s = round(s, mem);
      for (final u in s.units.where((u) => u.ownerID == me && u.type == UnitType.architect)) {
        final d = u.position.manhattanDistance(pos(0, 0));
        if (d > far) far = d;
      }
    }
    expect(far, lessThanOrEqualTo(RingPlanner.window(s, [capital(s)])));
    expect(mem.fort.crew.length, lessThanOrEqualTo(2), reason: 'one of three architects stays free for the front');
  });

  test('a turtle keeps a few rings, not one round every city', () {
    final others = [
      for (final (x, y) in const [(24, 0), (-24, 0), (0, 24), (0, -24), (24, 24), (-24, -24)])
        Building.create(BuildingType.cityCenter, pos(x, y), ownerID: me),
    ];
    final mem = AiMemory();
    var s = world(more: others, architects: 6);
    for (var i = 0; i < 260; i++) {
      s = round(s, mem);
    }
    expect(mem.fort.closed.length, inInclusiveRange(1, FortifyModule.maxRings));
    final enclosed = citiesOf(s).where((c) => RingPlanner.isClosed(s, me, [c])).length;
    expect(enclosed, lessThan(citiesOf(s).length), reason: 'not every city has a ring');
  });

  test('a wall that falls is built again', () {
    final mem = AiMemory();
    var (s, rounds) = until(world(), mem, (s) => RingPlanner.isClosed(s, me, [capital(s)]));
    expect(rounds, greaterThan(0));
    final gone = mine(s, BuildingType.wall).take(2).toList();
    s = s.copyWith(
      buildings: [for (final b in s.buildings) if (!gone.contains(b)) b],
      map: s.map.withTiles([for (final b in gone) s.map.getTile(b.position).copyWith(hasBuilding: false)]),
    );
    expect(RingPlanner.isClosed(s, me, [capital(s)]), isFalse);
    final (healed, again) = until(s, mem, (s) => RingPlanner.isClosed(s, me, [capital(s)]), limit: 60);
    expect(again, greaterThan(0), reason: 'closed again');
    expect(healed.buildings.length, greaterThanOrEqualTo(s.buildings.length));
  });

  test('a city that cannot be walled in is left alone, not walled in pieces', () {
    // A strip of land with the land of another player all along it.
    final theirs = [for (var x = 6; x <= 60; x += 5) Building.create(BuildingType.cityCenter, pos(x, 0), ownerID: rival)];
    Tile strip(int x, int y) => y == 0 ? grass(x, y) : Tile(position: pos(x, y), type: TileType.water);
    final mem = AiMemory();
    var s = world(tileAt: strip, more: theirs);
    // The strip is closed by water north and south; east it is rival land, west it is open: no ring can be had.
    for (var i = 0; i < 60; i++) {
      s = round(s, mem);
    }
    expect(mine(s, BuildingType.wall), isEmpty, reason: 'no stub of a wall');
    expect(mem.fort.failedUntil, isNotEmpty);
  });

  test('walls leave the economy a reserve', () {
    var s = world();
    var res = s.getPlayerResources(me);
    for (final t in ResourceType.values) {
      res = res.add(t, -4950);
    }
    s = s.updatePlayerResources(me, res);
    final mem = AiMemory();
    for (var i = 0; i < 30; i++) {
      s = round(s, mem);
    }
    for (final e in FortifyModule.reserve.entries) {
      expect(s.getPlayerResources(me).getAmount(e.key), greaterThanOrEqualTo(e.value));
    }
  });

  test('own walls do not block own units', () {
    var s = world();
    final mem = AiMemory();
    for (var i = 0; i < 60; i++) {
      s = round(s, mem);
    }
    final u = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 1), ownerID: me);
    final wall = mine(s, BuildingType.wall).first;
    expect(MapScan(s).blockedFor(u, wall.position), isFalse);
  });

  for (final level in [AiDifficulty.mediumEnhanced, AiDifficulty.hard]) {
    test('${level.name} with a chosen turtle doctrine (adaptive style) walls itself in', () {
      final profile = level.profile.copyWith(fixedDoctrine: 'turtle');
      expect(profile.style, StyleMode.adaptive);
      var s = world();
      final agent = RuleBasedAgent(profile: profile);
      for (var i = 0; i < 120; i++) {
        s = s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
        final session = AgentSession(s, me);
        agent.playTurn(session);
        s = session.state;
      }
      expect(mine(s, BuildingType.wall).length, greaterThanOrEqualTo(5));
    });
  }
}
