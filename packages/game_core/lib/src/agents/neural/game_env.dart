import 'package:riverpod/riverpod.dart';

import '../../models/buildings/building.dart';
import '../../models/game/game_setup.dart';
import '../../models/game/game_state.dart';
import '../../models/game_rng.dart';
import '../../models/units/unit.dart';
import '../../services/controlService/game_controller.dart';
import '../../services/controlService/init_game_for_gui_service.dart';
import '../../services/game/game_state_notifier.dart';
import '../rule_based/ai_difficulty.dart';
import '../rule_based/ai_memory.dart';
import '../rule_based/ai_profile.dart';
import '../rule_based/ai_view.dart';
import '../rule_based/strategy_knobs.dart';
import '../turn_orchestrator.dart';
import 'episode.dart';
import 'neural_agent.dart';
import 'observation.dart';

/// What one step of a [GameEnv] gives back.
class StepResult {
  final List<double> observation;
  final double reward;

  /// The game is decided (or the round limit is reached).
  final bool done;

  /// 1: the controlled player won, -1: it lost, 0: not decided.
  final int outcome;

  const StepResult(this.observation, this.reward, this.done, this.outcome);
}

/// A game to be played by a learner, in the usual shape: [reset] starts a game
/// and gives the first observation, [step] takes the dials for the next few
/// rounds and gives the next observation and a reward. The learner is player
/// `ai_player_1` or `ai_player_2` (see [reset]); the other one is a rule AI of
/// the chosen level. The rule modules carry out what the dials say. (The
/// observation here has no phase and no threat level; a player in a real game
/// gets them. The trainer therefore plays through [playEpisode].)
class GameEnv {
  final AiDifficulty opponent;
  final StartDistance distance;
  final int maxTurns;

  /// Rounds between two decisions of the learner.
  final int decisionInterval;

  GameEnv({
    this.opponent = AiDifficulty.easy,
    this.distance = StartDistance.near,
    this.maxTurns = 200,
    this.decisionInterval = 3,
  });

  late ProviderContainer _container;
  bool _started = false;
  String me = 'ai_player_1';
  String them = 'ai_player_2';
  double _lastScore = 0;

  GameState get state => _container.read(gameStateProvider);

  /// Starts a new game. [slot] 0: the learner plays first, 1: second.
  List<double> reset(int seed, {int slot = 0}) {
    close();
    TurnOrchestrator.verbose = false;
    GameRng.seed(seed);
    _container = ProviderContainer();
    _started = true;
    _container.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2, distance: distance);
    me = slot == 0 ? 'ai_player_1' : 'ai_player_2';
    them = slot == 0 ? 'ai_player_2' : 'ai_player_1';
    final notifier = _container.read(gameStateProvider.notifier);
    notifier.setAiPlayerProfile(them, opponent.profile);
    // The learner: a player whose dials come from outside.
    notifier.setAiPlayerProfile(me, AiProfile.balanced.copyWith(
        researches: true, diplomacy: DiplomacyLevel.smart, neural: true));
    externalKnobs[me] = StrategyKnobs.neutral;
    _lastScore = score(state);
    return Observation.encode(state, me, _memoryProbe, null);
  }

  /// The observation reads the threat level from a memory; here there is none.
  final _memoryProbe = AiMemory();

  /// Plays [decisionInterval] rounds with the dials [action] (14 numbers from
  /// -1 to 1) and returns what came of it.
  StepResult step(List<double> action) {
    externalKnobs[me] = StrategyKnobs.fromList(action);
    final ctl = _container.read(gameControllerProvider);
    for (var i = 0; i < decisionInterval; i++) {
      if (state.isGameOver) break;
      ctl.endTurn();
    }
    final s = state;
    final over = s.isGameOver || s.turn >= maxTurns;
    var outcome = 0;
    if (s.isGameOver) outcome = s.winnerIds.contains(me) ? 1 : -1;
    final now = score(s);
    // Progress counts a little; the end counts most.
    final reward = (now - _lastScore) + outcome * 1.0;
    _lastScore = now;
    return StepResult(Observation.encode(s, me, _memoryProbe, null), reward, over, outcome);
  }

  /// How well the learner stands: its cities and army against the opponent's,
  /// from -1 to 1.
  double score(GameState s) => standing(s, me, [me, them]);

  void close() {
    if (_started) {
      externalKnobs.remove(me);
      _container.dispose();
      _started = false;
    }
  }
}
