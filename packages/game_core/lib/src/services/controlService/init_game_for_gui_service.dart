import 'package:riverpod/riverpod.dart';

import '../../agents/rule_based/ai_profile.dart' show AiHandicap;
import '../../models/game/game_setup.dart';
import '../../models/game_rng.dart';
import '../../models/map/world_style.dart';
import '../../rules/start/settler_circle.dart';
import '../../scenario/kit.dart';
import '../game/game_state_notifier.dart';

/// The way the tools, the trainer, the tests and the screens start a FREE game (a generated world, one settler per player on a
/// circle). A thin façade: each method says who plays and how, the one start (`ScenarioStart`) builds the game and
/// `adoptGame` puts it into the notifier. Its path, provider and signatures stay because the AI trainer imports it.
/// (A scenario game starts through `GameStarter`.)
class InitGameForGuiService {
  final Ref _ref;

  InitGameForGuiService(this._ref);

  GameStateNotifier get _notifier => _ref.read(gameStateProvider.notifier);

  /// Starts the free game of [setup]: a human player and the opponents of the set-up, each with its level and play style.
  /// False when the game could not be started (or when [setup] names a scenario).
  bool initSinglePlayerGame({
    String humanPlayerName = "Player",
    String aiPlayerName = "Computer",
    GameSetup setup = const GameSetup(levels: ['easy'], distance: StartDistance.near),
  }) {
    // A scenario has a start of its own: `GameStarter` (a scenario game does not go through this façade).
    if (setup.scenario != null) return false;
    return _start(CirclePlan.free(setup, humanName: humanPlayerName, aiName: aiPlayerName, defaultProfile: _notifier.aiProfile));
  }

  /// Starts a game of computer players only (the trainer, the tools, the tests).
  bool initAITestGame({
    int aiPlayerCount = 2,
    String aiNamePrefix = "AI Player",
    StartDistance distance = StartDistance.near,
    int? radius,
    int cityGap = 0,
    WorldStyle worldStyle = WorldStyle.realistic,
  }) =>
      _start(CirclePlan.aiOnly(
        count: aiPlayerCount,
        namePrefix: aiNamePrefix,
        distance: distance,
        radius: radius,
        cityGap: cityGap,
        worldStyle: worldStyle,
        defaultProfile: _notifier.aiProfile,
      ));

  /// Starts a game of the given players.
  bool initCustomGame({required List<PlayerConfig> playerConfigs}) => _start(CirclePlan.custom([
        for (final c in playerConfigs) c.isAI ? Seat.ai(c.name, id: c.playerId) : Seat.human(c.name, id: c.playerId),
      ], defaultProfile: _notifier.aiProfile));

  /// Gives every player that has no unit a settler on the circle (and the computer players their head start): for a game that
  /// was put together player by player (the backend does).
  void giveStartingUnitsToAllPlayers() {
    var state = _ref.read(gameStateProvider);
    state = placeSettlerCircle(state, state.playerManager.playerIds, StartDistance.near.radius, GameRng.misc);
    for (final p in state.playerManager.allPlayers.where((p) => p.isAI)) {
      final handicap = _notifier.aiProfileOf(p.id).handicap;
      if (!handicap.isNone) state = AiHandicap.applyAtStart(state, p.id, handicap);
    }
    _notifier.updateState(state);
  }

  bool _start(StartPlan plan) {
    try {
      final started = ScenarioStart.build(plan, worldSeed: GameRng.nextWorldSeed());
      // The screens that guess a new game from the sequence of states need the empty state first.
      _notifier.adoptGame(started, emitEmpty: true);
      return true;
    } catch (e) {
      print('The game could not be started: $e');
      return false;
    }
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
