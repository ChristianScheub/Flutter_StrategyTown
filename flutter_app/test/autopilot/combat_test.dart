// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/combat_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/conductor_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/combat_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';
import 'package:game_ai/internals.dart';

GameState battle() => world(
  testMap(),
  [
    unitAt(UnitType.tank, 5, 5, id: 'tank'),
    unitAt(UnitType.soldierTroop, 6, 5, owner: 'ai_player', id: 'foe'),
  ],
  war: true,
  buildings: [
    Building.create(
      BuildingType.cityCenter,
      const Position(x: 5, y: 5),
      ownerID: 'player',
    ),
    Building.create(
      BuildingType.cityCenter,
      const Position(x: 12, y: 5),
      ownerID: 'ai_player',
    ),
  ],
).copyWith(turn: 60);

void main() {
  setUp(() => GameRng.seed(17));
  test(
    'manual orders, rotation, exclusions, pause and spent actions win over combat',
    () {
      var state = battle();
      final orders = <GameCommand>[];
      var march = true;
      final healing = {'tank'};
      final runner = CombatRunner(
        read: () => state,
        dispatch: (order) {
          final result = executeCommand(state, order);
          if (result.ok) {
            orders.add(order);
            state = result.state;
          }
          return result;
        },
        hasOrder: (id) => march && id == 'tank',
        rotating: () => healing,
      );
      runner.choose(CombatStance.attack);
      runner.exclude('tank', true);
      runner.exclude('destroyed', true);
      final saved = runner.toJson();
      expect(saved!['excluded'], ['tank']);
      runner.restore(null);
      expect(runner.enabled, isFalse);
      runner.restore(saved);
      expect(runner.enabled, isTrue);
      expect(runner.excluded('tank'), isTrue);
      runner.paused = false;
      runner.startTurn('player');
      runner.exclude('tank', false);
      runner.startTurn('player');
      march = false;
      runner.startTurn('player');
      healing.clear();
      runner.paused = true;
      runner.startTurn('player');
      runner.paused = false;
      final fresh = state;
      state = state.copyWith(
        units: [
          for (final u in state.units)
            u.id == 'tank' ? u.copyWith(actionsLeft: 1) : u,
        ],
      );
      runner.startTurn('player');
      expect(orders, isEmpty);
      state = fresh;
      runner.startTurn('player');
      expect(orders.whereType<Attack>(), isNotEmpty);
      expect(orders.every((c) => c is Attack || c is MoveUnit), isTrue);
      expect(state.currentPlayerId, 'player');
      expect(state.turn, 60);
    },
  );

  test(
    'command boundary protects transports, strategic weapons, civilians and diplomacy',
    () {
      final s = battle();
      final state = s.copyWith(
        units: [
          ...s.units,
          unitAt(UnitType.nuclearWarhead, 3, 5, id: 'nuke'),
          unitAt(UnitType.gasArtillery, 3, 6, id: 'gas'),
          unitAt(UnitType.galleon, 4, 6, id: 'ship'),
          unitAt(UnitType.miner, 4, 7, id: 'miner'),
        ],
        cargo: {
          'ship': ['tank'],
        },
      );
      final session = CombatSession(
        state,
        'player',
        (c) => fail('Unexpected ${c.type}'),
        {'tank'},
      );
      const p = Position(x: 6, y: 5);
      for (final c in <GameCommand>[
        for (final id in ['tank', 'gas', 'nuke', 'foe'])
          Attack('player', id, p),
        MoveUnit('player', 'ship', p),
        MoveUnit('player', 'miner', p),
        Disembark('player', 'tank', p),
        DeclareWar('player', 'ai_player'),
        TrainUnit('player', 'city', UnitType.soldierTroop),
        UpgradeBuilding('player', 'city'),
        StartResearch('player', 'uni', 'tools'),
      ]) {
        expect(session.issue(c).ok, isFalse, reason: c.type);
      }
    },
  );

  test(
    'automatic combat waits for the turn lock and runs once, even after repeated notifications',
    () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final state = battle();
      c.read(gameStateProvider.notifier).updateState(state);
      c
          .read(autopilotHubProvider)
          .update(HubSettings.standard.withMode(ControlMode.selective));
      final runner = c.read(combatAutopilotProvider)..choose(CombatStance.attack);
      var reports = 0;
      runner.addListener(() => reports++);
      final conductor = c.read(autopilotConductorProvider);
      final previous = state.copyWith(turn: state.turn - 1);
      c.read(turnRunningProvider.notifier).state = true;
      conductor.observe(previous, state);
      conductor.observe(previous, state);
      await Future<void>.delayed(Duration.zero);
      expect(reports, 0);
      c.read(turnRunningProvider.notifier).state = false;
      await Future<void>.delayed(Duration.zero);
      expect(reports, 1);
      expect(runner.report, contains('1 attack'));
      expect(c.read(gameStateProvider).turn, state.turn);
      // The switch stays on, no UI, approval or manual run between turns.
      final next = battle().copyWith(turn: state.turn + 1);
      c.read(gameStateProvider.notifier).updateState(next);
      conductor.observe(state, next);
      await Future<void>.delayed(Duration.zero);
      expect(reports, 2);
      expect(runner.report, contains('Round 61'));
      expect(runner.report, contains('1 attack'));
      conductor.observe(next, next.copyWith(turn: next.turn + 1));
      conductor.clear();
      await Future<void>.delayed(Duration.zero);
      expect(reports, 2);
    },
  );

  test('the choice between me, defending and attacking is saved; older games attack', () {
    var state = battle();
    CombatRunner runner() => CombatRunner(
      read: () => state,
      dispatch: (order) => executeCommand(state, order),
      hasOrder: (_) => false,
      rotating: () => const {},
    );
    final chosen = runner();
    expect(chosen.stance, CombatStance.manual);
    chosen.choose(CombatStance.defend);
    final saved = chosen.toJson()!;
    expect(saved['defend'], ['player']);
    expect((runner()..restore(saved)).stance, CombatStance.defend);
    chosen.choose(CombatStance.attack);
    expect(chosen.toJson(), isNot(contains('defend')));
    // A save from before the choice existed: the AI was on, and it attacked.
    expect((runner()..restore({'players': ['player'], 'excluded': <String>[]})).stance, CombatStance.attack);
    chosen.choose(CombatStance.manual);
    expect(chosen.toJson(), isNull);
  });

  test('every choice has its name and its explanation', () {
    for (final v in CombatStance.values) {
      for (final key in ['combatAutopilotSheet:stance.${v.name}', 'combatAutopilotSheet:stanceHelp.${v.name}']) {
        expect(tr(key), isNot(anyOf(key, key.split(':').last)), reason: key);
      }
    }
  });

  test('a city lost while the AI only defends is called out', () {
    final before = battle();
    const capture = CityCapture(
      round: 60, cityId: 'c', cityName: 'Riverford', x: 5, y: 5,
      taker: 'ai_player', victim: 'player', oldLevel: 2, newLevel: 1, newRadius: 2,
      loot: {}, gained: 0,
    );
    final after = before.copyWith(events: before.events.copyWith(captures: const [capture]));
    final lines = RoundReport.notRetakenNews(before, after, 'player');
    expect(lines.single.text, 'Riverford was lost. AI defends will not retake it.');
    expect(RoundReport.notRetakenNews(after, after, 'player'), isEmpty, reason: 'told once');
    expect(RoundReport.notRetakenNews(before, after, 'ai_player'), isEmpty);
  });

  testWidgets(
    'selective hub excludes a unit, runs now, and pauses on manual takeover',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: AutopilotHub())),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(AutopilotHub)),
      );
      c.read(gameStateProvider.notifier).updateState(battle());
      Future<void> tap(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      await tap('hubMode-selective');
      await tap('hubArea-combat');
      expect(find.byKey(const ValueKey('combatRun')), findsNothing, reason: 'Me: nothing to run');
      await tap('combatStance-attack');
      // The list shows no internal ids.
      expect(find.text('tank'), findsNothing);
      expect(find.textContaining('HP · '), findsNothing);
      c.read(turnRunningProvider.notifier).state = true;
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('combatRun')))
            .onPressed,
        isNull,
      );
      c.read(turnRunningProvider.notifier).state = false;
      await tester.pump();
      final runner = c.read(combatAutopilotProvider);
      expect(runner.enabled, isTrue);
      await tap('combatExclude-tank');
      await tap('combatRun');
      expect(runner.report, contains('0 attacks'));
      await tap('combatExclude-tank');
      await tap('combatRun');
      expect(runner.report, contains('1 attack'));
      final hub = c.read(autopilotHubProvider);
      hub.update(hub.settings.withMode(ControlMode.full));
      expect(runner.paused, isTrue);
      hub.update(hub.settings.withMode(ControlMode.manual));
      expect(runner.paused, isTrue);
    },
  );
}
