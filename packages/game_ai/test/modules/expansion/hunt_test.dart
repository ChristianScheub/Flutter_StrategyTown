import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/hunt.dart' show me, pos, rival;
import 'package:test/test.dart';

import '../../support/hunt.dart' show hunt, planOf, world;

void main() {
  setUp(() => GameRng.seed(1));
  tearDown(AiExperiment.off.clear);

  test('a rival behind narrow water: an architect builds a bridge of dams over free water up to its shore', () {
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    // The rival's city at x 9 holds land from x 4: the water at x 2..3 is free.
    var s = world(units: [architect], rivalX: 9);
    final mem = AiMemory();
    final bridge = <Position>{};
    for (var round = 0; round < 3; round++) {
      s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
      s = hunt(s, mem);
      bridge.addAll(s.buildings.where((b) => b.type == BuildingType.dam && b.ownerID == me).map((d) => d.position));
    }
    expect(bridge, {pos(2, 0), pos(3, 0)});
    expect(Territory.of(s).ownerAt(pos(3, 0)), me);
  });

  test('water that the rival claims is no way over: the bridge goes where the water is free, never into its land', () {
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    // The city at x 8 holds land from x 3 (at y 0): the straight crossing (2,0),(3,0) ends in its land, nobody builds there.
    var s = world(units: [architect]);
    final mem = AiMemory();
    for (var round = 0; round < 4; round++) {
      s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
      s = hunt(s, mem);
    }
    final dams = s.buildings.where((b) => b.type == BuildingType.dam).map((d) => d.position).toSet();
    expect(dams, isNotEmpty);
    expect(dams.contains(pos(3, 0)), isFalse);
    expect(dams.every((p) => Territory.of(s).ownerAt(p) == me), isTrue, reason: 'every dam stands on land of the builder');
    expect(Territory.of(s).ownerAt(pos(3, 0)), rival);
  });

  test('a crossing that the rival\'s land has grown over is dropped, not built at for ever', () {
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    var s = world(units: [architect], rivalX: 9);
    final mem = AiMemory();
    s = hunt(s, mem); // the crossing (3,0),(2,0) is free: the first dam goes up
    expect(s.buildings.where((b) => b.type == BuildingType.dam).map((d) => d.position), [pos(2, 0)]);
    // A tower of the rival now holds the next tile of the crossing.
    s = s.copyWith(
      buildings: [...s.buildings, Building.create(BuildingType.defensiveTower, pos(4, 0), ownerID: rival)],
      units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)],
    );
    expect(Territory.of(s).ownerAt(pos(3, 0)), rival);
    s = hunt(s, mem);
    expect(s.buildings.where((b) => b.type == BuildingType.dam).map((d) => d.position), [pos(2, 0)]);
    expect(mem.hunt.bridge, isEmpty, reason: 'the crossing is given up until the next look');
  });

  test('switched off, the hunt does nothing', () {
    AiExperiment.off.add(HuntModule.name);
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    final s = world(units: [architect]);
    expect(identical(hunt(s, AiMemory()), s), isTrue);
  });

  test('a rival city that can be walked to is left to the army', () {
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    final s = world(units: [architect], island: false);
    expect(identical(hunt(s, AiMemory()), s), isTrue);
  });

  test('a player that plays to win asks research for the steps to a transport boat', () {
    final s = world().copyWith(research: {me: PlayerResearch(completed: const {'tools'})});
    Set<String> asked(AiDifficulty level) {
      final mem = AiMemory();
      final session = PlayerSession(s, me);
      HuntModule(TurnContext.forPlan(session, mem, AiPlan.decide(AiView(s, me), AiMemory(), level.profile))).run();
      return mem.hunt.urgentTechs;
    }

    expect(asked(AiDifficulty.hardRules), containsAll(['sawmilling', 'seafaring', 'forestry', 'shipbuilding']));
    expect(asked(AiDifficulty.medium), isNot(contains('shipbuilding')), reason: 'Medium plays as before');
  });

  test('with fog a walker looks at the land in sight of the shore while a boat is prepared for the land beyond', () {
    // My land, a sea, one island in sight of my shore and one far out.
    var map = TileMap(seed: 1);
    map = map.withTiles([
      for (var x = -60; x <= 80; x++)
        for (var y = -60; y <= 60; y++)
          Tile(
              position: pos(x, y),
              type: (x >= -30 && x <= 0 && y.abs() <= 20) || (x >= 4 && x <= 6 && y.abs() <= 1) || (x >= 30 && x <= 34 && y.abs() <= 2)
                  ? TileType.grass
                  : TileType.water),
    ]);
    final base = world();
    final known = base.researchOf(me).completed.where((t) => !t.startsWith('agi')).toSet();
    final s = base.copyWith(map: map, fogOfWar: true, research: {me: PlayerResearch(completed: known)}, buildings: [
      Building.create(BuildingType.cityCenter, pos(-5, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(32, 0), ownerID: rival),
    ]);

    AiMemory after({bool together = true}) {
      if (!together) AiExperiment.offFor['seaScout'] = {me};
      final mem = AiMemory();
      final session = PlayerSession(s, me);
      HuntModule(TurnContext.forPlan(session, mem, planOf(s))).run();
      AiExperiment.offFor.clear();
      return mem;
    }

    final mem = after();
    // My shore is at x 0 (and x -30): 8 tiles from it is as far as a walker sees.
    bool fromShore(Position p) => p.x <= 8 && p.x >= -38;
    expect(fromShore(mem.hunt.peek!), isTrue, reason: 'the walker takes what it can see from the shore');
    expect(fromShore(mem.hunt.search!), isFalse, reason: 'the boat takes what lies beyond');
    expect(mem.hunt.goal, mem.hunt.search);
    AiMemory medium() {
      final mem = AiMemory();
      final session = PlayerSession(s, me);
      HuntModule(TurnContext.forPlan(session, mem, AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.medium.profile))).run();
      return mem;
    }

    expect(medium().hunt.peek, isNull, reason: 'Medium looks at one place at a time, as before');
    final before = after(together: false);
    expect(before.hunt.peek, isNull, reason: 'without seaScout there is only one place to look at a time');
  });

  test('a search builds a bridge only near home, to a far crossing it sails instead', () {
    // My land and a land beyond a strait three wide in one sea; it reaches too deep to be seen from the shore.
    var map = TileMap(seed: 1);
    map = map.withTiles([
      for (var x = -60; x <= 80; x++)
        for (var y = -60; y <= 60; y++)
          Tile(
              position: pos(x, y),
              type: y.abs() <= 20 && ((x >= -30 && x <= 0) || (x >= 4 && x <= 40)) ? TileType.grass : TileType.water),
    ]);
    final base = world();
    final known = base.researchOf(me).completed.where((t) => !t.startsWith('agi')).toSet();
    AiMemory run(int cityX) {
      final s = base.copyWith(map: map, fogOfWar: true, research: {
        me: PlayerResearch(completed: known)
      }, buildings: [
        Building.create(BuildingType.cityCenter, pos(cityX, 0), ownerID: me),
        Building.create(BuildingType.cityCenter, pos(40, 0), ownerID: rival),
      ]);
      final mem = AiMemory();
      HuntModule(TurnContext.forPlan(PlayerSession(s, me), mem, planOf(s))).run();
      return mem;
    }

    final near = run(-5), far = run(-28);
    expect(near.hunt.bridge, isNotEmpty);
    expect(near.hunt.water, isNull, reason: 'the bridge is built, no port is looked for');
    expect(far.hunt.bridge, isNotEmpty);
    expect(far.hunt.water, isNotNull, reason: 'the far crossing is left: a port is prepared');
  });
}
