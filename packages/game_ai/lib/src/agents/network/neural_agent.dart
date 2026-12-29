import 'package:game_core/ai_support.dart';

import '../../dials/ai_profile.dart';
import '../../dials/strategy_knobs.dart';
import '../../session/ai_directive.dart';
import '../../session/player_agent.dart';
import '../rule_based_agent.dart';
import 'hard_weights.dart';
import 'mlp.dart';
import 'observation.dart';

/// Dials given from outside for a player (a training environment or a test):
/// that player's [NeuralAgent] uses them and asks no network.
final Map<String, StrategyKnobs> externalKnobs = {};

/// Weights to use instead of the saved ones (a trainer sets them for its own
/// isolate, to try a candidate network).
Mlp? neuralOverride;

/// The network of a single player, by player id. For simulations in which
/// several players play different networks at once (a candidate against the
/// built-in one); empty in the game. Comes before [neuralOverride].
final Map<String, Mlp> neuralPlayers = {};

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

  Mlp? _netFor(String player) => network ?? neuralPlayers[player] ?? neuralOverride ?? savedHardNetwork;

  @override
  void playTurn(PlayerSession session, AiDirective directive) {
    final net = _netFor(session.playerId);
    final state = session.state;
    final external = externalKnobs[session.playerId];
    if (external != null) {
      lastKnobs = external;
    } else if (net != null && state.turn - _lastDecision >= interval) {
      _lastDecision = state.turn;
      lastKnobs = decide(net, state, session.playerId);
    }
    // With doctrines the dials come on top of the doctrine's; without, they are the dials.
    inner.dialOffset = lastKnobs;
    inner.knobs = lastKnobs;
    inner.playTurn(session, directive);
  }

  /// The dials the network sets in [state] for [player].
  StrategyKnobs decide(Mlp net, GameState state, String player) {
    final observation = Observation.encode(state, player, inner.memory, inner.lastPhase);
    return StrategyKnobs.fromList(net.forward(observation));
  }
}
