import 'package:flutter_city_frontend/services/blueprint/blueprint.dart';
import 'package:flutter_city_frontend/services/blueprint/blueprint_rules.dart';
import 'package:flutter_city_frontend/services/blueprint/blueprint_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';
const city = Position(x: 10, y: 10);

GameState cityWorld({List<Unit> units = const [], int stone = 100000, int wood = 100000}) {
  final s = world(testMap(size: 30), units, buildings: [
    Building.create(BuildingType.cityCenter, city, ownerID: me),
    Building.create(BuildingType.cityCenter, const Position(x: 27, y: 27), ownerID: 'ai_player'),
  ]);
  return s.updatePlayerResources(
      me,
      ResourcesCollection(resources: {
        for (final t in ResourceType.values)
          t: Resource(
              type: t,
              amount: t == ResourceType.stone
                  ? stone
                  : t == ResourceType.wood
                      ? wood
                      : 100000),
      }));
}

Unit architect(int x, int y, {String? id}) {
  final u = UnitFactory.createUnit(UnitType.architect, Position(x: x, y: y), ownerID: me);
  return id == null ? u : u.copyWith(id: id);
}

class Rig {
  GameState state;
  late final BlueprintRunner runner;
  final List<String> notices = [];
  bool stopped = false;
  bool onTrip = false;

  Rig(this.state) {
    runner = BlueprintRunner(
      read: () => state,
      dispatch: (c) {
        final before = state;
        final r = executeCommand(state, c);
        if (r.ok) {
          state = r.state;
          runner.observe(before, state);
        }
        return r;
      },
      stopped: () => stopped,
      hasOrder: (_) => onTrip,
      schedule: (f) => f(),
    )..onNotices = (n) => notices.addAll(n.map((e) => e.text));
  }

  void change(GameState next) {
    final before = state;
    state = next;
    runner.observe(before, next);
  }

  void nextTurn() => change(
      state.copyWith(turn: state.turn + 1, units: [for (final u in state.units) u.copyWith(actionsLeft: u.maxActions)]));

  Unit unit(String id) => GameState.unitById(state.units, id)!;
  Iterable<Building> of(BuildingType t) => state.buildings.where((b) => b.ownerID == me && b.type == t);
}

// Tiles outside the city tiles, where walls and towers may stand.
const walls = [Position(x: 13, y: 9), Position(x: 13, y: 10), Position(x: 13, y: 11)];
const towerAt = Position(x: 7, y: 10);

