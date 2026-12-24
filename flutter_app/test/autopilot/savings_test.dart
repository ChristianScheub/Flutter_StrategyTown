// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/l10n/engine_texts.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_runner.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/combat_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/combat_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/research_planner.dart';
import 'package:flutter_city_frontend/services/autopilot/research_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/research_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/savings.dart';
import 'package:flutter_city_frontend/services/autopilot/training_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/training_runner.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

GameState stocked(GameState s, int amount) => s.updatePlayerResources(
    me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: amount)}));

/// A city with a library and a university, the store holding [amount] of everything.
GameState town({int amount = 100000, List<Unit> units = const []}) => stocked(
    world(testMap(size: 30), units, buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
      Building.create(BuildingType.library, const Position(x: 8, y: 10), ownerID: me),
      Building.create(BuildingType.university, const Position(x: 12, y: 10), ownerID: me),
    ]),
    amount);

String cityId(GameState s) => s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter).id;

const everything = {
  ResourceType.wood: 1000000,
  ResourceType.stone: 1000000,
  ResourceType.iron: 1000000,
  ResourceType.food: 1000000,
};

void main() {
  setUp(() => GameRng.seed(7));

  group('the setting', () {
    test('is saved, only for areas that spend, and old saves have none', () {
      var s = HubSettings.standard.withSaving(AutopilotArea.training, true).withSaving(AutopilotArea.research, true);
      expect(s.withSaving(AutopilotArea.repair, true), s, reason: 'repairs cost nothing');
      expect(s.withSaving(AutopilotArea.combat, true), s);
      expect(s.isDefault, isFalse);
      final back = HubSettings.fromJson(s.toJson());
      expect(back.saving, {AutopilotArea.research, AutopilotArea.training});
      expect(s.moved(AutopilotArea.training, -1).saving, s.saving);
      expect(s.withPaused(true).saving, s.saving);
      expect(HubSettings.fromJson({'order': [], 'saving': ['repair', 'nonsense']}).saving, isEmpty);
      expect(HubSettings.fromJson({'order': []}).saving, isEmpty);
      expect(HubSettings.standard.toJson().containsKey('saving'), isFalse);
      s = s.withSaving(AutopilotArea.training, false);
      expect(s.saving, {AutopilotArea.research});
    });
  });

  group('what is held back', () {
    HubSettings settings = const HubSettings(mode: ControlMode.selective);
    final savings = Savings(settings: () => settings, targets: {
      AutopilotArea.research: (_, __) => const SavingTarget('tech', {ResourceType.wood: 80, ResourceType.stone: 50}),
      AutopilotArea.training: (_, __) => const SavingTarget('unit', {ResourceType.wood: 10}),
      AutopilotArea.upgrades: (_, __) => null,
    });
    Map<ResourceType, int> held(AutopilotArea a) => savings.heldFrom(a, town(), me);

    test('comes from the saving areas above only', () {
      settings = const HubSettings(mode: ControlMode.selective, saving: {AutopilotArea.research, AutopilotArea.training});
      expect(held(AutopilotArea.workers), isEmpty, reason: 'first in line');
      expect(held(AutopilotArea.research), isEmpty, reason: 'an area never holds back from itself');
      expect(held(AutopilotArea.architects), {ResourceType.wood: 80, ResourceType.stone: 50});
      expect(held(AutopilotArea.upgrades), {ResourceType.wood: 90, ResourceType.stone: 50});
    });

    test('nothing while everything is stopped or the player plays by hand', () {
      for (final s in [
        const HubSettings(mode: ControlMode.selective, paused: true, saving: {AutopilotArea.research}),
        const HubSettings(saving: {AutopilotArea.research}),
      ]) {
        settings = s;
        expect(held(AutopilotArea.upgrades), isEmpty);
      }
    });

    test('covers the reserve of the saving area, on top of what is held above it', () {
      settings = const HubSettings(mode: ControlMode.selective, saving: {AutopilotArea.research, AutopilotArea.architects});
      final withReserve = Savings(settings: () => settings, targets: {
        AutopilotArea.research: (_, __) => const SavingTarget('tech', {ResourceType.iron: 10}),
        AutopilotArea.architects: (_, __) => const SavingTarget('barracks', {ResourceType.iron: 40}, reserve: 40),
      });
      final held = withReserve.heldFrom(AutopilotArea.training, town(), me)[ResourceType.iron]!;
      // What the architects can spend of exactly that store still pays for both.
      expect(held - (held * 40 / 100).floor() - 10, greaterThanOrEqualTo(40));
      expect(held, 84);
      expect(withReserve.needOf(AutopilotArea.architects, town(), me), {ResourceType.iron: 74});
      expect(withReserve.needOf(AutopilotArea.research, town(), me), {ResourceType.iron: 10});
    });

    test('never takes the store below nothing', () {
      final stock = town(amount: 30).getPlayerResources(me);
      final free = Savings.without(stock, {ResourceType.wood: 80, ResourceType.food: 10});
      expect(free.getAmount(ResourceType.wood), 0);
      expect(free.getAmount(ResourceType.food), 20);
      expect(free.getAmount(ResourceType.stone), 30);
    });
  });

  group('the areas leave it alone', () {
    test('research starts nothing and buys no mastery from what is held', () {
      const s = ResearchSettings(enabled: true);
      final state = town();
      expect(ResearchPlanner.steps(state, me, s).map((e) => e.$1).whereType<StartResearch>(), isNotEmpty);
      expect(ResearchPlanner.steps(state, me, s, held: everything).map((e) => e.$1).whereType<StartResearch>(), isEmpty);
    });

    test('training waits', () {
      var state = town();
      final r = TrainingRunner(read: () => state, dispatch: (c) => executeCommand(state, c), schedule: (f) => f());
      r.add(cityId(state), UnitType.farmer, 1);
      expect(r.plan(state, me), hasLength(1));
      r.held = (_, __) => everything;
      expect(r.plan(state, me), isEmpty);
    });

    test('upgrades keep it in the store', () {
      final farm = Building.create(BuildingType.farm, const Position(x: 9, y: 11), ownerID: me);
      var state = town();
      state = state.copyWith(buildings: [...state.buildings, farm]);
      const s = AutoUpgradeSettings(types: {BuildingType.farm}, maxPayback: 100000, perRound: 1);
      AutoUpgradeResult run(Map<ResourceType, int> held) {
        var live = state;
        return AutoUpgradeResult.run(state, me, s, read: () => live, held: held, dispatch: (c) {
          final r = executeCommand(live, c);
          live = r.state;
          return r;
        });
      }

      expect(run(const {}).upgrades, hasLength(1));
      expect(run(everything).upgrades, isEmpty);
    });

    group('a building the workers put up', () {
      late GameState state;
      final notices = <String>[];
      AutoHarvestRunner runner() => AutoHarvestRunner(
          read: () => state,
          dispatch: (c) {
            final r = executeCommand(state, c);
            if (r.ok) state = r.state;
            return r;
          },
          schedule: (f) => f())
        ..onNotices = (n) => notices.addAll(n.map((AutoNotice x) => x.text));
      int farms() => state.buildings.where((b) => b.type == BuildingType.farm).length;

      setUp(() {
        // On a free field of the city, so that no walking comes before the building.
        state = town(units: [unitAt(UnitType.farmer, 8, 11, id: 'farmer')]);
        // A farm is built on a wheat field only.
        state = state.copyWith(map: state.map.withTile(food(8, 11, 0)));
        notices.clear();
      });

      test('by the autopilot waits and says that the money is saved up', () {
        final r = runner()..held = (area, _, __) => area == AutopilotArea.workers ? everything : const {};
        r.setAutopilot(const WorkerAutopilot({UnitType.farmer: WorkerMode.build}));
        expect(farms(), 0);
        expect(r.savingTarget(state, me)?.cost, ResearchRules.buildCost(state, me, BuildingType.farm));
        expect(notices, contains(tr('savings:waits', args: {'name': 'Farmer', 'what': 'Farm', 'at': '(8, 11)'})));
        r.held = (_, __, ___) => const {};
        state = state.copyWith(turn: state.turn + 1);
        r.startTurn(me);
        expect(farms(), 1);
      });

      test('by the player is never held back', () {
        final r = runner()..held = (_, __, ___) => everything;
        expect(r.setUnitMode('farmer', WorkerMode.build), isTrue);
        expect(farms(), 1);
      });
    });
  });

  test('the architects hold nothing for a built line, nor when nobody could build', () {
    final state = town(units: [unitAt(UnitType.architect, 9, 9, id: 'architect')]);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).updateState(state);
    final architects = c.read(architectAutopilotProvider);
    Map<String, Object> saved(List<Map<String, Object>> jobs, {bool train = false}) => {
          'settings': ArchitectSettings(enabled: true, trainArchitect: train, reserve: 40).toJson(),
          'plans': {cityId(state): jobs},
        };
    const onTheWay = {'id': 1, 'type': 'library', 'x': 8, 'y': 10, 'unit': 'architect'};
    // The library stands already (the town has one there); the line is only cleared on the architects' next run.
    architects.restore(saved([onTheWay]));
    expect(architects.savingTarget(state, me), isNull);

    architects.restore(saved([]));
    architects.add(cityId(state), BuildingType.defensiveTower);
    expect(architects.savingTarget(state, me)?.reserve, 40);
    final nobody = town();
    expect(architects.savingTarget(nobody, me), isNull);
    architects.update(architects.settings.copyWith(trainArchitect: true));
    expect(architects.savingTarget(nobody, me), isNotNull);
  });

  testWidgets('a narrow phone with large text: switches, savings line and the combat choice fit', (tester) async {
    // Tall, so that the lazy list builds every row.
    tester.view.physicalSize = const Size(360, 3600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AutopilotHub())));
    final c = ProviderScope.containerOf(tester.element(find.byType(AutopilotHub)));
    c.read(gameStateProvider.notifier).updateState(town(amount: 45));
    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    String line(String area) => tester.widget<Text>(find.byKey(ValueKey('hubSaveLine-$area'))).data!;

    await tap('hubMode-selective');
    final hub = c.read(autopilotHubProvider);
    expect(find.byKey(const ValueKey('hubSave-repair')), findsNothing);
    expect(tester.widget<Switch>(find.byKey(const ValueKey('hubSave-research'))).onChanged, isNull, reason: 'research is off');
    expect(find.byKey(const ValueKey('hubOff-research')), findsOneWidget, reason: 'the row says why');
    expect(find.byKey(const ValueKey('hubOff-repair')), findsNothing);
    c.read(researchAutopilotProvider).restore(const ResearchSettings(enabled: true));
    c.read(trainingAutopilotProvider)
      ..restore({'enabled': true})
      ..add(cityId(town()), UnitType.farmer, 1);
    hub.update(hub.settings.withSaving(AutopilotArea.training, true));
    await tester.pumpAndSettle();
    expect(line('training'), tr('savings:noneBelow'), reason: 'only training and research are on, research is above');
    hub.update(hub.settings.withSaving(AutopilotArea.training, false));
    await tester.pumpAndSettle();
    await tap('hubSave-research');
    expect(hub.settings.saving, {AutopilotArea.research});
    final tech = ResearchPlanner.ranked(town(), me, const ResearchSettings(enabled: true)).first.tech;
    expect(line('research'), startsWith(tr('savings:heldFor', args: {'name': tech.nameIn(null)})));
    expect(line('research'), contains('45/60'));
    c.read(gameStateProvider.notifier).updateState(town());
    await tester.pumpAndSettle();
    expect(line('research'), contains(tr('savings:ready')));
    expect(find.byKey(const ValueKey('hubOff-research')), findsNothing);
    hub.update(hub.settings.withPaused(true));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hubMoneyPaused')), findsOneWidget);
    expect(find.byKey(const ValueKey('hubSaveLine-research')), findsNothing);
    hub.update(hub.settings.withPaused(false));
    await tester.pumpAndSettle();

    await tap('hubArea-combat');
    await tap('combatStance-defend');
    expect(c.read(combatAutopilotProvider).stance, CombatStance.defend);
    expect(find.text(tr('combatAutopilotSheet:stanceHelp.defend')), findsOneWidget);
    await tap('combatStance-manual');
    expect(find.byKey(const ValueKey('combatRun')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('every area leaves the price of a new capital alone while a countdown runs', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    var state = town();
    final capital = state.buildings.firstWhere((b) => b.type == BuildingType.cityCenter);
    state = state.copyWith(
        turn: 20,
        capitals: {me: capital.id},
        buildings: [...state.buildings, Building.create(BuildingType.cityCenter, const Position(x: 22, y: 22), ownerID: me)]);
    c.read(gameStateProvider.notifier).updateState(state);
    final savings = c.read(autopilotHubProvider).savings;
    expect(savings.heldFrom(AutopilotArea.workers, state, me), isEmpty);
    final lost = CombatRules.captureBuilding(state, capital, 'ai_player');
    expect(lost.capitalClaims, hasLength(1));
    for (final area in AutopilotArea.values) {
      expect(savings.heldFrom(area, lost, me)[ResourceType.iron], 500, reason: area.name);
    }
    // Nothing is kept from the other player.
    expect(savings.heldFrom(AutopilotArea.workers, lost, 'ai_player'), isEmpty);
  });

  test('the hub hands every area what the areas above it save', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = town();
    c.read(gameStateProvider.notifier).updateState(state);
    final hub = c.read(autopilotHubProvider);
    final research = c.read(researchAutopilotProvider);
    final training = c.read(trainingAutopilotProvider);
    final architects = c.read(architectAutopilotProvider);
    final workers = c.read(autoHarvestProvider);
    hub.update(hub.settings.withMode(ControlMode.selective).withSaving(AutopilotArea.research, true));
    expect(training.held!(state, me), isEmpty, reason: 'research is off');
    research.restore(const ResearchSettings(enabled: true));
    final next = ResearchPlanner.ranked(state, me, research.settings).first.tech;
    expect(training.held!(state, me), next.cost);
    expect(architects.held!(state, me), next.cost);
    expect(workers.held!(AutopilotArea.upgrades, state, me), next.cost);
    expect(workers.held!(AutopilotArea.workers, state, me), isEmpty, reason: 'workers come first');
    hub.update(hub.settings.withPaused(true));
    expect(training.held!(state, me), isEmpty);
  });
}
