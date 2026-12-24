// Pictures of the whole autopilot (hub, workers, research, architects, training, plan window, planned buildings): runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/combat_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/combat_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/research_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/research_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/training_provider.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  const me = 'ai_player_1';
  late GameState base;
  late Position capital;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    final played = withHuman(playedGame(seed: 5, rounds: 45), me);
    final city = played.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
    capital = city.position;
    // Workers that were just trained next to the capital.
    Unit at(UnitType t, int dx, int dy) =>
        UnitFactory.createUnit(t, Position(x: capital.x + dx, y: capital.y + dy), ownerID: me);
    final workers = [
      for (var i = 0; i < 6; i++) at(UnitType.lumberjack, i % 3 - 1, 1 + i ~/ 3),
      for (var i = 0; i < 8; i++) at(UnitType.farmer, i % 4 - 2, -1 - i ~/ 4),
      for (var i = 0; i < 2; i++) at(UnitType.miner, 2, i),
    ];
    var s = played.copyWith(units: [...played.units, ...workers]);
    s = s.updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 3000000)}));
    base = s;
  });

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (!details.exceptionAsString().contains('overflowed')) onError?.call(details);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {Size size = desktop, Position? at}) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(cameraPosition: at ?? state.cameraPosition));
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    final controller = c.read(gameMapControllerProvider)!;
    controller.setZoom?.call(0.6);
    if (at != null) controller.jumpToPosition?.call(at);
    await settle(tester);
    // The introduction of the era stays until it is tapped away.
    for (var i = 0; i < 4; i++) {
      final ok = find.text('Understood');
      if (ok.evaluate().isNotEmpty) {
        await tester.tap(ok.first);
        await settle(tester, frames: 6);
        break;
      }
      await settle(tester, frames: 6);
    }
    // The areas work in Selective.
    final hubState = c.read(autopilotHubProvider);
    hubState.update(hubState.settings.withMode(ControlMode.selective));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }


  const all = [
    ('3d-desktop', desktop),
    ('3d-phone', phone),
  ];

  Future<void> openMenuTo(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await settle(tester, frames: 6);
    await tester.tap(find.byKey(const ValueKey('more-autopilot')));
    await settle(tester, frames: 6);
    if (key != 'hub') {
      await tester.scrollUntilVisible(find.byKey(ValueKey('hubArea-$key')), 120,
          scrollable: find.descendant(of: find.byKey(const ValueKey('autopilotHub')), matching: find.byType(Scrollable)).first);
      await settle(tester, frames: 2);
      await tester.tap(find.byKey(ValueKey('hubArea-$key')));
      await settle(tester, frames: 6);
    }
  }

  for (final (label, size) in all) {
    shotTest('hub $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      c.read(autoHarvestProvider).restoreWorkers({
        'modes': {'lumberjack': 'build', 'farmer': 'harvest'},
      });
      c.read(researchAutopilotProvider).update(const ResearchSettings(enabled: true));
      await openMenuTo(tester, 'hub');
      await shoot(tester, '01-hub-$label');
    });

    shotTest('workers $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      c.read(autoHarvestProvider).restoreWorkers({
        'modes': {'lumberjack': 'build', 'farmer': 'harvest'},
      });
      await openMenuTo(tester, 'workers');
      await shoot(tester, '02-workers-$label');
    });

    shotTest('research $label', (tester) async {
      await open(tester, base, size: size, at: capital);
      await openMenuTo(tester, 'research');
      await shoot(tester, '03-research-$label');
    });

    shotTest('architects $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      final city = base.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
      final a = c.read(architectAutopilotProvider);
      a.add(city.id, BuildingType.defensiveTower);
      a.add(city.id, BuildingType.library);
      await openMenuTo(tester, 'architects');
      await shoot(tester, '04-architects-$label');
    });

    shotTest('plan window $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      final city = base.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
      final a = c.read(architectAutopilotProvider);
      a.add(city.id, BuildingType.defensiveTower);
      a.add(city.id, BuildingType.library);
      a.add(city.id, BuildingType.wall);
      final t = c.read(trainingAutopilotProvider);
      t.add(city.id, UnitType.farmer, 3);
      t.add(city.id, UnitType.lumberjack, 1, everyRound: true);
      await openMenuTo(tester, 'training');
      await shoot(tester, '05-training-$label');
      await tester.tap(find.byKey(ValueKey('trainingCity-${city.id}')));
      await settle(tester, frames: 6);
      await shoot(tester, '06-plan-window-$label');
    });

    shotTest('planned buildings on the map $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      final city = base.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
      final a = c.read(architectAutopilotProvider);
      a.add(city.id, BuildingType.defensiveTower);
      a.add(city.id, BuildingType.library);
      a.add(city.id, BuildingType.wall);
      a.update(const ArchitectSettings(enabled: true, trainArchitect: false, reserve: 40));
      await settle(tester, frames: 12);
      await shoot(tester, '07-planned-buildings-$label');
    });

    shotTest('repair and rotation $label', (tester) async {
      await open(tester, base, size: size, at: capital);
      await openMenuTo(tester, 'repair');
      await shoot(tester, '10-repair-$label');
    });

    shotTest('rotation $label', (tester) async {
      await open(tester, base, size: size, at: capital);
      await openMenuTo(tester, 'rotation');
      await shoot(tester, '11-rotation-$label');
    });

    shotTest('worker chip $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      final farmer = base.units.firstWhere((u) => u.ownerID == me && u.type == UnitType.farmer);
      c.read(gameControllerProvider).selectUnit(farmer.id);
      await settle(tester, frames: 10);
      await shoot(tester, '08-worker-chip-$label');
    });
  }

  // Saving up in the money order, and who commands the troops.
  for (final (label, size) in all) {
    shotTest('save up $label', (tester) async {
      final low = base.updatePlayerResources(
          me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 45)}));
      final c = await open(tester, low, size: size, at: capital);
      c.read(autoHarvestProvider).restoreWorkers({
        'modes': {'lumberjack': 'harvest', 'farmer': 'harvest'},
      });
      c.read(researchAutopilotProvider).update(const ResearchSettings(enabled: true));
      final city = low.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
      c.read(trainingAutopilotProvider)
        ..add(city.id, UnitType.farmer, 3)
        ..setEnabled(true);
      final hub = c.read(autopilotHubProvider);
      hub.update(hub.settings.withSaving(AutopilotArea.research, true));
      await openMenuTo(tester, 'hub');
      await tester.scrollUntilVisible(find.byKey(const ValueKey('hubOrder-repair')), 120,
          scrollable: find.descendant(of: find.byKey(const ValueKey('autopilotHub')), matching: find.byType(Scrollable)).first);
      await settle(tester, frames: 4);
      await shoot(tester, '16-save-up-$label');
    });

    shotTest('combat stance $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      c.read(combatAutopilotProvider).choose(CombatStance.defend);
      await openMenuTo(tester, 'combat');
      await settle(tester, frames: 4);
      await shoot(tester, '17-combat-stance-$label');
    });
  }

  // The same on a narrow phone with large text, with two areas saving for the same resources.
  shotTest('narrow large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final low = base.updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 75)}));
    final c = await open(tester, low, size: const Size(360, 800), at: capital);
    c.read(researchAutopilotProvider).update(const ResearchSettings(enabled: true));
    final city = low.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
    c.read(architectAutopilotProvider)
      ..add(city.id, BuildingType.defensiveTower)
      ..update(const ArchitectSettings(enabled: true, trainArchitect: false, reserve: 0));
    c.read(trainingAutopilotProvider)
      ..add(city.id, UnitType.farmer, 3)
      ..setEnabled(true);
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withSaving(AutopilotArea.research, true).withSaving(AutopilotArea.architects, true));
    // The notices of the areas go away before the picture.
    await settle(tester, frames: 80, realMs: 5);
    await openMenuTo(tester, 'hub');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('hubOrder-repair')), 120,
        scrollable: find.descendant(of: find.byKey(const ValueKey('autopilotHub')), matching: find.byType(Scrollable)).first);
    await settle(tester, frames: 4);
    await shoot(tester, '16-save-up-narrow-large-text');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('hubArea-combat')), -120,
        scrollable: find.descendant(of: find.byKey(const ValueKey('autopilotHub')), matching: find.byType(Scrollable)).first);
    await settle(tester, frames: 4);
    c.read(combatAutopilotProvider).choose(CombatStance.defend);
    await tester.tap(find.byKey(const ValueKey('hubArea-combat')));
    await settle(tester, frames: 6);
    await shoot(tester, '17-combat-stance-narrow-large-text');
  });

  // The control modes: the hub in each mode, the chip, the digest of a round.
  for (final (label, size) in all) {
    shotTest('modes $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      final hub = c.read(autopilotHubProvider);
      hub.update(hub.settings.withMode(ControlMode.manual));
      await settle(tester, frames: 6);
      await shoot(tester, '12-chip-manual-$label');
      await openMenuTo(tester, 'hub');
      await shoot(tester, '13-hub-manual-$label');
      await tester.tap(find.byKey(const ValueKey('hubMode-full')));
      await settle(tester, frames: 6);
      await shoot(tester, '14-hub-full-draft-$label');
    });

    shotTest('full running $label', (tester) async {
      final c = await open(tester, base, size: size, at: capital);
      c.read(modeRunnerProvider).handOver(const FullSettings(level: 'easy'));
      await settle(tester, frames: 20);
      await shoot(tester, '15-digest-$label');
    });
  }
}
