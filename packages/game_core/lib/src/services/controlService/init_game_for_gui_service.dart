import 'package:game_world/game_world.dart' show DrawnMap;
import 'package:riverpod/riverpod.dart';

import '../../agents/rule_based/ai_difficulty.dart' show AiProfileLevel;
import '../../models/ai/ai_handicap.dart';
import '../../models/game/game_setup.dart';
import '../../models/game_rng.dart';
import '../../rules/start/settler_circle.dart';
import '../../scenario/kit.dart';
import '../game/game_state_notifier.dart';
import 'game_starter.dart';
import 'package:game_core/src/models/engine_log.dart';

/// The way the tools, the trainer, the tests and the screens start a FREE game (a generated world, one settler per player on a
/// circle). A thin façade: each method says who plays and how, the one start (`ScenarioStart`) builds the game and
/// `adoptGame` puts it into the notifier. Its path, provider and signatures stay because the AI trainer imports it.
/// (A scenario game starts through `GameStarter`.)
class InitGameForGuiService {
  final Ref _ref;

  InitGameForGuiService(this._ref);

  GameStateNotifier get _notifier => _ref.read(gameStateProvider.notifier);

  /// Starts the free game of [setup]: a human player and the opponents of the set-up, each with its level and play style.
  /// False when the game could not be started.
  bool initSinglePlayerGame({
    String humanPlayerName = PlayerNames.player,
    String? aiPlayerName,
    String Function(Leader)? leaderName,
    GameSetup setup = const GameSetup(levels: ['easy'], distance: StartDistance.near),
    DrawnMap? drawn,
    bool endless = false,
  }) {
    return _start(CirclePlan.free(setup, humanName: humanPlayerName, aiName: aiPlayerName, leaderName: leaderName, defaultSetting: _notifier.aiProfile.setting, drawn: drawn, endless: endless));
  }

  /// Starts a game of computer players only (the trainer, the tools, the tests).
  bool initAITestGame({
    int aiPlayerCount = 2,
    String aiNamePrefix = "AI Player",
    StartDistance distance = StartDistance.near,
    int? radius,
    int cityGap = 0,
  }) =>
      _start(CirclePlan.aiOnly(
        count: aiPlayerCount,
        namePrefix: aiNamePrefix,
        distance: distance,
        radius: radius,
        cityGap: cityGap,
        defaultSetting: _notifier.aiProfile.setting,
      ));

  /// Starts a game of the given players.
  /// The circle of the start positions has the radius of [distance] (or [radius]); it used to be the one of the game started
  /// before on the same service, which the tools relied on and a hot-seat game by chance.
  bool initCustomGame({required List<PlayerConfig> playerConfigs, StartDistance distance = StartDistance.near, int? radius}) =>
      _start(CirclePlan.custom([
        for (final c in playerConfigs) c.isAI ? Seat.ai(c.name, id: c.playerId) : Seat.human(c.name, id: c.playerId),
      ], defaultSetting: _notifier.aiProfile.setting, radius: radius ?? distance.radius));

  /// Gives every player that has no unit a settler on the circle (and the computer players their head start): for a game that
  /// was put together player by player (the backend does).
  void giveStartingUnitsToAllPlayers({StartDistance distance = StartDistance.near}) {
    var state = _ref.read(gameStateProvider);
    state = placeSettlerCircle(state, state.playerManager.playerIds, distance.radius, GameRng.misc);
    for (final p in state.playerManager.allPlayers.where((p) => p.isAI)) {
      final handicap = _notifier.aiProfileOf(p.id).handicap;
      if (!handicap.isNone) state = AiHandicap.applyAtStart(state, p.id, handicap);
    }
    _notifier.updateState(state);
  }

  bool _start(StartPlan plan) {
    final outcome = _ref.read(gameStarterProvider).startPlan(plan);
    if (outcome is StartFailed) engineLog('The game could not be started: ${outcome.error}');
    return outcome is GameStarted;
  }
}

/// Konfiguration für einen Spieler
class PlayerConfig {
  final String name;
  final bool isAI;
  final String? playerId;
  
  const PlayerConfig({
    required this.name,
    required this.isAI,
    this.playerId,
  });
  
  factory PlayerConfig.human(String name, {String? playerId}) {
    return PlayerConfig(name: name, isAI: false, playerId: playerId);
  }
  
  factory PlayerConfig.ai(String name, {String? playerId}) {
    return PlayerConfig(name: name, isAI: true, playerId: playerId);
  }
}

/// Provider für den InitGameForGuiService
final initGameForGuiServiceProvider = Provider<InitGameForGuiService>((ref) {
  return InitGameForGuiService(ref);
});
