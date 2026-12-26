import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

/// A runner on [s] that gives its commands to the game; [read] is the game now.
class Rig {
  late AutoHarvestRunner runner;
  late GameState state;
  final notices = <AutoNotice>[];

  Rig(GameState start) {
    state = start;
    runner = AutoHarvestRunner(
        read: () => state,
        dispatch: (c) {
          final r = executeCommand(state, c);
          if (r.ok) state = r.state;
          return r;
        },
        schedule: (f) => f());
    runner.onNotices = notices.addAll;
  }

  /// The next round: every unit has its actions back, then the orders run.
  void round() {
    state = state.copyWith(units: [for (final u in state.units) u.copyWith(actionsLeft: u.maxActions)]);
    runner.runTurn();
  }

  /// Gives a command by hand (as a tap would) and tells the runner.
  void byHand(GameCommand c) {
    final before = state;
    final r = executeCommand(state, c);
    if (r.ok) state = r.state;
    runner.observe(before, state);
  }

  num amount(ResourceType t) => state.getPlayerResources('player').getAmount(t);
}

GameState withCity(GameState s, {int x = 12, int y = 12}) =>
    s.copyWith(buildings: [...s.buildings, CityCenter.create(Position(x: x, y: y), ownerID: 'player')]);

void main() {
  test('a four-turn manual route also works for automatic construction beside a closed border', () {
    final worker = unitAt(UnitType.lumberjack, 3, 10, id: 'l');
    const goal = Position(x: 19, y: 10);
    final rig = Rig(withCity(world(testMap(tiles: [forest(19, 10, 300), forest(10, 16, 300)]), [worker],
        buildings: [CityCenter.create(const Position(x: 10, y: 17), ownerID: 'ai_player')]), x: 1, y: 10));
    expect(TerritoryRules.isClosedAt(rig.state, 'player', const Position(x: 10, y: 16)), isTrue);
    expect(AutoTravelService.check(rig.state, worker, goal), isNull);
    expect(AutoTravelService.estimate(rig.state, worker, goal).turns, 4);
    rig.runner.seen = (p) => p != goal;
    expect(rig.runner.setUnitMode('l', WorkerMode.build), isFalse);
    rig.runner.seen = (_) => true;
    expect(rig.runner.setUnitMode('l', WorkerMode.build), isTrue);
    expect(rig.runner.orderOf('l')?.destination, goal);
    // setUnitMode already dispatched the first turn.
    for (var turn = 1; turn <= 4; turn++) {
      if (turn > 1) rig.round();
      expect(rig.state.units.firstWhere((u) => u.id == 'l').position, // The first tile is own land, which goes twice as far.
          Position(x: turn < 4 ? 4 + 4 * turn : 19, y: 10));
    }
    rig.round();
    expect(rig.state.getBuildingAt(goal)?.type, BuildingType.lumberCamp);
  });

  test('miners can choose the deposit underfoot or one beyond twenty steps', () {
    for (final x in [2, 25]) {
      final worker = unitAt(UnitType.miner, 2, 4, id: 'm');
      final rig = Rig(withCity(world(testMap(size: 28, tiles: [stone(x, 4, 500)]), [worker])));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.miner, WorkerMode.build));
      rig.round();
      final goal = Position(x: x, y: 4);
      if (x == 2) {
        expect(rig.state.getBuildingAt(goal)?.type, BuildingType.mine);
      } else {
        expect(rig.runner.orderOf('m')?.destination, goal);
      }
    }
  });

  test('automatic harvesting walks towards the only forest beyond forty steps', () {
    final worker = unitAt(UnitType.lumberjack, 1, 1, id: 'l');
    final rig = Rig(world(testMap(tiles: [forest(22, 22, 500)]), [worker]));
    rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.harvest));
    rig.round();
    expect(rig.runner.harvestTargets['l'], const Position(x: 22, y: 22));
    expect(rig.state.units.firstWhere((u) => u.id == 'l').position, isNot(worker.position));
  });

  group('the units agree on their fields', () {
    final spots = [(15, 12), (12, 16), (8, 12), (12, 8), (17, 14), (9, 16), (16, 9), (7, 8), (18, 18), (6, 14)];

    Rig farmers({int n = 20}) {
      final units = [for (var i = 0; i < n; i++) unitAt(UnitType.farmer, 12, 12, id: 'f${i.toString().padLeft(2, '0')}')];
      final rig = Rig(world(testMap(size: 30, tiles: [for (final p in spots) food(p.$1, p.$2, 90)]), units));
      rig.runner.restore({for (final u in units) u.id: AutoOrder(ResourceType.food)}, rig.state);
      return rig;
    }

    test('twenty farmers from one spot spread over the fields, none piles up', () {
      final rig = farmers();
      rig.round();
      final byTile = <Position, int>{};
      for (final t in rig.runner.harvestTargets.values) {
        byTile[t] = (byTile[t] ?? 0) + 1;
      }
      // Ten fields of 90 food take two farmers each (45 food a farmer and round).
      expect(byTile.length, greaterThanOrEqualTo(8));
      expect(byTile.values.reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(2));
    });

    test('they bring in much more than the pile-up did (it gave 450 in six rounds)', () {
      final rig = farmers();
      final start = rig.amount(ResourceType.food);
      for (var i = 0; i < 6; i++) {
        rig.round();
      }
      final got = rig.amount(ResourceType.food) - start;
      expect(got, greaterThanOrEqualTo(800), reason: 'ten fields of 90, nearly all of it harvested in six rounds');
    });

    test('a unit keeps its field from round to round while it is good', () {
      final rig = farmers(n: 4);
      rig.round();
      final first = {for (final u in rig.state.units.where((u) => u.type == UnitType.farmer)) u.id: u.position};
      rig.round();
      for (final u in rig.state.units.where((u) => u.type == UnitType.farmer)) {
        final was = first[u.id]!;
        final tile = rig.state.map.getTile(was);
        if (tile.resourceAmount > 0) expect(u.position, was, reason: '${u.id} stays on its field');
      }
    });

    test('with fewer places than workers the rest waits and says so', () {
      final units = [for (var i = 0; i < 6; i++) unitAt(UnitType.farmer, 12, 12, id: 'f$i')];
      final rig = Rig(world(testMap(size: 30, tiles: [food(14, 12, 90)]), units));
      rig.runner.restore({for (final u in units) u.id: AutoOrder(ResourceType.food)}, rig.state);
      rig.round();
      rig.round();
      final there = rig.state.units.where((u) => u.type == UnitType.farmer && u.position == const Position(x: 14, y: 12));
      expect(there.length, lessThanOrEqualTo(2));
      expect(rig.notices.where((n) => n.text.contains('has its workers')), isNotEmpty);
    });

    test('when every near field is taken the rest walk on to farther ones instead of waiting', () {
      // Two fields near (room for two farmers each), the rest 30 and 36 steps away.
      final units = [for (var i = 0; i < 8; i++) unitAt(UnitType.farmer, 5, 5, id: 'f$i')];
      final rig = Rig(world(testMap(size: 60, tiles: [food(8, 5, 90), food(5, 8, 90), food(35, 5, 90), food(5, 41, 90)]), units));
      rig.runner.restore({for (final u in units) u.id: AutoOrder(ResourceType.food)}, rig.state);
      rig.round();
      final targets = rig.runner.harvestTargets.values.toSet();
      expect(targets, containsAll([const Position(x: 35, y: 5), const Position(x: 5, y: 41)]));
      expect(rig.notices.where((n) => n.text.contains('has its workers')), isEmpty);
    });

    test('the same game gives the same result twice', () {
      String run() {
        final rig = farmers(n: 12);
        for (var i = 0; i < 4; i++) {
          rig.round();
        }
        return [for (final u in rig.state.units) '${u.id}@${u.position.x},${u.position.y}'].join(' ');
      }

      expect(run(), run());
    });
  });

  group('the autopilot', () {
    test('is off by default and a new unit gets no order', () {
      final rig = Rig(world(testMap(), [unitAt(UnitType.lumberjack, 2, 2, id: 'l')]));
      expect(rig.runner.autopilot.isOn, isFalse);
      rig.round();
      expect(rig.runner.hasOrder('l'), isFalse);
    });

    test('harvest: every worker of the type, the ones there and the ones trained later', () {
      final rig = Rig(world(testMap(tiles: [forest(6, 2, 300), forest(7, 2, 300)]), [
        unitAt(UnitType.lumberjack, 2, 2, id: 'l1'),
        unitAt(UnitType.farmer, 3, 3, id: 'f1'),
      ]));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.harvest));
      expect(rig.runner.orderOf('l1')?.resource, ResourceType.wood);
      expect(rig.runner.hasOrder('f1'), isFalse, reason: 'farmers are off');
      // A lumberjack trained during the turn starts at once.
      final before = rig.state;
      final fresh = unitAt(UnitType.lumberjack, 2, 3, id: 'l2');
      rig.state = rig.state.copyWith(units: [...rig.state.units, fresh]);
      rig.runner.observe(before, rig.state);
      expect(rig.runner.orderOf('l2')?.resource, ResourceType.wood);
      expect(rig.notices.any((n) => n.kind == AutoNoticeKind.autopilot), isTrue);
    });

    test('the miner takes stone, never iron', () {
      final rig = Rig(world(testMap(tiles: [iron(3, 3, 100), stone(8, 8, 100)]), [unitAt(UnitType.miner, 3, 2, id: 'm')]));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.miner, WorkerMode.harvest));
      expect(rig.runner.orderOf('m')?.resource, ResourceType.stone);
    });

    test('a worker taken over by hand is left alone, until it gets an order again', () {
      final rig = Rig(world(testMap(tiles: [forest(8, 2, 300)]), [unitAt(UnitType.lumberjack, 2, 2, id: 'l')]));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.harvest));
      rig.state = rig.state.copyWith(units: [for (final u in rig.state.units) u.copyWith(actionsLeft: u.maxActions)]);
      rig.byHand(MoveUnit('player', 'l', rig.state.units.firstWhere((u) => u.id == 'l').position.copyWith(y: 1)));
      expect(rig.runner.hasOrder('l'), isFalse);
      expect(rig.runner.isHandsOff('l'), isTrue);
      rig.round();
      expect(rig.runner.hasOrder('l'), isFalse, reason: 'it stays the player\'s');
      expect(rig.runner.setOrder('l', ResourceType.wood), isTrue);
      expect(rig.runner.isHandsOff('l'), isFalse);
    });

    test('switching an order off by hand also leaves the worker alone', () {
      final rig = Rig(world(testMap(tiles: [forest(8, 2, 300)]), [unitAt(UnitType.lumberjack, 2, 2, id: 'l')]));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.harvest));
      rig.runner.clearOrder('l');
      rig.round();
      expect(rig.runner.hasOrder('l'), isFalse);
    });

    test('it never touches units of other players or other types', () {
      final rig = Rig(world(testMap(tiles: [forest(8, 2, 300)]), [
        unitAt(UnitType.lumberjack, 2, 2, id: 'mine'),
        unitAt(UnitType.lumberjack, 4, 4, owner: 'ai_player', id: 'theirs'),
        unitAt(UnitType.knight, 5, 5, id: 'knight'),
      ]));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.harvest));
      expect(rig.runner.hasOrder('theirs'), isFalse);
      expect(rig.runner.hasOrder('knight'), isFalse);
    });
  });

  group('build mode', () {
    final forests = [forest(14, 12, 100), forest(15, 12, 100), forest(14, 13, 100), forest(15, 13, 100), forest(16, 12, 100), forest(16, 13, 100)];

    Rig lumberjacks(int n, {Map<ResourceType, int>? stock}) {
      final units = [for (var i = 0; i < n; i++) unitAt(UnitType.lumberjack, 12, 12, id: 'l${i.toString().padLeft(2, '0')}')];
      var s = withCity(world(testMap(size: 30, tiles: forests), units));
      if (stock != null) {
        var r = ResourcesCollection.empty();
        for (final e in stock.entries) {
          r = r.add(e.key, e.value);
        }
        s = s.updatePlayerResources('player', r);
      }
      final rig = Rig(s);
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.build));
      return rig;
    }

    int camps(Rig r) => r.state.buildings.where((b) => b.type == BuildingType.lumberCamp).length;

    test('every lumberjack builds a camp of its own, on different tiles, with no limit', () {
      final rig = lumberjacks(6, stock: {ResourceType.wood: 100000, ResourceType.stone: 100000, ResourceType.iron: 100000, ResourceType.food: 100000});
      for (var i = 0; i < 4; i++) {
        rig.round();
      }
      expect(camps(rig), 6);
      final sites = {for (final b in rig.state.buildings.where((b) => b.type == BuildingType.lumberCamp)) b.position};
      expect(sites.length, 6, reason: 'no two camps on one tile');
      expect(rig.state.units.where((u) => u.type == UnitType.lumberjack), isEmpty, reason: 'they became the camps');
    });

    test('without the money every worker goes to its own site and waits there; they build as the money comes', () {
      final cost = ResearchRules.buildCost(withCity(world(testMap(), const [])), 'player', BuildingType.lumberCamp);
      final stock = {for (final e in cost.entries) e.key: e.value * 2};
      final rig = lumberjacks(5, stock: stock);
      rig.round();
      rig.round();
      expect(camps(rig), 2, reason: 'the money is for two');
      final left = rig.state.units.where((u) => u.type == UnitType.lumberjack).toList();
      expect(left.length, 3);
      final sites = <Position>{};
      for (final u in left) {
        final o = rig.runner.orderOf(u.id);
        expect(o?.build, BuildingType.lumberCamp, reason: '${u.id} waits to build, it does not harvest');
        expect(o?.isHarvest, isFalse);
        sites.add(o!.destination!);
      }
      expect(sites.length, 3, reason: 'each waits at a site of its own');
      // Money arrives: the waiting ones build.
      rig.state = rig.state.updatePlayerResources(
          'player', rig.state.getPlayerResources('player').add(ResourceType.wood, 100000).add(ResourceType.stone, 100000).add(ResourceType.iron, 100000).add(ResourceType.food, 100000));
      for (var i = 0; i < 3; i++) {
        rig.round();
      }
      expect(camps(rig), 5);
    });

    test('with no free site a worker stays where it is and tries again next turn', () {
      final rig = lumberjacks(2, stock: {ResourceType.wood: 100000, ResourceType.stone: 100000, ResourceType.iron: 100000, ResourceType.food: 100000});
      // Only one forest tile exists.
      var s = withCity(world(testMap(size: 30, tiles: [forest(14, 12, 100)]), [
        unitAt(UnitType.lumberjack, 12, 12, id: 'a'),
        unitAt(UnitType.lumberjack, 12, 12, id: 'b'),
      ]));
      s = s.updatePlayerResources('player', rig.state.getPlayerResources('player'));
      final one = Rig(s);
      one.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.build));
      one.round();
      one.round();
      expect(one.state.buildings.where((b) => b.type == BuildingType.lumberCamp).length, 1);
      final idle = one.state.units.where((u) => u.type == UnitType.lumberjack).toList();
      expect(idle.length, 1);
      expect(one.runner.hasOrder(idle.single.id), isFalse);
      expect(idle.single.position, const Position(x: 12, y: 12));
    });

    test('a farm site is a wheat field, harvested or not, and iron is no mine site', () {
      expect(AutoWorkerService.fits(BuildingType.farm, food(1, 1, 50)), isTrue);
      expect(AutoWorkerService.fits(BuildingType.farm, food(1, 1, 0)), isTrue);
      expect(AutoWorkerService.fits(BuildingType.farm, Tile(position: const Position(x: 1, y: 1), type: TileType.grass)), isFalse);
      expect(AutoWorkerService.fits(BuildingType.mine, iron(1, 1, 50)), isFalse);
      expect(AutoWorkerService.fits(BuildingType.mine, stone(1, 1, 50)), isTrue);
      expect(AutoWorkerService.fits(BuildingType.lumberCamp, forest(1, 1, 50)), isTrue);
    });

    test('farmers build farms and miners build mines the same way', () {
      final units = [
        for (var i = 0; i < 3; i++) unitAt(UnitType.farmer, 12, 12, id: 'f$i'),
        for (var i = 0; i < 2; i++) unitAt(UnitType.miner, 12, 12, id: 'm$i'),
      ];
      var s = withCity(world(testMap(size: 30, tiles: [
        stone(15, 12, 100),
        stone(16, 12, 100),
        for (var x = 15; x <= 17; x++) food(x, 14, 0),
      ]), units));
      s = s.updatePlayerResources(
          'player', ResourcesCollection.empty().add(ResourceType.wood, 100000).add(ResourceType.stone, 100000).add(ResourceType.iron, 100000).add(ResourceType.food, 100000));
      final rig = Rig(s);
      rig.runner.setAutopilot(const WorkerAutopilot()
          .withMode(UnitType.farmer, WorkerMode.build)
          .withMode(UnitType.miner, WorkerMode.build));
      for (var i = 0; i < 5; i++) {
        rig.round();
      }
      int count(BuildingType t) => rig.state.buildings.where((b) => b.type == t).length;
      expect(count(BuildingType.farm), 3);
      expect(count(BuildingType.mine), 2);
    });
  });

  group('saving', () {
    test('the settings and the workers left alone survive a save', () {
      final rig = Rig(world(testMap(tiles: [forest(8, 2, 300)]), [unitAt(UnitType.lumberjack, 2, 2, id: 'l')]));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.lumberjack, WorkerMode.harvest).withMode(UnitType.miner, WorkerMode.build));
      rig.runner.clearOrder('l');
      final json = rig.runner.workersToJson()!;
      expect(json['modes'], {'lumberjack': 'harvest', 'miner': 'build'});
      expect(json['handsOff'], ['l']);

      final other = Rig(rig.state);
      other.runner.restoreWorkers(json);
      expect(other.runner.autopilot, rig.runner.autopilot);
      expect(other.runner.isHandsOff('l'), isTrue);
    });

    test('off is saved as nothing, and a save without it loads as off', () {
      final rig = Rig(world(testMap(), const []));
      expect(rig.runner.workersToJson(), isNull);
      rig.runner.restoreWorkers(const {});
      expect(rig.runner.autopilot.isOn, isFalse);
      rig.runner.restoreWorkers('garbage');
      expect(rig.runner.autopilot.isOn, isFalse);
    });

    test('a new game starts with the autopilot off', () {
      final rig = Rig(world(testMap(), const []));
      rig.runner.setAutopilot(const WorkerAutopilot().withMode(UnitType.farmer, WorkerMode.harvest));
      rig.runner.clearAll();
      expect(rig.runner.autopilot.isOn, isFalse);
    });

    test('the key of the save is its own', () {
      expect(AutoHarvestSave.workersKeyFor('slot1'), 'auto_workers_slot1');
    });
  });
}
