// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/wall_plan_3d.dart';
import 'package:flutter_city_frontend/ui3d/plan/wall_plan.dart';
import 'package:flutter_city_frontend/ui3d/plan/wall_plan_draft.dart';
import 'package:flutter_city_frontend/ui3d/plan/wall_plan_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  const me = 'player';

  TileMap land({Set<Position> water = const {}, Set<Position> forest = const {}}) {
    var m = TileMap();
    for (var x = -2; x < 14; x++) {
      for (var y = -2; y < 14; y++) {
        final p = Position(x: x, y: y);
        final type = water.contains(p)
            ? TileType.water
            : forest.contains(p)
                ? TileType.forest
                : TileType.grass;
        m = m.withTile(Tile(position: p, type: type));
      }
    }
    return m;
  }

  GameState world(List<Unit> units, {List<Building> buildings = const [], TileMap? map, int stone = 2000}) {
    final s = GameState(
      map: map ?? land(),
      units: units,
      // The opponent keeps a city far off, so the game is not over.
      buildings: [
        ...buildings,
        Building.create(BuildingType.cityCenter, const Position(x: 12, y: 12), ownerID: 'ai_player')
      ],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: me,
    );
    final have = s.getPlayerResources(me);
    final want = have
        .add(ResourceType.stone, stone - have.getAmount(ResourceType.stone))
        .add(ResourceType.wood, 2000 - have.getAmount(ResourceType.wood));
    return s.updatePlayerResources(me, want);
  }

  Unit architect(int x, int y) => UnitFactory.createUnit(UnitType.architect, Position(x: x, y: y), ownerID: me);
  const city = Position(x: 5, y: 5);
  Building cityAt(Position p) => Building.create(BuildingType.cityCenter, p, ownerID: me);

  for (final stride in [1, 2]) {
    test('wall_plan approach at stride $stride', () {
      final a = architect(1, 5).copyWith(actionsLeft: 1);
      final s = world([a], buildings: [cityAt(city)]).copyWith(research: {
        me: PlayerResearch(completed: {if (stride == 2) 'exoskeletons'}),
      });
      final tiles = WallPlanner.classify(s, me, [const Position(x: 4, y: 5)]);
      final step = WallPlanner.planTurn(s, me, WallPlanner.planOf(a.id, tiles)).commands.single as MoveUnit;
      expect(step.target, Position(x: 1 + stride, y: 5));
    });
  }

  group('tiles of a plan', () {
    test('a ring leaves out its corners and starts next to the architect', () {
      final ring = WallPlanner.ring(city, 2, startNear: const Position(x: 7, y: 5));
      expect(ring, hasLength(12), reason: '4 sides of 3 tiles, no corners');
      expect(ring.toSet(), hasLength(12));
      for (final p in ring) {
        final dx = (p.x - city.x).abs(), dy = (p.y - city.y).abs();
        expect(dx == 2 || dy == 2, isTrue);
        expect(dx == 2 && dy == 2, isFalse, reason: 'no corner');
      }
      expect(ring.first, const Position(x: 7, y: 5));
      // Each next tile is a neighbour (or across a left-out corner).
      for (var i = 1; i < ring.length; i++) {
        expect(ring[i].manhattanDistance(ring[i - 1]), lessThanOrEqualTo(2));
      }
    });

    test('wheat, stone and a mountain with iron take a wall; bare mountain closes by itself', () {
      var map = land();
      map = map.withTile(const Tile(
          position: Position(x: 7, y: 5), type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: 20));
      map = map.withTile(const Tile(position: Position(x: 3, y: 5), type: TileType.mountain));
      map = map.withTile(const Tile(
          position: Position(x: 5, y: 3), type: TileType.grass, resourceType: ResourceType.food, resourceAmount: 20));
      map = map.withTile(const Tile(
          position: Position(x: 5, y: 7), type: TileType.grass, resourceType: ResourceType.stone, resourceAmount: 20));
      final s = world([architect(5, 8)], buildings: [cityAt(city)], map: map);
      expect(WallPlanner.spotOf(s, me, const Position(x: 7, y: 5)), PlanSpot.wall);
      expect(WallPlanner.spotOf(s, me, const Position(x: 5, y: 3)), PlanSpot.wall);
      expect(WallPlanner.spotOf(s, me, const Position(x: 5, y: 7)), PlanSpot.wall);
      expect(WallPlanner.spotOf(s, me, const Position(x: 3, y: 5)), PlanSpot.barrier);
    });

    test('a line takes diagonal steps and a drawn line joins its corners', () {
      expect(WallPlanner.line(const Position(x: 0, y: 0), const Position(x: 3, y: 3)), hasLength(4));
      expect(WallPlanner.line(const Position(x: 0, y: 0), const Position(x: 4, y: 0)), hasLength(5));
      final poly = WallPlanner.polyline(const [Position(x: 0, y: 0), Position(x: 3, y: 0), Position(x: 3, y: 2)]);
      expect(poly, const [
        Position(x: 0, y: 0),
        Position(x: 1, y: 0),
        Position(x: 2, y: 0),
        Position(x: 3, y: 0),
        Position(x: 3, y: 1),
        Position(x: 3, y: 2),
      ]);
    });

    test('forest takes a wall; water closes by itself; other buildings are in the way', () {
      final map = land(water: {const Position(x: 3, y: 5)}, forest: {const Position(x: 7, y: 5)});
      final farm = Building.create(BuildingType.farm, const Position(x: 5, y: 3), ownerID: me);
      final wall = Building.create(BuildingType.wall, const Position(x: 4, y: 3), ownerID: me);
      final s = world([architect(5, 7)], buildings: [cityAt(city), farm, wall], map: map);
      expect(WallPlanner.spotOf(s, me, const Position(x: 7, y: 5)), PlanSpot.wall);
      expect(WallPlanner.spotOf(s, me, const Position(x: 3, y: 5)), PlanSpot.barrier);
      expect(WallPlanner.spotOf(s, me, const Position(x: 5, y: 3)), PlanSpot.blocked);
      expect(WallPlanner.spotOf(s, me, const Position(x: 4, y: 3)), PlanSpot.built);
      final tiles = WallPlanner.classify(s, me, WallPlanner.ring(city, 2), gates: {const Position(x: 5, y: 7)});
      final plan = WallPlanner.planOf('a', tiles);
      expect(tiles.where((t) => t.spot == PlanSpot.gate), hasLength(1));
      expect(plan.total, 12 - 1 - 1 - 1, reason: 'water, farm and gate are not walls; the standing wall counts');
      expect(plan.built, 1);
      expect(WallPlanner.remaining(s, me, plan), hasLength(plan.total - 1));
    });
  });

  group('the architect works the plan', () {
    GameState play(GameState s, List<GameCommand> commands) {
      for (final c in commands) {
        final r = executeCommand(s, c);
        expect(r.ok, isTrue, reason: '$c: ${r.error}');
        s = r.state;
      }
      return s;
    }

    GameState nextTurn(GameState s) =>
        s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);

    test('one wall a round, with commands the game takes, until the ring stands', () {
      final a = architect(7, 6);
      var s = world([a], buildings: [cityAt(city)]);
      var plan =
          WallPlanner.planOf(a.id, WallPlanner.classify(s, me, WallPlanner.ring(city, 2, startNear: a.position)));
      expect(plan.total, 12);
      var rounds = 0;
      while (true) {
        final turn = WallPlanner.planTurn(s, me, plan);
        s = play(s, turn.commands);
        rounds++;
        expect(turn.builtNow, lessThanOrEqualTo(1), reason: 'two actions: one step and one wall');
        if (turn.finished) break;
        plan = turn.plan!;
        expect(rounds, lessThan(20));
        s = nextTurn(s);
      }
      // Crossing a left-out corner takes a whole round of walking.
      expect(rounds, inInclusiveRange(12, 15));
      expect(WallPlanner.roundsFor(a.position, WallPlanner.ring(city, 2, startNear: a.position)),
          inInclusiveRange(rounds - 1, rounds + 1));
      for (final p in WallPlanner.ring(city, 2)) {
        expect(s.getBuildingAt(p)?.type, BuildingType.wall, reason: '$p');
      }
    });

    test('short of stone, the plan waits and says why', () {
      final a = architect(7, 5);
      final s = world([a], buildings: [cityAt(city)], stone: 10);
      final plan =
          WallPlanner.planOf(a.id, WallPlanner.classify(s, me, WallPlanner.ring(city, 2, startNear: a.position)));
      final turn = WallPlanner.planTurn(s, me, plan);
      expect(turn.hold, PlanHold.resources);
      expect(turn.builtNow, 0);
      expect(turn.finished, isFalse);
    });
  });

  group('runner', () {
    test('starts at once, pauses when commanded by hand, and finishes', () {
      final a = architect(7, 6);
      var s = world([a], buildings: [cityAt(city)]);
      final notices = <String>[];
      late WallPlanRunner runner;
      runner = WallPlanRunner(
        read: () => s,
        dispatch: (c) {
          final before = s;
          final r = executeCommand(s, c);
          if (r.ok) {
            s = r.state;
            runner.observe(before, s);
          }
          return r;
        },
        schedule: (f) => f(),
      )..onNotices = (n) => notices.addAll(n.map((e) => e.text));
      final plan =
          WallPlanner.planOf(a.id, WallPlanner.classify(s, me, WallPlanner.ring(city, 2, startNear: a.position)));
      expect(runner.start(plan), isTrue);
      expect(s.buildings.where((b) => b.type == BuildingType.wall), hasLength(1),
          reason: 'began with the actions left');
      expect(runner.planOf(a.id)!.built, 1);

      // The player moves him by hand: the plan pauses.
      var before = s;
      s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: 2)]);
      runner.observe(before, s);
      before = s;
      final unit = GameState.unitById(s.units, a.id)!;
      s = executeCommand(s, MoveUnit(me, a.id, Position(x: unit.position.x + 1, y: unit.position.y))).state;
      runner.observe(before, s);
      expect(runner.planOf(a.id)!.paused, isTrue);
      expect(notices.last, contains('commanded by hand'));

      runner.setPaused(a.id, false);
      for (var i = 0; i < 20 && runner.planOf(a.id) != null; i++) {
        before = s;
        s = s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
        runner.observe(before, s);
      }
      expect(runner.planOf(a.id), isNull);
      expect(notices.last, contains('finished'));
    });

    test('a new game drops every plan', () {
      final a = architect(7, 6);
      final s = world([a], buildings: [cityAt(city)]);
      final runner = WallPlanRunner(read: () => s, dispatch: (c) => executeCommand(s, c));
      runner.start(WallPlanner.planOf(a.id, WallPlanner.classify(s, me, WallPlanner.ring(city, 2))));
      wallPlansOnGameChanged(runner, s, s.copyWith(turn: 1));
      expect(runner.plans, isEmpty);
    });
  });

  group('laying out a plan', () {
    test('ring, gates, a drawn line and tapped tiles', () {
      final a = architect(7, 6);
      final s = world([a], buildings: [cityAt(city)]);
      WallPlanDraft.lastMode = PlanMode.tap;
      final d = WallPlanDraft(unitId: a.id, state: s);
      expect(d.mode, PlanMode.tap, reason: 'tapping tiles comes first');
      expect(d.center, city);
      d.setMode(PlanMode.ring);
      // Right outside the 13 city tiles of a village: the tiles 3 steps from
      // the centre, which close it at their corners.
      expect(d.wallsToBuild, 12);
      expect(d.tiles.every((p) => p.manhattanDistance(city) == 3), isTrue);
      d.tapTile(Position(x: city.x, y: city.y + 3));
      expect(d.wallsToBuild, 11, reason: 'a gate');
      expect(d.view.tiles.where((t) => t.spot == PlanSpot.gate), hasLength(1));
      d.setRadius(3);
      expect(d.wallsToBuild, 20);
      expect(d.wallsAt(4), 24, reason: 'around the farmland');
      expect(WallPlanDraft(unitId: a.id, state: s).mode, PlanMode.ring, reason: 'the mode last used');
      WallPlanDraft.lastMode = PlanMode.tap;

      d.setMode(PlanMode.line);
      d.dragStart(const Position(x: 0, y: 0));
      d.dragUpdate(const Position(x: 2, y: 0));
      d.dragUpdate(const Position(x: 4, y: 0));
      d.dragEnd();
      expect(d.tiles, hasLength(5));
      d.dragStart(const Position(x: 4, y: 0));
      d.dragUpdate(const Position(x: 4, y: 2));
      d.dragEnd();
      expect(d.tiles, hasLength(7));
      d.undo();
      expect(d.tiles, hasLength(5));

      d.setMode(PlanMode.tap);
      d.tapTile(const Position(x: 1, y: 1));
      d.tapTile(const Position(x: 2, y: 1));
      d.tapTile(const Position(x: 1, y: 1));
      expect(d.tiles, const [Position(x: 2, y: 1)]);
      expect(d.plan!.total, 1);
    });

    test('a ring around the city tiles closes them, also where the woods shaped them', () {
      // Woods east of the city: its core reaches out west for building sites.
      final woods = {for (var x = 6; x < 14; x++) for (var y = -2; y < 14; y++) Position(x: x, y: y)};
      final s = world([], buildings: [cityAt(city)], map: land(forest: woods));
      final id = s.buildings.first.id;
      final core = CityArea.of(s).coreOf(id).toSet();
      for (var n = 1; n <= 4; n++) {
        final ring = WallPlanner.aroundCity(s, id, n).toSet();
        expect(ring.intersection(core), isEmpty);
        // Walk out from the centre with four-way steps: the ring stops it.
        final seen = {city};
        final todo = [city];
        while (todo.isNotEmpty) {
          final p = todo.removeLast();
          for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final q = Position(x: p.x + dx, y: p.y + dy);
            if (ring.contains(q) || seen.contains(q) || q.manhattanDistance(city) > 20) continue;
            seen.add(q);
            todo.add(q);
          }
        }
        expect(seen.every((p) => p.manhattanDistance(city) < 15), isTrue, reason: 'distance $n');
      }
    });

    test("another player's city tiles are a gap in the plan", () {
      final s = world([], buildings: [cityAt(city), Building.create(BuildingType.cityCenter, const Position(x: 5, y: 11), ownerID: 'ai_player')]);
      expect(WallPlanner.spotOf(s, me, const Position(x: 5, y: 10)), PlanSpot.blocked);
      expect(WallPlanner.spotOf(s, me, const Position(x: 5, y: 8)), PlanSpot.wall);
    });

    test('without a city the ring cannot be chosen', () {
      final a = architect(7, 6);
      final d = WallPlanDraft(unitId: a.id, state: world([a]));
      expect(d.center, isNull);
      expect(d.mode, PlanMode.tap);
      d.setMode(PlanMode.ring);
      expect(d.tiles, isEmpty);
      expect(d.plan, isNull);
      WallPlanDraft.lastMode = PlanMode.tap;
    });
  });

  group('panels', () {
    Widget host(Widget child) => MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)),
        );

    testWidgets('the sheet sums up the plan and starts it', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final a = architect(7, 6);
      final s = world([a], buildings: [cityAt(city)], stone: 100);
      final d = WallPlanDraft(unitId: a.id, state: s)..setMode(PlanMode.ring);
      WallPlan? started;
      await tester.pumpWidget(host(WallPlanSheet(draft: d, onStart: (p) => started = p, onCancel: () {})));
      expect(tester.takeException(), isNull);
      // The summary and the "Tight" pill.
      expect(find.text('12 walls'), findsNWidgets(2));
      expect(find.textContaining('You can pay for 2 now'), findsOneWidget);
      expect(find.byKey(const ValueKey('ringNote')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('radius-2')));
      await tester.pump();
      expect(find.text('16 walls'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('startWallPlan')));
      expect(started?.total, 16);

      await tester.tap(find.byKey(const ValueKey('mode-line')));
      await tester.pump();
      expect(find.text('No walls yet'), findsOneWidget);
      final start = tester.widget<FilledButton>(find.byKey(const ValueKey('startWallPlan')));
      expect(start.onPressed, isNull, reason: 'nothing drawn yet');
    });

    testWidgets('the card shows progress and its buttons reach the runner', (tester) async {
      final a = architect(7, 6);
      final s = world([a], buildings: [cityAt(city)]);
      final plan = WallPlanner.planOf(a.id, WallPlanner.classify(s, me, WallPlanner.ring(city, 2)));
      final calls = <String>[];
      await tester.pumpWidget(host(WallPlanCard(
        gameState: s,
        unit: a,
        plan: plan,
        hold: const (PlanHold.resources, null),
        onPlan: () => calls.add('plan'),
        onEdit: () => calls.add('edit'),
        onPause: (p) => calls.add('pause $p'),
        onStop: () => calls.add('stop'),
      )));
      expect(find.text('Wall plan 0/12'), findsOneWidget);
      expect(find.textContaining('Waits for more stone'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('planPause')));
      await tester.tap(find.byKey(const ValueKey('planEdit')));
      await tester.tap(find.byKey(const ValueKey('planStop')));
      expect(calls, ['pause true', 'edit', 'stop']);

      await tester.pumpWidget(host(WallPlanCard(
        gameState: s,
        unit: a,
        plan: null,
        hold: null,
        onPlan: () => calls.add('plan'),
        onEdit: () {},
        onPause: (_) {},
        onStop: () {},
      )));
      await tester.tap(find.byKey(const ValueKey('planWalls')));
      expect(calls.last, 'plan');
    });
  });
}
