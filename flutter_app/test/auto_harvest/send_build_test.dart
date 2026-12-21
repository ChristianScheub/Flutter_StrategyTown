// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/send_build.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/send_build_sheet.dart';
import 'package:flutter_city_frontend/widgets/travel_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

/// A runner on [s] that gives its commands to the game, and the notices it
/// gave.
(AutoHarvestRunner, List<AutoNotice>, GameState Function()) runnerOn(GameState s) {
  var state = s;
  final notices = <AutoNotice>[];
  final runner = AutoHarvestRunner(
      read: () => state,
      dispatch: (c) {
        final r = executeCommand(state, c);
        if (r.ok) state = r.state;
        return r;
      },
      schedule: (f) => f());
  runner.onNotices = notices.addAll;
  return (runner, notices, () => state);
}

GameState broke(GameState s) => s.updatePlayerResources('player', ResourcesCollection.empty());

/// An own fortress next to ([x], [y]): a tower only goes up where it touches land of an own city, tower or fortress.
List<Building> landAt(int x, int y) => [Building.create(BuildingType.fortress, Position(x: x - 1, y: y), ownerID: 'player')];

void main() {
  test('an automatic tower trip stops before walking onto newly claimed land even at war', () {
    const goal = Position(x: 10, y: 10);
    final unit = unitAt(UnitType.architect, 3, 10, id: 'a');
    final initial = world(testMap(), [unit], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 4, y: 10), ownerID: 'player'),
    ], war: true);
    const order = AutoOrder.travel(goal, build: BuildingType.defensiveTower, auto: true);
    expect(AutoTravelService.planUnit(initial, 'player', 'a', order).steps, isNotEmpty);
    final changed = initial.copyWith(buildings: [...initial.buildings,
      Building.create(BuildingType.farm, const Position(x: 11, y: 10), ownerID: 'ai_player')]);
    final plan = AutoTravelService.planUnit(changed, 'player', 'a', order);
    expect(plan.steps, isEmpty);
    expect(plan.dropped, {'a'});
    expect(plan.notices.single.kind, AutoNoticeKind.buildFailed);
    expect(plan.notices.single.text, contains('another player'));
  });

  group('the order', () {
    test('keeps the building in its JSON; older saves just go', () {
      const order = AutoOrder.travel(Position(x: 4, y: 5), build: BuildingType.lumberCamp);
      expect(order.toJson(), {
        'travel': {'x': 4, 'y': 5},
        'build': 'lumberCamp'
      });
      expect(AutoOrder.fromJson(order.toJson()), order);
      expect(AutoOrder.fromJson({'travel': {'x': 4, 'y': 5}}), const AutoOrder.travel(Position(x: 4, y: 5)));
      expect(AutoOrder.fromJson({'travel': {'x': 4, 'y': 5}, 'build': 'castle'})!.build, isNull);
      expect(order == const AutoOrder.travel(Position(x: 4, y: 5)), isFalse);
    });
  });

  group('what can be built there', () {
    test('a lumberjack: its camp on a forest, preselected; not on grass', () {
      final s = world(testMap(tiles: [forest(8, 2, 30)]), [unitAt(UnitType.lumberjack, 2, 2, id: 'l')]);
      final unit = GameState.unitById(s.units, 'l')!;
      expect(SendBuild.isBuilder(s, unit), isTrue);
      final atForest = SendBuild.options(s, unit, const Position(x: 8, y: 2));
      expect(atForest.map((o) => o.type), [BuildingType.lumberCamp]);
      expect(atForest.single.enabled, isTrue);
      expect(SendBuild.preselect(unit, atForest), BuildingType.lumberCamp);
      final atGrass = SendBuild.options(s, unit, const Position(x: 6, y: 6));
      expect(atGrass.single.enabled, isFalse);
      expect(SendBuild.blockedText(atGrass.single), 'Not on this tile');
      expect(SendBuild.preselect(unit, atGrass), isNull);
    });

    test('an architect just goes by default; unaffordable ones still count, waiting', () {
      final s = broke(world(testMap(), [unitAt(UnitType.architect, 2, 2, id: 'a')], buildings: landAt(9, 9)));
      final unit = GameState.unitById(s.units, 'a')!;
      final options = SendBuild.options(s, unit, const Position(x: 9, y: 9));
      expect(options, isNotEmpty);
      expect(options.any((o) => o.type == BuildingType.defensiveTower && o.waits), isTrue);
      expect(SendBuild.preselect(unit, options), isNull);
    });

    test('a unit without actions left is still a builder; a soldier is not', () {
      final s = world(testMap(), [
        unitAt(UnitType.lumberjack, 2, 2, id: 'l').copyWith(actionsLeft: 0),
        unitAt(UnitType.knight, 3, 3, id: 'k'),
      ]);
      expect(SendBuild.isBuilder(s, GameState.unitById(s.units, 'l')!), isTrue);
      expect(SendBuild.isBuilder(s, GameState.unitById(s.units, 'k')!), isFalse);
    });
  });

  group('on arrival', () {
    test('the lumberjack walks to the forest and builds its camp there', () {
      final (runner, notices, read) =
          runnerOn(world(testMap(tiles: [forest(4, 2, 30)]), [unitAt(UnitType.lumberjack, 2, 2, id: 'l')]));
      expect(runner.setTravel('l', const Position(x: 4, y: 2), build: BuildingType.lumberCamp), isNull);
      final s = read();
      expect(runner.hasOrder('l'), isFalse);
      expect(GameState.unitById(s.units, 'l'), isNull, reason: 'the camp uses the lumberjack up');
      expect(s.getBuildingAt(const Position(x: 4, y: 2))?.type, BuildingType.lumberCamp);
      expect(notices.map((n) => n.text), contains('Lumberjack built a Lumber Camp at (4, 2)'));
    });

    test('without the resources it waits there, says so once, and builds when it can', () {
      final start = broke(world(testMap(), [unitAt(UnitType.architect, 3, 3, id: 'a')], buildings: landAt(3, 3)));
      const goal = Position(x: 3, y: 3);
      final placed = start.copyWith(units: [
        for (final u in start.units)
          if (u.id == 'a') u.copyWith(position: const Position(x: 2, y: 3)) else u
      ]);
      final (runner, notices, read) = runnerOn(placed);
      expect(runner.setTravel('a', goal, build: BuildingType.defensiveTower), isNull);
      runner.runTurn();
      runner.runTurn();
      expect(runner.hasOrder('a'), isTrue);
      expect(GameState.unitById(read().units, 'a')!.position, goal);
      final waiting = notices.where((n) => n.kind == AutoNoticeKind.waitingToBuild).toList();
      expect(waiting, hasLength(1));
      expect(waiting.single.text, startsWith('Architect is waiting at (3, 3): needs '));
      expect(waiting.single.text, endsWith('to build Defensive Tower'));
    });

    test('a tile that is taken ends the order with the reason', () {
      final s = world(testMap(), [unitAt(UnitType.architect, 3, 3, id: 'a')],
          buildings: [Farm.create(const Position(x: 3, y: 3), ownerID: 'player')]);
      final unit = GameState.unitById(s.units, 'a')!;
      final plan = AutoTravelService.planUnit(s, 'player', 'a',
          const AutoOrder.travel(Position(x: 3, y: 3), build: BuildingType.defensiveTower));
      expect(plan.dropped, {unit.id});
      expect(plan.notices.single.kind, AutoNoticeKind.buildFailed);
      expect(plan.notices.single.text, "Architect couldn't build Defensive Tower at (3, 3): the tile is taken");
    });

    test('too few actions left: it builds next turn instead of giving up', () {
      final s = world(testMap(), [unitAt(UnitType.architect, 3, 3, id: 'a').copyWith(actionsLeft: 0)], buildings: landAt(3, 3));
      final plan = AutoTravelService.planUnit(s, 'player', 'a',
          const AutoOrder.travel(Position(x: 3, y: 3), build: BuildingType.defensiveTower));
      expect(plan.dropped, isEmpty);
      expect(plan.notices, isEmpty);
      expect(plan.steps, isEmpty);
    });

    test('moving the unit by hand cancels the build order', () {
      final (runner, notices, read) = runnerOn(world(testMap(), [unitAt(UnitType.architect, 2, 2, id: 'a')]));
      final before = read();
      runner.setTravel('a', const Position(x: 20, y: 20), build: BuildingType.defensiveTower);
      final after = read();
      final unit = GameState.unitById(after.units, 'a')!;
      final moved = after.copyWith(units: [
        for (final u in after.units)
          if (u.id == 'a') u.copyWith(position: Position(x: unit.position.x, y: unit.position.y + 1)) else u
      ]);
      expect(before, isNot(same(moved)));
      runner.observe(after, moved);
      expect(runner.hasOrder('a'), isFalse);
      expect(notices.last.text, 'Architect: build order cancelled (commanded by hand)');
    });

    test('the message on sending names the building and the turns', () {
      final (runner, _, read) = runnerOn(world(testMap(), [unitAt(UnitType.architect, 2, 2, id: 'a')]));
      final text = TravelButton.sendTo(runner, read(), 'a', const Position(x: 20, y: 2),
          build: BuildingType.defensiveTower);
      expect(text, matches(RegExp(r'^Architect: heading to \(20, 2\) to build Defensive Tower, about \d+ turns$')));
    });
  });

  group('the sheet', () {
    Future<List<BuildingType?>> pump(WidgetTester tester, GameState s, SendBuildDraft draft) async {
      final chosen = <BuildingType?>[];
      tester.view.physicalSize = const Size(900, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData.dark()),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SendBuildSheet(
              state: s,
              draft: draft,
              turns: 3,
              onChoose: chosen.add,
              onSend: () {},
              onCancel: () {},
            ),
          ),
        ),
      ));
      return chosen;
    }

    testWidgets('a lumberjack at a forest: camp chosen, button says so', (tester) async {
      final s = world(testMap(tiles: [forest(8, 2, 30)]), [unitAt(UnitType.lumberjack, 2, 2, id: 'l')]);
      final chosen =
          await pump(tester, s, const SendBuildDraft('l', Position(x: 8, y: 2), BuildingType.lumberCamp));
      expect(find.text('Send Lumberjack'), findsOneWidget);
      expect(find.text('to (8, 2) · Forest · about 3 turns'), findsOneWidget);
      expect(find.text('Send & build Lumber Camp'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sendBuild:none')));
      expect(chosen, [null]);
    });

    testWidgets('an architect without stone: the tower waits, and says what for', (tester) async {
      final s = broke(world(testMap(), [unitAt(UnitType.architect, 2, 2, id: 'a')], buildings: landAt(9, 9)));
      await pump(tester, s, const SendBuildDraft('a', Position(x: 9, y: 9), BuildingType.defensiveTower));
      expect(find.text('Send & build Defensive Tower'), findsOneWidget);
      expect(find.byKey(const ValueKey('sendBuildWaits')), findsWidgets);
      final info = tester.widget<Text>(find.byKey(const ValueKey('sendBuildInfo'))).data!;
      expect(info, contains('will wait there until you have'));
    });
  });
}
