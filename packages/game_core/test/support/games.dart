import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'package:game_scenarios/game_scenarios.dart';

import 'legacy_start.dart';

/// Which start code runs: the one of the library today ([current]: the façade
/// `InitGameForGuiService`) or the frozen copy of the old start ([legacy], the
/// oracle of D-32). The differential tests start the same game both ways and
/// compare; every other test uses [current].
enum StartVia { current, legacy }

/// A started game: the container it lives in and whether the start reported success.
class Game {
  Game(this.container, this.ok);

  final ProviderContainer container;
  final bool ok;

  /// The state of the game now (the start's result until something is played).
  GameState get live => container.read(gameStateProvider);

  GameStateNotifier get notifier => container.read(gameStateProvider.notifier);

  void dispose() => container.dispose();
}

/// Puts the process-wide state of the engine back to a known point (K-20): a
/// seeded `GameRng`, no active recorder, a quiet orchestrator. Call it at the
/// start of every test that compares two starts; when new globals appear (the
/// world catalog, a game generation) they are reset here, in one place.
void resetGlobals({int? seed}) {
  GameRecorder.active = null;
  WorldCatalog.reset();
  TurnOrchestrator.verbose = false;
  if (seed == null) {
    GameRng.unseed();
  } else {
    GameRng.seed(seed);
  }
}

/// The container a game starts in: a fresh one, or [into] (to start twice in one).
ProviderContainer _container(ProviderContainer? into) {
  if (into != null) return into;
  final c = ProviderContainer();
  addTearDown(c.dispose);
  return c;
}

/// A free game of [setup] with the human player ("Player") and the computer players of the set-up
/// (`initSinglePlayerGame`), seeded with [seed]. The Europe scenario is [startScenario].
Game startFree({
  GameSetup setup = const GameSetup(levels: ['easy'], distance: StartDistance.near),
  int seed = 1,
  StartVia via = StartVia.current,
  ProviderContainer? into,
}) {
  resetGlobals(seed: seed);
  final c = _container(into);
  final ok = switch (via) {
    StartVia.current => c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup),
    StartVia.legacy => c.read(legacyInitGameProvider).initSinglePlayerGame(setup: setup),
  };
  return Game(c, ok);
}

/// A game of computer players only (`initAITestGame`), as the tools and the trainer start it.
Game startAiOnly({
  int players = 2,
  StartDistance distance = StartDistance.near,
  int? radius,
  int cityGap = 0,
  WorldStyle worldStyle = WorldStyle.realistic,
  int seed = 1,
  StartVia via = StartVia.current,
  ProviderContainer? into,
}) {
  resetGlobals(seed: seed);
  final c = _container(into);
  final ok = switch (via) {
    StartVia.current => c
        .read(initGameForGuiServiceProvider)
        .initAITestGame(aiPlayerCount: players, distance: distance, radius: radius, cityGap: cityGap, worldStyle: worldStyle),
    StartVia.legacy => c
        .read(legacyInitGameProvider)
        .initAITestGame(aiPlayerCount: players, distance: distance, radius: radius, cityGap: cityGap, worldStyle: worldStyle),
  };
  return Game(c, ok);
}

/// A game from a list of players (`initCustomGame`: the hot-seat dialog and the screenshot tools).
Game startCustom(
  List<PlayerConfig> players, {
  int seed = 1,
  StartVia via = StartVia.current,
  ProviderContainer? into,
}) {
  resetGlobals(seed: seed);
  final c = _container(into);
  final ok = switch (via) {
    StartVia.current => c.read(initGameForGuiServiceProvider).initCustomGame(playerConfigs: players),
    StartVia.legacy => c.read(legacyInitGameProvider).initCustomGame(playerConfigs: players),
  };
  return Game(c, ok);
}

/// A game with several human players and optionally one computer player (`initMultiPlayerGame`;
/// no caller in the app, deleted in PR 4: its test goes with it).
Game startMultiPlayer(
  List<String> names, {
  bool includeAi = false,
  int seed = 1,
  StartVia via = StartVia.current,
}) {
  resetGlobals(seed: seed);
  final c = _container(null);
  final ok = switch (via) {
    StartVia.current => c.read(initGameForGuiServiceProvider).initMultiPlayerGame(playerNames: names, includeAI: includeAi),
    StartVia.legacy => c.read(legacyInitGameProvider).initMultiPlayerGame(playerNames: names, includeAI: includeAi),
  };
  return Game(c, ok);
}

/// The Europe scenario (`TileMap.europeScenario`) with the human playing [nation].
Game startScenario({
  String nation = 'DEU',
  List<String> levels = const ['easy'],
  bool fog = false,
  CitySpacing spacing = CitySpacing.close,
  DiplomacyMode diplomacy = DiplomacyMode.classic,
  EventFrequency events = EventFrequency.off,
  EventFrequency sky = EventFrequency.off,
  int seed = 5,
  StartVia via = StartVia.current,
  ProviderContainer? into,
}) {
  final setup = GameSetup(
    scenario: TileMap.europeScenario,
    nation: nation,
    levels: levels,
    fogOfWar: fog,
    citySpacing: spacing,
    diplomacy: diplomacy,
    events: events,
    sky: sky,
  );
  if (via == StartVia.legacy) return startFree(setup: setup, seed: seed, via: via, into: into);
  resetGlobals(seed: seed);
  final c = _container(into);
  return Game(c, c.read(gameStarterProvider).startNow(europe2020, setup) is GameStarted);
}
