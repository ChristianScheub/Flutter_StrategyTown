import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/conductor.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/research_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/research_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/training_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/training_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

GameState cityWorld(int food) {
  final s = world(testMap(size: 30), [], buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
  ]);
  return s.updatePlayerResources(
      me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: t == ResourceType.food ? food : 100000)}));
}

int count(GameState s, UnitType t) => s.units.where((u) => u.ownerID == me && u.type == t).length;

void main() {
  test('the conductor runs the areas in the order given, once per turn', () {
    final ran = <String>[];
    var order = [AutopilotArea.upgrades, AutopilotArea.workers, AutopilotArea.training];
    final c = AutopilotConductor(
      order: () => order,
      steps: {for (final a in AutopilotArea.values) a: (p) => ran.add(a.name)},
      schedule: (f) => f(),
    );
    final s = cityWorld(1000);
    final next = s.copyWith(turn: s.turn + 1);
    c.observe(s, next);
    // The areas that cost nothing (rotation, combat, settlers) always go first, the rest in the given order.
    expect(ran, ['rotation', 'combat', 'settlers', 'upgrades', 'workers', 'training']);
    c.observe(s, next); // the same turn again: nothing
    expect(ran.length, 6);
    c.observe(next, next); // no new turn
    expect(ran.length, 6);
  });

  test('a deferred area does not start by itself at a new turn', () {
    var s = cityWorld(1000);
    final train = TrainingRunner(read: () => s, dispatch: (c) {
      final r = executeCommand(s, c);
      if (r.ok) s = r.state;
      return r;
    }, schedule: (f) => f());
    final id = s.buildings.first.id;
    train.add(id, UnitType.farmer, 1);
    train.restore(train.toJson()!..['enabled'] = true);
    train.deferTurn = true;
    final next = s.copyWith(turn: s.turn + 1);
    train.observe(s, next);
    expect(count(s, UnitType.farmer), 0);
    train.startTurn(me);
    expect(count(s, UnitType.farmer), 1);
  });

  /// Training (a farmer, 50 food) and the architects (train an architect, 55 food) want
  /// the same food: whoever the order puts first gets it.
  GameState race(List<AutopilotArea> order) {
    var s = cityWorld(60);
    ActionResult go(GameCommand c) {
      final r = executeCommand(s, c);
      if (r.ok) s = r.state;
      return r;
    }

    final harvest = AutoHarvestRunner(read: () => s, dispatch: go, schedule: (f) => f());
    final train = TrainingRunner(read: () => s, dispatch: go, schedule: (f) => f());
    final arch = ArchitectRunner(
      read: () => s,
      dispatch: go,
      hasOrder: harvest.hasOrder,
      isHandsOff: harvest.isHandsOff,
      assign: harvest.assignBuild,
      schedule: (f) => f(),
    );
    final id = s.buildings.first.id;
    train.add(id, UnitType.farmer, 1);
    train.setRule(id, const TrainRule(reserve: 0));
    train.restore(train.toJson()!..['enabled'] = true);
    arch.add(id, BuildingType.defensiveTower);
    arch.restore(arch.toJson()!..['settings'] = const ArchitectSettings(enabled: true, reserve: 0).toJson());
    final c = AutopilotConductor(
      order: () => order,
      steps: {
        AutopilotArea.training: train.startTurn,
        AutopilotArea.architects: arch.startTurn,
      },
      schedule: (f) => f(),
    );
    c.run(me);
    return s;
  }

  test('the money order decides who gets the scarce food', () {
    final trainFirst = race([AutopilotArea.training, AutopilotArea.architects]);
    expect(count(trainFirst, UnitType.farmer), 1);
    expect(count(trainFirst, UnitType.architect), 0);
    final architectsFirst = race([AutopilotArea.architects, AutopilotArea.training]);
    expect(count(architectsFirst, UnitType.architect), 1);
    expect(count(architectsFirst, UnitType.farmer), 0);
  });

  test('a research runner stays quiet at a new turn when deferred', () {
    final s = cityWorld(1000);
    var calls = 0;
    final r = ResearchRunner(read: () => s, dispatch: (c) {
      calls++;
      return executeCommand(s, c);
    }, schedule: (f) => f())
      ..deferTurn = true;
    r.restore(const ResearchSettings(enabled: true));
    r.observe(s, s.copyWith(turn: s.turn + 1));
    expect(calls, 0);
  });
}
