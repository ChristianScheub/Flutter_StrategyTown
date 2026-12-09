import '../../models/game/game_state.dart';
import '../agent_session.dart';
import '../player_agent.dart';
import '../rule_based/ai_profile.dart';
import '../rule_based/rule_based_agent.dart';
import '../rule_based/strategy_knobs.dart';
import 'hard_weights.dart';
import 'mlp.dart';
import 'observation.dart';

/// Dials given from outside for a player (a training environment or a test):
/// that player's [NeuralAgent] uses them and asks no network.
final Map<String, StrategyKnobs> externalKnobs = {};

/// For tools: when on, every decision of a network is recorded (turn, player, the dials).
bool traceKnobs = false;
final List<(int, String, List<double>)> knobTrace = [];

/// A network for one player (league opponents: a frozen network of an earlier
/// training state plays that seat). Looked up before [neuralOverride].
final Map<String, Mlp> playerNetworks = {};

/// Weights to use instead of the saved ones (a trainer sets them for its own
/// isolate, to try a candidate network).
Mlp? neuralOverride;

/// The saved "Hard" network, or null if none has been trained.
Mlp? get savedHardNetwork =>
    hardWeights.isEmpty ? null : Mlp(hardLayers, hardWeights);

/// Whether a trained network is built in (and so "Hard" can be played).
bool get hardIsTrained => hardWeights.isNotEmpty;

/// A player whose big decisions come from a neural network. Every few rounds
/// it looks at the game, the network answers with the strategy dials, and the
/// rule AI (its modules) carries the decisions out. Without a network it plays
/// with neutral dials, as the rule AI does.
class NeuralAgent implements PlayerAgent {
  final RuleBasedAgent inner;
  final Mlp? network;

  /// Every this many rounds the network decides again.
  final int interval;

  StrategyKnobs lastKnobs = StrategyKnobs.neutral;
  int _lastDecision = -1000;

  NeuralAgent({required AiProfile profile, this.network, this.interval = 3})
      : inner = RuleBasedAgent(profile: profile);

  Mlp? get _net => network ?? neuralOverride ?? savedHardNetwork;

  @override
  void playTurn(AgentSession session) {
    final net = playerNetworks[session.playerId] ?? _net;
    final state = session.state;
    final external = externalKnobs[session.playerId];
    if (external != null) {
      lastKnobs = external;
    } else if (net != null && state.turn - _lastDecision >= interval) {
      _lastDecision = state.turn;
      lastKnobs = decide(net, state, session.playerId);
      if (traceKnobs) knobTrace.add((state.turn, session.playerId, lastKnobs.toList()));
    }
    // With doctrines the dials come on top of the doctrine's; without, they are the dials.
    inner.dialOffset = lastKnobs;
    inner.knobs = lastKnobs;
    inner.playTurn(session);
  }

  /// The dials the network sets in [state] for [player].
  StrategyKnobs decide(Mlp net, GameState state, String player) {
    final observation = Observation.encode(state, player, inner.memory, inner.lastPhase);
    return StrategyKnobs.fromList(net.forward(observation));
  }
}
