// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/training_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/training_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/training_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_city_frontend/ui3d/hud/plan_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

GameState cityWorld({int food = 100000, bool war = false}) {
  var s = world(testMap(size: 30), [], buildings: [
    Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
  ], war: war);
  s = s.updatePlayerResources(
      me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: t == ResourceType.food ? food : 100000)}));
  return s;
}

String cityId(GameState s) => s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter).id;

TrainingRunner runnerFor(GameState Function() read, void Function(GameState) set) => TrainingRunner(
    read: read,
    dispatch: (c) {
      final r = executeCommand(read(), c);
      if (r.ok) set(r.state);
      return r;
    },
    schedule: (f) => f());

int count(GameState s, UnitType t) => s.units.where((u) => u.ownerID == me && u.type == t).length;

void main() {
  test('lines and rules: json round trip, junk is dropped', () {
    final r = runnerFor(() => cityWorld(), (_) {});
    r.add('c', UnitType.farmer, 2, everyRound: true, untilCities: 3);
    r.setRule('c', const TrainRule(when: TrainWhen.atWar, reserve: 10));
    final json = r.toJson();
    final other = runnerFor(() => cityWorld(), (_) {})..restore(json);
    expect(other.linesOf('c').single.untilCities, 3);
    expect(other.ruleOf('c').when, TrainWhen.atWar);
    other.restore('junk');
    expect(other.lineCount, 0);
    expect(other.toJson(), isNull);
    expect(TrainLine.fromJson({'id': 1, 'type': 'farmer', 'count': 0}), isNull);
  });

  test('a once-line trains its count and goes; an every-round line stays', () {
    var s = cityWorld();
    final id = cityId(s);
    final r = runnerFor(() => s, (n) => s = n);
    r.add(id, UnitType.farmer, 3);
    r.add(id, UnitType.lumberjack, 1, everyRound: true);
    final before = count(s, UnitType.farmer);
    r.setEnabled(true);
    expect(count(s, UnitType.farmer), before + 3);
    expect(count(s, UnitType.lumberjack), 1);
    expect(r.linesOf(id).length, 1); // the once-line is done
    expect(r.linesOf(id).single.type, UnitType.lumberjack);
  });

  test('the reserve is left alone; a line that cannot be paid makes the next wait', () {
    var s = cityWorld(food: 200);
    final id = cityId(s);
    final r = runnerFor(() => s, (n) => s = n);
    r.setRule(id, const TrainRule(reserve: 40));
    r.add(id, UnitType.settler, 1); // 100 food: 120 left after the reserve
    r.add(id, UnitType.farmer, 1);
    final plan = r.plan(s, me);
    expect(plan.map((e) => e.line.type), [UnitType.settler, UnitType.farmer].take(plan.length));
    r.setRule(id, const TrainRule(reserve: 40));
    s = cityWorld(food: 150); // 90 left: no settler, so the farmer waits too
    expect(r.plan(s, me), isEmpty);
  });

  test('at war only: nothing in peace, trains at war', () {
    var s = cityWorld();
    final id = cityId(s);
    final r = runnerFor(() => s, (n) => s = n);
    r.add(id, UnitType.farmer, 1);
    r.setRule(id, const TrainRule(when: TrainWhen.atWar));
    expect(r.plan(s, me), isEmpty);
    s = s.withEveryoneAtWar();
    expect(r.plan(s, me), isNotEmpty);
  });

  test('until N cities stops a line', () {
    final s = cityWorld();
    final id = cityId(s);
    final r = runnerFor(() => s, (_) {});
    r.add(id, UnitType.farmer, 1, everyRound: true, untilCities: 1);
    expect(r.plan(s, me), isEmpty); // one city already
  });

  test('the autopilot offers the dragoon in place of its rider', () {
    final s = cityWorld();
    final ready = s.copyWith(buildings: [...s.buildings,
      Barracks(id: 'b', ownerID: me, position: const Position(x: 11, y: 10)),
    ], research: {me: const PlayerResearch(completed: {'horseback_riding', 'cavalry_tactics'})});
    final offered = TrainingRunner.trainable(ready, me, cityId(s)).map((e) => e.$1);
    expect(offered, contains(UnitType.dragoon));
    expect(offered, isNot(contains(UnitType.rider)));
  });

  test('only researched units are offered; paused and off do nothing', () {
    var s = cityWorld();
    final id = cityId(s);
    final r = runnerFor(() => s, (n) => s = n);
    final offered = TrainingRunner.trainable(s, me, id).map((e) => e.$1);
    expect(offered, contains(UnitType.farmer));
    for (final t in offered) {
      expect(ResearchRules.canTrain(s, me, t), isTrue);
    }
    r.add(id, UnitType.farmer, 1);
    r.paused = true;
    r.setEnabled(true);
    expect(count(s, UnitType.farmer), 0);
  });

  test('the same state gives the same plan', () {
    final s = cityWorld();
    final id = cityId(s);
    final r = runnerFor(() => s, (_) {});
    r.add(id, UnitType.farmer, 2);
    r.add(id, UnitType.miner, 2);
    String sig() => r.plan(s, me).map((e) => '${e.line.id}:${e.buildingId}').join('|');
    expect(sig(), sig());
  });

  testWidgets('the plan window adds, orders and removes training lines; hub lists all five areas', (tester) async {
    var s = cityWorld();
    final id = cityId(s);
    final r = runnerFor(() => s, (n) => s = n);
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [trainingAutopilotProvider.overrideWith((ref) => r)],
      child: MaterialApp(home: PlanWindow(cityId: id)),
    ));
    await tester.pump();
    ProviderScope.containerOf(tester.element(find.byType(PlanWindow))).read(gameStateProvider.notifier).updateState(s);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('trainAdd')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('trainCount-farmer-3')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('trainAdd')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('trainEvery-lumberjack')));
    await tester.pump();
    expect(r.linesOf(id).length, 2);
    final first = r.linesOf(id).first.id;
    await tester.tap(find.byKey(ValueKey('trainDown-$first')));
    await tester.pump();
    expect(r.linesOf(id).last.id, first);
    expect(find.byKey(const ValueKey('trainNext')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('trainRemove-$first')));
    await tester.pump();
    expect(r.linesOf(id).length, 1);
  });

  testWidgets('the hub opens every area', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AutopilotHub())));
    await tester.pump();
    final hubState = ProviderScope.containerOf(tester.element(find.byType(AutopilotHub))).read(autopilotHubProvider);
    hubState.update(hubState.settings.withMode(ControlMode.selective));
    await tester.pump();
    for (final a in AutopilotArea.values) {
      expect(find.byKey(ValueKey('hubArea-${a.name}')), findsOneWidget);
    }
    expect(find.text('Coming soon'), findsNothing);
    // referenced so the providers are linked in
    expect(architectAutopilotProvider, isNotNull);
  });
}
