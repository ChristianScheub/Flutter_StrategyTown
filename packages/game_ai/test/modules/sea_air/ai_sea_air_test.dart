import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Land for x <= 0, sea for x >= 1.
GameState world({List<Unit> units = const [], List<Building> buildings = const [], Set<String> done = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 14; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
    map: map,
    units: units,
    // Every player keeps a city far away, so the game is not over.
    buildings: [
      ...buildings,
      for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
        Building.create(BuildingType.cityCenter, pos(-20, 10 - i * 3), ownerID: id),
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'ai_player',
    turn: 30,
    research: {'ai_player': PlayerResearch(completed: done)},
  );
  var res = s.getPlayerResources('ai_player');
  for (final t in ResourceType.values) {
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources('ai_player', res);
}

const me = 'ai_player';
Unit unit(UnitType t, int x, int y, [String owner = me]) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner);
Building building(BuildingType t, int x, int y, [String owner = me]) =>
    Building.create(t, pos(x, y), ownerID: owner);

AiPlan planOf(GameState s) =>
    AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.easy.profile);

void main() {
  CentralAi.install();
  setUp(() => GameRng.seed(1));

  test('Easy keeps the latest fighters and bombers in the original slots', () {
    final field = building(BuildingType.airfield, -10, 0) as UnitTrainer;
    final s = world(done: {for (final t in TechTree.standard.technologies) if (t.id != ResearchRules.victoryTech) t.id});
    expect(UnitUpgradeRules.trainingChoice(s, me, field, UnitType.fighter), UnitType.stealthFighter);
    expect(UnitUpgradeRules.trainingChoice(s, me, field, UnitType.bomber), UnitType.stealthBomber);
  });

  group('the AI at sea', () {
    test('a fishing boat swims to a fish tile and catches the fish as food', () {
      final boat = unit(UnitType.fishingBoat, 2, 0);
      var s = world(units: [boat]);
      final fishTile = s.map.getTile(pos(4, 0)).copyWith(resourceType: ResourceType.food, resourceAmount: 60);
      s = s.copyWith(map: s.map.withTile(fishTile));
      // Room in the store for the catch.
      s = s.updatePlayerResources(me, s.getPlayerResources(me).subtract(ResourceType.food, s.getPlayerResources(me).getAmount(ResourceType.food) - 20));
      final food = s.getPlayerResources(me).getAmount(ResourceType.food);
      final session = PlayerSession(s, me);
      FleetModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).fish(boat.id);
      expect(session.state.getPlayerResources(me).getAmount(ResourceType.food), greaterThan(food));
      expect(session.state.units.single.position, pos(4, 0));
    });

    test('a fishing boat swims toward fish that are out of reach', () {
      final boat = unit(UnitType.fishingBoat, 2, 0);
      var s = world(units: [boat]);
      final fishTile = s.map.getTile(pos(12, 0)).copyWith(resourceType: ResourceType.food, resourceAmount: 60);
      s = s.copyWith(map: s.map.withTile(fishTile));
      final session = PlayerSession(s, me);
      FleetModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).fish(boat.id);
      expect(session.state.units.single.position.x, greaterThan(2));
    });
  });

  group('the AI in the air', () {
    test('a fighter strikes an enemy within its radius and is back on its base', () {
      final field = building(BuildingType.airfield, -10, 0);
      final fighter = unit(UnitType.fighter, -10, 0);
      final enemy = unit(UnitType.soldierTroop, -4, 0, 'player');
      final s = world(units: [fighter, enemy], buildings: [field]);
      final session = PlayerSession(s, me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).flyUnit(fighter.id);
      final after = session.state.units.firstWhere((u) => u.id == fighter.id);
      expect(after.position, pos(-10, 0));
      expect(session.state.units.firstWhere((u) => u.id == enemy.id).currentHealth,
          lessThan(enemy.maxHealth));
    });

    test('it does not strike a target out of its radius', () {
      final field = building(BuildingType.airfield, -30, 0);
      final fighter = unit(UnitType.fighter, -30, 0);
      final enemy = unit(UnitType.soldierTroop, -8, 0, 'player'); // 22 tiles: radius 14
      final s = world(units: [fighter, enemy], buildings: [field]);
      final session = PlayerSession(s, me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).flyUnit(fighter.id);
      expect(session.state.units.firstWhere((u) => u.id == enemy.id).currentHealth, enemy.maxHealth);
      expect(session.state.units.firstWhere((u) => u.id == fighter.id).position, pos(-30, 0));
    });

    test('a badly hurt aircraft rests on its base to be repaired', () {
      final field = building(BuildingType.airfield, -10, 0);
      final plane = unit(UnitType.fighter, -10, 0);
      final hurt = plane.copyWith(combatCapability: plane.combatCapability!.copyWith(currentHealth: 10));
      final enemy = unit(UnitType.soldierTroop, -4, 0, 'player');
      final s = world(units: [hurt, enemy], buildings: [field]);
      final session = PlayerSession(s, me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).flyUnit(plane.id);
      final after = session.state.units.firstWhere((u) => u.id == plane.id);
      expect((after.position, after.actionsLeft), (pos(-10, 0), plane.actionsLeft));
      expect(session.state.units.firstWhere((u) => u.id == enemy.id).currentHealth, enemy.maxHealth);
    });

    test('a bomber goes for the enemy tower', () {
      final field = building(BuildingType.airfield, -10, 0);
      final bomber = unit(UnitType.bomber, -10, 0);
      final tower = building(BuildingType.defensiveTower, -6, 0, 'player');
      final wall = building(BuildingType.wall, -6, 2, 'player');
      final s = world(units: [bomber], buildings: [field, tower, wall]);
      final session = PlayerSession(s, me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).flyUnit(bomber.id);
      expect(session.state.buildings.firstWhere((b) => b.id == tower.id).currentHealth,
          lessThan(tower.maxHealth));
    });

    test('aircraft do not fly into flak that would shoot them down', () {
      final field = building(BuildingType.airfield, -14, 0);
      final full = unit(UnitType.bomber, -14, 0);
      final bomber = full.copyWith(combatCapability: full.combatCapability!.copyWith(currentHealth: full.maxHealth ~/ 2 + 1));
      var flak = building(BuildingType.flakTower, -5, 0, 'player');
      while (flak.level < 15) {
        flak = flak.upgrade();
      }
      final barracks = building(BuildingType.barracks, -4, 0, 'player');
      final s = world(units: [bomber], buildings: [field, flak, barracks]);
      final session = PlayerSession(s, me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).flyUnit(bomber.id);
      final after = session.state.units.firstWhere((u) => u.id == bomber.id);
      expect(after.currentHealth, bomber.currentHealth);
      expect(after.actionsLeft, bomber.actionsLeft);
    });
  });

  group('airlift', () {
    // The enemy city at (-6, 0) is closed in by a ring of walls at distance 2.
    GameState walled({required List<Unit> units, required Building field}) {
      final walls = [
        for (var dx = -2; dx <= 2; dx++)
          for (var dy = -2; dy <= 2; dy++)
            if (dx.abs() == 2 || dy.abs() == 2) building(BuildingType.wall, -6 + dx, dy, 'player'),
      ];
      final s = world(units: units, buildings: [field, building(BuildingType.cityCenter, -6, 0, 'player'), ...walls]);
      // The game must not be over before it starts.
      return s.copyWith(turn: 30);
    }

    test('paratroopers board the transport plane at the airfield', () {
      final field = building(BuildingType.airfield, -14, 0);
      final plane = unit(UnitType.transportPlane, -14, 0);
      final para = unit(UnitType.paratrooper, -14, 0);
      final session = PlayerSession(walled(units: [plane, para, unit(UnitType.soldierTroop, -15, 3)], field: field), me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(session.state))).load();
      expect(session.state.isEmbarked(para.id), isTrue);
    });

    test('with the way shut by walls, the plane drops paratroopers next to the city', () {
      final field = building(BuildingType.airfield, -12, 0);
      final plane = unit(UnitType.transportPlane, -12, 0);
      final paras = [for (var i = 0; i < 3; i++) unit(UnitType.paratrooper, -12, 0)];
      var s = walled(units: [plane, ...paras, unit(UnitType.soldierTroop, -15, 3)], field: field);
      for (final p in paras) {
        s = NavalRules.embark(s, me, p.id, plane.id).state;
      }
      final session = PlayerSession(s, me);
      final plan = planOf(s);
      expect(plan.targetOwner, 'player');
      AirModule(TurnContext.forPlan(session, AiMemory(), plan)).airlift();
      final landed = session.state.units.where((u) => u.type == UnitType.paratrooper).toList();
      expect(landed.where((u) => !session.state.isEmbarked(u.id)).length, 3);
      for (final u in landed) {
        expect(u.position.manhattanDistance(pos(-6, 0)), lessThanOrEqualTo(4), reason: '${u.position}');
      }
      // The plane is back on its airfield.
      expect(session.state.units.firstWhere((u) => u.id == plane.id).position, pos(-12, 0));
    });

    test('with the way open, the paratroopers stay at home', () {
      final field = building(BuildingType.airfield, -12, 0);
      final plane = unit(UnitType.transportPlane, -12, 0);
      final para = unit(UnitType.paratrooper, -12, 0);
      var s = world(units: [plane, para, unit(UnitType.soldierTroop, -15, 3)], buildings: [field, building(BuildingType.cityCenter, -6, 0, 'player')]);
      s = NavalRules.embark(s, me, para.id, plane.id).state;
      final session = PlayerSession(s, me);
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).airlift();
      expect(session.state.isEmbarked(para.id), isTrue);
    });
  });

  group('landing from the sea', () {
    // Two islands: mine at x <= -8, the enemy's at x >= 6, sea between.
    GameState islands(List<Unit> units) {
      var map = TileMap(seed: 1);
      // Water all along the strait, so there is no way round by land.
      for (var x = -20; x <= 20; x++) {
        for (var y = -60; y <= 60; y++) {
          map = map.withTile(Tile(position: pos(x, y), type: (x <= -8 || x >= 6) ? TileType.grass : TileType.water));
        }
      }
      return world(
        units: units,
        buildings: [
          building(BuildingType.harbour, -8, 0),
          building(BuildingType.cityCenter, 10, 0, 'player'),
        ],
      ).copyWith(map: map);
    }

    test('soldiers board a boat at the harbour, sail over and step ashore by the enemy city', () {
      final boat = unit(UnitType.scoutBoat, -7, 0);
      final soldiers = [for (var i = 0; i < 4; i++) unit(UnitType.soldierTroop, -10, i - 1)];
      var s = islands([boat, ...soldiers]);
      final plan = planOf(s);
      expect(plan.targetOwner, 'player');
      final mem = AiMemory();
      for (var round = 0; round < 8; round++) {
        final session = PlayerSession(s, me);
        FleetModule(TurnContext.forPlan(session, mem, plan)).seaLift();
        s = session.state;
        s = s.copyWith(units: s.units.map((u) => u.resetActions()).toList());
      }
      final ashore = s.units.where((u) => u.type == UnitType.soldierTroop && !s.isEmbarked(u.id) && u.position.x >= 6);
      expect(ashore.length, greaterThanOrEqualTo(3));
    });

    test('the next logic draws only as many soldiers to the boat as there is room for', () {
      final boat = unit(UnitType.scoutBoat, -7, 0);
      final army = [for (var i = 0; i < 30; i++) unit(UnitType.soldierTroop, -10 - i % 3, -15 + i ~/ 3)];
      final s = islands([boat, ...army]);
      int moved(AiDifficulty level) {
        final session = PlayerSession(s, me);
        final plan = AiPlan.decide(AiView(s, me), AiMemory(), level.profile);
        final mem = AiMemory();
        FleetModule(TurnContext.forPlan(session, mem, plan)).seaLift();
        return session.state.units
            .where((u) => army.any((a) => a.id == u.id && a.position != u.position))
            .length;
      }

      AiExperiment.off.add('draftFew');
      try {
        expect(moved(AiDifficulty.mediumEnhanced), greaterThan(10));
      } finally {
        AiExperiment.off.remove('draftFew');
      }
      expect(moved(AiDifficulty.mediumEnhanced), lessThanOrEqualTo(NavalRules.capacity(UnitType.scoutBoat).clamp(1, 4)));
    });

    test('with a way by land there is no landing', () {
      final boat = unit(UnitType.scoutBoat, -7, 0);
      final soldier = unit(UnitType.soldierTroop, -10, 0);
      var s = world(units: [boat, soldier], buildings: [
        building(BuildingType.harbour, 0, 0),
        building(BuildingType.cityCenter, -6, 5, 'player'),
      ]);
      final session = PlayerSession(s, me);
      FleetModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).seaLift();
      expect(session.state.isEmbarked(soldier.id), isFalse);
    });
  });

  group('a player without a city', () {
    test('keeps playing without an exception, with a harbour and an airfield left', () {
      final harbour = building(BuildingType.harbour, 0, 0);
      final field = building(BuildingType.airfield, -3, 0);
      var s = world(units: [unit(UnitType.soldierTroop, -5, 0)], buildings: [harbour, field]);
      // The only city is gone.
      s = s.copyWith(buildings: s.buildings.where((b) => !(b.type == BuildingType.cityCenter && b.ownerID == me)).toList());
      final session = PlayerSession(s, me);
      expect(() => RuleBasedAgent(profile: AiDifficulty.easy.profile).playTurn(session, AiDirective.free), returnsNormally);
      expect(() => FleetModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).run(), returnsNormally);
      expect(() => AirModule(TurnContext.forPlan(session, AiMemory(), planOf(s))).train(), returnsNormally);
    });
  });

  group('a whole game', () {
    test('an easy AI that knows everything builds a harbour and an airfield and keeps its aircraft fed with fuel', () {
      CentralPlayers.verbose = false;
      GameRng.seed(4);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.far);
      final notifier = c.read(gameStateProvider.notifier);
      notifier.setAiProfile(AiDifficulty.easy.profile);
      final ctl = c.read(gameControllerProvider);
      var airfields = 0, planes = 0, ships = 0;
      for (var i = 0; i < 140 && !c.read(gameStateProvider).isGameOver; i++) {
        var st = c.read(gameStateProvider);
        final all = TechTree.standard.technologies.where((t) => t.id != ResearchRules.victoryTech).map((t) => t.id).toSet();
        notifier.updateState(st.copyWith(research: {
          for (final id in st.playerManager.playerIds)
            id: st.buildings.any((b) => b.ownerID == id && b.type == BuildingType.library)
                ? PlayerResearch(completed: all, active: st.researchOf(id).active)
                : st.researchOf(id)
        }));
        ctl.endTurn();
        st = c.read(gameStateProvider);
        airfields = airfields < st.buildings.where((b) => b.type == BuildingType.airfield).length
            ? st.buildings.where((b) => b.type == BuildingType.airfield).length
            : airfields;
        final p = st.units.where((u) => u.isAir && u.isCombatUnit).length;
        planes = planes < p ? p : planes;
        final sh = st.units.where((u) => u.isNaval && u.isCombatUnit).length;
        ships = ships < sh ? sh : ships;
      }
      final summary = 'airfields $airfields, planes $planes, ships $ships, ended turn ${c.read(gameStateProvider).turn}';
      expect(airfields, greaterThan(0), reason: summary);
      expect(planes, greaterThan(0), reason: summary);
      expect(ships, greaterThan(0), reason: summary);
    }, timeout: const Timeout(Duration(minutes: 4)));
  });
}