void main() {
  test('steps are built one after another, walls as one step', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a')]));
    rig.runner.add('a', BuildingType.wall, walls);
    rig.runner.add('a', BuildingType.defensiveTower, [towerAt]);
    expect(rig.of(BuildingType.wall), isEmpty, reason: 'planning builds nothing');
    rig.runner.runNow('a');
    expect(rig.of(BuildingType.wall), isNotEmpty, reason: 'begins at once');
    expect(rig.of(BuildingType.defensiveTower), isEmpty);
    for (var i = 0; i < 15 && rig.runner.has('a'); i++) {
      rig.nextTurn();
    }
    expect(rig.of(BuildingType.wall), hasLength(3));
    expect(rig.of(BuildingType.defensiveTower).single.position, towerAt);
    expect(rig.runner.has('a'), isFalse);
    expect(rig.notices.last, contains('finished'));
  });

  test('short of money the architect waits at the step and does not take a cheaper one', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a')], stone: 50));
    rig.runner.add('a', BuildingType.defensiveTower, [towerAt]); // 60 stone
    rig.runner.add('a', BuildingType.wall, walls); // 40 stone: affordable
    for (var i = 0; i < 8; i++) {
      rig.nextTurn();
    }
    expect(rig.of(BuildingType.wall), isEmpty);
    expect(rig.of(BuildingType.defensiveTower), isEmpty);
    final unit = rig.unit('a');
    expect(unit.position, towerAt, reason: 'walks there and waits');
    expect(BlueprintRules.problemOf(rig.state, me, unit, rig.runner.stepsOf('a').first), StepProblem.money);
    expect(rig.runner.reserve(rig.state, me)[ResourceType.stone], 60);
  });

  test('a step without research or with a taken tile is skipped until it can be built', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a')]));
    final taken = rig.state.copyWith(buildings: [
      ...rig.state.buildings,
      Building.create(BuildingType.farm, towerAt, ownerID: me),
    ]);
    rig.change(taken);
    rig.runner.add('a', BuildingType.defensiveTower, [towerAt]);
    rig.runner.add('a', BuildingType.wall, walls);
    for (var i = 0; i < 8; i++) {
      rig.nextTurn();
    }
    expect(rig.of(BuildingType.wall), hasLength(3));
    expect(rig.runner.stepsOf('a').single.type, BuildingType.defensiveTower, reason: 'kept, not dropped');
    expect(rig.runner.reserve(rig.state, me), isEmpty, reason: 'nothing is kept for a step that cannot be built');
  });

  test('"Stop all" holds the blueprint and keeps no money; so does another trip', () {
    final rig = Rig(cityWorld(units: [architect(13, 9, id: 'a')]))..stopped = true;
    rig.runner.add('a', BuildingType.wall, walls);
    rig.nextTurn();
    expect(rig.of(BuildingType.wall), isEmpty);
    expect(rig.runner.reserve(rig.state, me), isEmpty);
    rig.stopped = false;
    rig.onTrip = true;
    rig.nextTurn();
    expect(rig.of(BuildingType.wall), isEmpty);
    rig.onTrip = false;
    rig.nextTurn();
    expect(rig.of(BuildingType.wall), isNotEmpty);
  });

  test('a command by hand pauses; resume goes on', () {
    final rig = Rig(cityWorld(units: [architect(13, 6, id: 'a')]));
    rig.runner.add('a', BuildingType.wall, walls);
    final u = rig.unit('a');
    final r = executeCommand(rig.state, MoveUnit(me, 'a', Position(x: u.position.x - 1, y: u.position.y)));
    rig.change(r.state);
    expect(rig.runner.planOf('a')!.paused, isTrue);
    rig.nextTurn();
    expect(rig.of(BuildingType.wall), isEmpty);
    rig.runner.setPaused('a', false);
    expect(rig.unit('a').position, isNot(u.position));
  });

  test('a lost architect leaves the blueprint waiting: hand over, keep for a new one, discard', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a'), architect(2, 2, id: 'b')]));
    expect(rig.runner.numberOf(rig.unit('a')), 1);
    expect(rig.runner.numberOf(rig.unit('b')), 2);
    rig.runner.add('a', BuildingType.wall, walls);
    rig.change(rig.state.copyWith(units: [rig.unit('b')]));
    var orphan = rig.runner.orphansOf(me).single;
    expect(orphan.number, 1);
    expect(orphan.steps.single.tiles, walls);
    expect(rig.notices.last, contains('needs you'));
    expect(rig.runner.reservedSites(me), hasLength(3));

    rig.runner.keepForNext(orphan);
    final c = architect(12, 8, id: 'c');
    rig.change(rig.state.copyWith(units: [...rig.state.units, c]));
    expect(rig.runner.orphansOf(me), isEmpty);
    expect(rig.runner.stepsOf('c').single.tiles, walls);

    rig.change(rig.state.copyWith(units: [rig.unit('b')]));
    orphan = rig.runner.orphansOf(me).single;
    rig.runner.handOver(orphan, 'b');
    expect(rig.runner.orphansOf(me), isEmpty);
    expect(rig.runner.stepsOf('b'), hasLength(1));

    rig.change(rig.state.copyWith(units: []));
    rig.runner.discard(rig.runner.orphansOf(me).single);
    expect(rig.runner.orphansOf(me), isEmpty);
    expect(rig.runner.reservedSites(me), isEmpty);
  });

  test('"Send to… and build" goes first', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a')]));
    rig.runner.add('a', BuildingType.wall, walls);
    rig.runner.setPaused('a', true);
    rig.runner.add('a', BuildingType.defensiveTower, [towerAt], first: true);
    expect(rig.runner.stepsOf('a').first.type, BuildingType.defensiveTower);
    expect(rig.runner.planOf('a')!.paused, isFalse);
  });

  test('a dam is a step of the same blueprint', () {
    var map = testMap(size: 30);
    for (var y = 0; y < 30; y++) {
      map = map.withTile(Tile(position: Position(x: 15, y: y), type: TileType.water));
    }
    final base = cityWorld(units: [architect(14, 10, id: 'a')]);
    final s = base.copyWith(map: map, research: {
      me: PlayerResearch(completed: {'hydraulics'}),
    });
    final rig = Rig(s);
    rig.runner.add('a', BuildingType.dam, [const Position(x: 15, y: 10)]);
    rig.runner.add('a', BuildingType.wall, walls);
    for (var i = 0; i < 12 && rig.runner.has('a'); i++) {
      rig.nextTurn();
    }
    expect(rig.of(BuildingType.dam), hasLength(1));
    expect(rig.of(BuildingType.wall), hasLength(3));
  });

  test('a wall tile that is taken waits instead of counting as built', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a')]));
    rig.change(rig.state.copyWith(
        buildings: [...rig.state.buildings, Building.create(BuildingType.farm, walls[1], ownerID: me)]));
    rig.runner.add('a', BuildingType.wall, [walls[1]]);
    rig.nextTurn();
    expect(rig.runner.stepsOf('a'), hasLength(1));
    final unit = rig.unit('a');
    expect(BlueprintRules.problemOf(rig.state, me, unit, rig.runner.stepsOf('a').single), StepProblem.blocked);
    rig.change(rig.state.copyWith(buildings: [for (final b in rig.state.buildings) if (b.type != BuildingType.farm) b]));
    rig.nextTurn();
    rig.nextTurn();
    expect(rig.of(BuildingType.wall), hasLength(1));
    expect(rig.notices.where((n) => n.contains('finished')), hasLength(1), reason: 'said once');
  });

  test('a game enters once: seen again it keeps the blueprints, another one replaces them', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a')]));
    rig.runner.enterGame(1, null);
    rig.runner.add('a', BuildingType.wall, walls);
    rig.runner.enterGame(1, null);
    expect(rig.runner.has('a'), isTrue);
    rig.runner.enterGame(2, null);
    expect(rig.runner.plans, isEmpty);
  });

  test('blueprints round trip through json; a new game drops them', () {
    final rig = Rig(cityWorld(units: [architect(13, 8, id: 'a'), architect(2, 2, id: 'b')]));
    rig.runner.add('a', BuildingType.wall, walls);
    rig.runner.add('b', BuildingType.defensiveTower, [towerAt]);
    rig.runner.setPaused('b', true);
    rig.change(rig.state.copyWith(units: [rig.unit('b')]));
    final json = rig.runner.toJson();
    final other = BlueprintRunner(read: () => rig.state, dispatch: (c) => executeCommand(rig.state, c))..restore(json);
    expect(other.toJson(), json);
    expect(other.planOf('b')!.paused, isTrue);
    expect(other.orphansOf(me).single.number, 1);
    expect(other.numberOf(rig.unit('b')), 2);
    expect(other.newStepId(), greaterThan(2));
    other.clearAll();
    expect(other.toJson(), isNull);
  });

  test('junk in a save gives no blueprint', () {
    expect(Blueprint.fromJson({'unit': 1}), isNull);
    expect(BuildStep.fromJson({'id': 1, 'type': 'wall', 'tiles': []}), isNull);
    expect(OrphanBlueprint.fromJson('x'), isNull);
    final r = BlueprintRunner(read: () => cityWorld(), dispatch: (c) => executeCommand(cityWorld(), c))..restore('x');
    expect(r.plans, isEmpty);
  });
}
