import 'dart:convert';

import 'package:game_world/game_world.dart' show MapBytesLoader, Maps;
import 'package:riverpod/riverpod.dart';

import '../../agents/rule_based/ai_difficulty.dart' show AiProfileLevel;
import '../../models/game_rng.dart' show GameRng;
import '../../models/game/game_setup.dart';
import '../../models/game/game_state.dart';
import '../../models/game/scenario_state.dart';
import '../../models/map/tile_map.dart';
import '../../models/map/position.dart';
import '../../scenario/kit.dart';
import '../game/game_state_notifier.dart';

/// Where the bytes of the map files come from: the app passes `rootBundle`, a backend or a tool a loader that reads a folder.
/// (The built-in maps need none; the default refuses, so that a forgotten override is an error and not a hang.)
final mapBytesLoaderProvider = Provider<MapBytesLoader>((ref) => (key) => throw StateError('No map loader is set (the file "$key" was asked for)'));

final gameStarterProvider = Provider<GameStarter>((ref) => GameStarter(ref));

/// What a start or a load did.
sealed class StartOutcome {
  const StartOutcome();
}

/// The game is in the notifier. [focus] is where the screen should look first (null: the camera of the state).
final class GameStarted extends StartOutcome {
  const GameStarted(this.focus);
  final Position? focus;
}

/// Another start or load was still running: nothing was done.
final class StartBusy extends StartOutcome {
  const StartBusy();
}

/// The game could not be started or loaded; the notifier still holds the game it had before (a map that is not there, a
/// file that is damaged, a faction that cannot found a city).
final class StartFailed extends StartOutcome {
  const StartFailed(this.error, this.trace);
  final Object error;
  final StackTrace trace;
}

/// Starts and loads games for every front end (the app, a backend, a tool): everything that needs no screen. The reactions of
/// a screen to a new game (the explored area, the recording, the autosaver, the zoom) stay with the screen, which listens to
/// the `gameGenerationProvider`.
///
/// A start never runs in an isolate (the id stream is global state of one isolate): [start] loads the map first, then builds
/// the game in one synchronous piece, so the app can paint a progress message in between ([start]'s `onBuilding`).
class GameStarter {
  GameStarter(this._ref);

  final Ref _ref;
  bool _busy = false;

  GameStateNotifier get _notifier => _ref.read(gameStateProvider.notifier);

  /// Starts [scenario] with the choices of [setup]: loads its map and region layer (a built-in map returns at once), calls
  /// [onBuilding] (the moment to paint "Building the world"), builds the game and adopts it.
  /// [faction] is the faction the human plays (a scenario with sites; null or unknown: its default).
  Future<StartOutcome> start(Scenario scenario, GameSetup setup, {String? faction, Future<void> Function()? onBuilding}) =>
      _once(() async {
        await _ensureLoaded(scenario);
        await onBuilding?.call();
        return _startNow(scenario, setup, faction);
      });

  /// The same, without waiting: for a built-in map and for tools and tests that have loaded what they need. Does nothing
  /// ([StartBusy]) while an asynchronous start or load is running.
  StartOutcome startNow(Scenario scenario, GameSetup setup, {String? faction}) =>
      _busy ? const StartBusy() : _startNow(scenario, setup, faction);

  StartOutcome _startNow(Scenario scenario, GameSetup setup, String? faction) {
    try {
      return _adopt(scenario.resolve(setup, faction: faction, defaultSetting: _notifier.aiProfile.setting));
    } catch (e, st) {
      return StartFailed(e, st);
    }
  }

  /// Starts a resolved plan without waiting (the façade of the free game and the tools start their plans through it). Does
  /// nothing ([StartBusy]) while an asynchronous start or load is running.
  StartOutcome startPlan(StartPlan plan) {
    if (_busy) return const StartBusy();
    try {
      return _adopt(plan);
    } catch (e, st) {
      return StartFailed(e, st);
    }
  }

  StartOutcome _adopt(StartPlan plan) {
    final started = ScenarioStart.build(plan, worldSeed: GameRng.nextWorldSeed());
    // The empty state comes first: the autopilot hub tells a restart of the same players by the number of players (the
    // screens listen to the generation). A game that cannot be built leaves the game that runs as it is.
    _notifier.adoptGame(started, emitEmpty: true);
    return GameStarted(started.focus);
  }

  /// Loads a saved game ([json] as `GameState.toJson` wrote it, decoded): first the map and the region layer it names, then the
  /// game itself, which the computer players play on the levels and styles it records.
  Future<StartOutcome> load(Map<String, dynamic> json) => _once(() => _load(json));

  Future<StartOutcome> _load(Map<String, dynamic> json) async {
    final mapId = TileMap.mapIdOfJson(json['map'] as Map<String, dynamic>?);
    final layerId = ScenarioState.regionsOfJson(json['scenario'] as Map<String, dynamic>?);
    final drawn = (json['map'] as Map<String, dynamic>?)?.containsKey('drawn') ?? false;
    // A drawn map comes with the save; there is no file to load.
    if (mapId != null && !drawn) await Maps.ensureLoaded(mapId, layerId: layerId, loader: _ref.read(mapBytesLoaderProvider));
    final GameState state = GameState.fromJson(json);
    _notifier.loadGameState(state);
    return const GameStarted(null);
  }

  /// Loads a saved game from its text.
  Future<StartOutcome> loadText(String text) => _once(() async {
        final Object? json = jsonDecode(text);
        if (json is! Map<String, dynamic>) throw const FormatException('A saved game is a JSON object');
        return _load(json);
      });

  Future<void> _ensureLoaded(Scenario scenario) async {
    final start = scenario.start;
    switch (start) {
      case SiteStart():
        await Maps.ensureLoaded(start.mapId, layerId: start.regions, loader: _ref.read(mapBytesLoaderProvider));
      case CircleStart() || PlacedStart():
        break; // a generated world or a sketched one: nothing to load
    }
  }

  Future<StartOutcome> _once(Future<StartOutcome> Function() body) async {
    if (_busy) return const StartBusy();
    _busy = true;
    try {
      return await body();
    } catch (e, st) {
      return StartFailed(e, st);
    } finally {
      _busy = false;
    }
  }
}
