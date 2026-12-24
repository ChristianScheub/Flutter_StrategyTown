import 'package:flutter_city_frontend/ui3d/plan/wall_plan.dart';
import 'package:flutter_city_frontend/ui3d/plan/wall_plan_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  const me = 'player';
  // A river five tiles wide between x=3 and x=7.
  bool river(int x) => x >= 3 && x <= 7;

  GameState world(Unit architect, {Set<String> research = const {'hydraulics'}}) {
    var map = TileMap();
    for (var x = -2; x < 14; x++) {
      for (var y = -2; y < 14; y++) {
        map = map.withTile(Tile(position: Position(x: x, y: y), type: river(x) ? TileType.water : TileType.grass));
      }
    }
    var s = GameState(
      map: map,
      units: [architect],
      buildings: [Building.create(BuildingType.cityCenter, const Position(x: 12, y: 12), ownerID: 'ai_player')],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: me,
    ).copyWith(research: {me: PlayerResearch(completed: research)});
    var have = s.getPlayerResources(me);
    have = have.add(ResourceType.stone, 5000).add(ResourceType.wood, 5000);
    return s.updatePlayerResources(me, have);
  }

  Unit architect(int x, int y) => UnitFactory.createUnit(UnitType.architect, Position(x: x, y: y), ownerID: me);

  /// Carries out [plan] round after round; the state and the rounds it took.
  (GameState, int) run(GameState s, WallPlan plan) {
    var current = plan;
    for (var round = 1; round <= 30; round++) {
      s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
      final turn = WallPlanner.planTurn(s, me, current);
      expect(turn.hold, isNull, reason: 'round $round');
      for (final c in turn.commands) {
        final r = switch (c) {
          MoveUnit m => MovementRules.moveUnit(s, me, m.unitId, m.target),
          BuildOnWater b => EngineeringRules.buildOnWater(s, me, b.unitId, b.buildingType, b.target),
          _ => throw StateError('unexpected $c'),
        };
        expect(r.ok, isTrue, reason: 'round $round: ${r.error}');
        s = r.state;
      }
      if (turn.finished) return (s, round);
      current = turn.plan!;
    }
    fail('the dam was never finished');
  }

  for (final stride in [1, 2]) {
    test('dam_plan approach at stride $stride', () {
      final a = architect(-1, 1).copyWith(actionsLeft: 1);
      final s = world(a, research: {'hydraulics', if (stride == 2) 'exoskeletons'});
      const type = BuildingType.dam;
      final tiles = WallPlanner.classify(s, me, [const Position(x: 3, y: 1)], type: type);
      final plan = WallPlanner.planOf(a.id, tiles, type: type);
      final step = WallPlanner.planTurn(s, me, plan).commands.single as MoveUnit;
      expect(step.target, Position(x: -1 + stride, y: 1));
    });
  }

  test('a drawn dam line has no diagonal step', () {
    final draft = WallPlanDraft(unitId: 'u', state: world(architect(1, 1)), type: BuildingType.dam)
      ..setMode(PlanMode.line)
      ..tapTile(const Position(x: 3, y: 1))
      ..tapTile(const Position(x: 7, y: 4));
    final tiles = draft.tiles;
    for (var i = 1; i < tiles.length; i++) {
      expect(tiles[i].manhattanDistance(tiles[i - 1]), 1, reason: '$tiles');
    }
  });

  test('a dam plan takes the water tiles only', () {
    final s = world(architect(2, 1));
    final tiles = [for (var x = 1; x <= 8; x++) Position(x: x, y: 1)];
    final plan = WallPlanner.planOf('u', WallPlanner.classify(s, me, tiles, type: BuildingType.dam),
        type: BuildingType.dam);
    expect(plan.isDam, isTrue);
    expect(plan.tiles, [for (var x = 3; x <= 7; x++) Position(x: x, y: 1)]);
  });

  test('tiles tapped out of order are numbered as they can be built', () {
    final draft = WallPlanDraft(unitId: 'u', state: world(architect(2, 1)), type: BuildingType.dam)
      ..setMode(PlanMode.tap);
    for (final x in [3, 4, 6, 5, 7]) {
      draft.tapTile(Position(x: x, y: 1));
    }
    expect(draft.tiles, [for (var x = 3; x <= 7; x++) Position(x: x, y: 1)]);
    // Tapped from the middle of the river first: still from the bank.
    draft.clear();
    for (final x in [5, 4, 3]) {
      draft.tapTile(Position(x: x, y: 1));
    }
    expect(draft.tiles, [for (var x = 3; x <= 5; x++) Position(x: x, y: 1)]);
  });

  test('the architect builds the whole dam across the river by himself', () {
    final a = architect(0, 1);
    final plan = WallPlan(
        unitId: a.id, type: BuildingType.dam, tiles: [for (var x = 3; x <= 7; x++) Position(x: x, y: 1)]);
    final (s, rounds) = run(world(a), plan);
    for (var x = 3; x <= 7; x++) {
      expect(s.hasDamAt(Position(x: x, y: 1)), isTrue, reason: 'dam at $x');
    }
    // Two actions to the bank, then a dam and a step each round; the way there is partly own land, which saves a round.
    expect(rounds, 5);
    expect(WallPlanner.roundsFor(a.position, plan.tiles, type: BuildingType.dam, own: (p) => Territory.of(s).ownerAt(p) == me),
        inInclusiveRange(rounds, rounds + 1));
    // And the other bank can be walked to.
    expect(PathFinder.path(s, GameState.unitById(s.units, a.id)!, const Position(x: 9, y: 1)), isNotEmpty);
  });

  test('without hydraulics a dam plan waits', () {
    final a = architect(2, 1);
    final turn = WallPlanner.planTurn(world(a, research: const {}), me,
        WallPlan(unitId: a.id, type: BuildingType.dam, tiles: const [Position(x: 3, y: 1)]));
    expect(turn.hold, PlanHold.notResearched);
    expect(turn.commands, isEmpty);
  });
}
