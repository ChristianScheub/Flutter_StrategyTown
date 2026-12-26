// A game begun from the main menu exists before its game screen opens, so the screen hears nothing of its start. The
// orders, the autopilots and their "this turn is done" marks outlive the screen: they must begin again for that game.
// Otherwise a unit sent somewhere walks once, when it is sent, and never again (the turns count as done since the game
// before), and the orders of the game before run on the units of this one.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_provider.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/round_digest.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AutoHarvestSave.pendingOrders = null;
    AutoHarvestSave.pendingWorkers = null;
    AutoHarvestSave.pendingUpgrade = null;
    AutoHarvestSave.pendingHub = null;
    AutoHarvestSave.pendingAreas = null;
  });
  setUpAll(Campaign.install);
  tearDown(GameRng.unseed);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  ProviderContainer newApp(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The test font is much wider than the real one: an overflow is not what this is about.
    final report = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) report(details);
    };
    addTearDown(() => FlutterError.onError = report);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  Future<void> openScreen(WidgetTester tester, ProviderContainer c) async {
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: GameScreen())));
    await settle(tester);
  }

  /// Back to the main menu: the screen goes, the providers stay.
  Future<void> leaveScreen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  Future<void> startMission(WidgetTester tester, ProviderContainer c) async {
    final mission = Campaign.chapters.expand((ch) => ch.missions).firstWhere((m) => m.id == 'foundations_10');
    final outcome = await tester.runAsync(() async {
      final site = mission.start;
      if (site is SiteStart) await Maps.ensureLoaded(site.mapId, layerId: site.regions, loader: c.read(mapBytesLoaderProvider));
      return c.read(gameStarterProvider).start(mission, mission.setup.preset);
    });
    if (outcome is StartFailed) fail('${outcome.error} ${outcome.trace}');
    expect(outcome, isA<GameStarted>());
  }

  Future<void> startFreeGame(WidgetTester tester, ProviderContainer c) async {
    GameRng.seed(7);
    expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['easy'])), isTrue);
  }

  Future<void> playRound(WidgetTester tester, ProviderContainer c) async {
    final turn = c.read(gameStateProvider).turn;
    c.read(gameControllerProvider).endTurn();
    await settle(tester);
    expect(c.read(gameStateProvider).turn, turn + 1, reason: 'the round ended');
  }

  Unit settlerOf(GameState s) => s.units.firstWhere((u) => u.ownerID == s.currentPlayerId && u.type == UnitType.settler);

  /// Sends the settler somewhere several turns away and returns its id.
  String sendSettler(ProviderContainer c) {
    final state = c.read(gameStateProvider);
    final runner = c.read(autoHarvestProvider);
    final settler = settlerOf(state);
    final at = settler.position;
    for (var d = 14; d >= 6; d--) {
      for (var dx = -d; dx <= d; dx++) {
        for (final dy in [d - dx.abs(), dx.abs() - d]) {
          final goal = Position(x: at.x + dx, y: at.y + dy);
          if (runner.setTravel(settler.id, goal) != null) continue;
          final now = GameState.unitById(c.read(gameStateProvider).units, settler.id)!;
          final turns = runner.travelTurns(c.read(gameStateProvider), now);
          if (turns != null && turns >= 3) return settler.id;
          runner.clearOrder(settler.id);
        }
      }
    }
    fail('no far tile to send the settler to');
  }

  /// The sent unit walks on in each of the next two rounds.
  Future<void> expectWalksOn(WidgetTester tester, ProviderContainer c, String id) async {
    for (var round = 0; round < 2; round++) {
      final before = GameState.unitById(c.read(gameStateProvider).units, id)!.position;
      await playRound(tester, c);
      final now = GameState.unitById(c.read(gameStateProvider).units, id)!.position;
      expect(now, isNot(before), reason: 'round ${round + 1}: the unit walks on by its order');
    }
  }

  for (final (name, start) in [('the mission "The rival"', startMission), ('a free game', startFreeGame)]) {
    testWidgets('$name: a sent unit walks on every turn, also in a second game from the main menu', (tester) async {
      final c = newApp(tester);
      await start(tester, c);
      await openScreen(tester, c);
      await expectWalksOn(tester, c, sendSettler(c));
      await playRound(tester, c);
      await leaveScreen(tester);

      await start(tester, c);
      await openScreen(tester, c);
      expect(c.read(autoHarvestProvider).orders, isEmpty, reason: 'the orders of the game before are gone');
      await expectWalksOn(tester, c, sendSettler(c));
      await leaveScreen(tester);
    });
  }

  testWidgets('the worker autopilot works every turn in a second game, and is off when it starts', (tester) async {
    final c = newApp(tester);
    const all = WorkerAutopilot({UnitType.farmer: WorkerMode.build, UnitType.lumberjack: WorkerMode.build, UnitType.miner: WorkerMode.build});
    await startMission(tester, c);
    await openScreen(tester, c);
    final AutoHarvestRunner runner = c.read(autoHarvestProvider);
    runner.setAutopilot(all);
    for (var i = 0; i < 3; i++) {
      await playRound(tester, c);
    }
    await leaveScreen(tester);

    await startMission(tester, c);
    await openScreen(tester, c);
    expect(runner.autopilot.isOn, isFalse, reason: 'a new game starts without it');
    await expectWalksOn(tester, c, sendSettler(c));
    await leaveScreen(tester);
  });

  testWidgets('a save loaded from the main menu has its orders at once and they run at the next turn', (tester) async {
    final c = newApp(tester);
    await startMission(tester, c);
    await openScreen(tester, c);
    final id = sendSettler(c);
    expect(await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'walking')), isTrue);
    final list = await tester.runAsync(SaveGameService.getSaveList);
    final key = list!.firstWhere((s) => s['name'] == 'walking')['key'] as String;
    // Plays on, so that the turns of the save are done ones.
    await playRound(tester, c);
    await playRound(tester, c);
    await leaveScreen(tester);

    final loaded = await tester.runAsync(() => SaveGameService.loadGame(key));
    c.read(gameStateProvider.notifier).loadGameState(loaded!);
    await openScreen(tester, c);
    expect(c.read(autoHarvestProvider).hasOrder(id), isTrue, reason: 'the order of the save is there');
    await expectWalksOn(tester, c, id);
    await leaveScreen(tester);
  });

  /// What the screens show of the rounds played: the digests of the full autopilot and the last auto-upgrade.
  void leaveReports(ProviderContainer c) {
    c.read(modeRunnerProvider).history.add(const RoundDigest(round: 77));
    c.read(autoUpgradeProvider).last = const AutoUpgradeResult(
        upgrades: [], eligible: 1, withinLimit: 1, tooDear: 0, reserved: 0, capped: false, limit: 1, cap: 1);
  }

  void expectNoReports(ProviderContainer c) {
    expect(c.read(modeRunnerProvider).history, isEmpty, reason: 'no rounds of another game');
    expect(c.read(autoUpgradeProvider).last, isNull, reason: 'no upgrade report of another game');
  }

  testWidgets('a new game from the main menu, and a save loaded in a running game, show nothing of the game before',
      (tester) async {
    final c = newApp(tester);
    await startMission(tester, c);
    await openScreen(tester, c);
    expect(await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'early')), isTrue);
    final list = await tester.runAsync(SaveGameService.getSaveList);
    final key = list!.firstWhere((s) => s['name'] == 'early')['key'] as String;

    // Loaded while the screen is open.
    await playRound(tester, c);
    leaveReports(c);
    final loaded = await tester.runAsync(() => SaveGameService.loadGame(key));
    c.read(gameStateProvider.notifier).loadGameState(loaded!);
    await settle(tester);
    expectNoReports(c);

    // Begun from the main menu.
    leaveReports(c);
    await leaveScreen(tester);
    await startFreeGame(tester, c);
    await openScreen(tester, c);
    expectNoReports(c);
    await leaveScreen(tester);
  });
}
