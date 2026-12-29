import '../commands/command_executor.dart';
import '../commands/game_command.dart';
import '../rules/air/air_orders.dart';
import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/resource/resource.dart';
import '../models/units/unit.dart';
import 'dart:math';

import 'agent_session.dart';
import 'erratic_agent.dart';
import 'scripted/scripted_agents.dart';
import 'player_agent.dart';
import 'rule_based/ai_difficulty.dart';
import 'rule_based/ai_profile.dart';
import 'neural/neural_agent.dart';
import 'rule_based/rule_based_agent.dart';
import 'package:game_core/src/models/engine_log.dart';

/// Lets every AI player take its turn. All AI players act in the same round
/// with the same action points as a human; the order rotates each round so
/// nobody always moves first.
class TurnOrchestrator {
  /// Prints one line per AI player and turn (phase, commands, empire size).
  /// The app switches it on only with `--dart-define=EVENT_LOG=true`.
  static bool verbose = true;

  /// How many times an agent threw while playing its turn (for the tournament tool).
  static int agentErrors = 0;

  late final PlayerAgent Function(String playerId) _agentFactory;
  final Map<String, PlayerAgent> _agents = {};

  /// Difficulty of agents created from now on (see [setProfile]).
  AiProfile _profile;

  /// Players with a difficulty of their own (see [setPlayerProfile]).
  final Map<String, AiProfile> _playerProfiles = {};

  TurnOrchestrator({PlayerAgent Function(String playerId)? agentFactory, AiProfile? profile})
      : _profile = profile ?? AiDifficulty.easy.profile {
    _agentFactory = agentFactory ??
        ((id) {
          final p = profileOf(id);
          final PlayerAgent agent = p.neural ? NeuralAgent(profile: p) : RuleBasedAgent(profile: p);
          if (p.noise <= 0) return agent;
          // The seed depends on the player only, so the same game plays out the same.
          var seed = 17;
          for (final c in id.codeUnits) {
            seed = (seed * 31 + c) & 0x7fffffff;
          }
          return ErraticAgent(agent, Random(seed), p.noise);
        });
  }

  /// The difficulty of players without one of their own.
  AiProfile get profile => _profile;

  /// The difficulty [playerId] plays with.
  AiProfile profileOf(String playerId) => _playerProfiles[playerId] ?? _profile;

  /// Changes the difficulty of every AI player. The agents are recreated, so
  /// they start with fresh memory but play on from the current game state.
  void setProfile(AiProfile profile) {
    _profile = profile;
    _playerProfiles.clear();
    _appliedLevels.clear();
    _agents.clear();
  }

  /// Gives one AI player its own difficulty.
  void setPlayerProfile(String playerId, AiProfile profile) {
    _playerProfiles[playerId] = profile;
    _appliedLevels[playerId] = AiDifficulty.of(profile).name;
    _agents.remove(playerId);
  }

  /// The plan and memory of each rule-based agent after its latest turn (for analysing games).
  Map<String, RuleBasedAgent> get ruleAgents => {
        for (final e in _agents.entries)
          if (e.value is RuleBasedAgent) e.key: e.value as RuleBasedAgent,
      };

  /// The rule logic of every computer player, that of the network players
  /// included (for the simulation tools).
  Map<String, RuleBasedAgent> get allRuleLogic => {
        ...ruleAgents,
        for (final e in _agents.entries)
          if (e.value is NeuralAgent) e.key: (e.value as NeuralAgent).inner,
      };

  /// The phase each rule-based agent chose in its latest turn (for debugging).
  Map<String, String> get phases => {
        for (final e in _agents.entries)
          if (e.value is RuleBasedAgent) e.key: (e.value as RuleBasedAgent).lastPhase.name,
      };

  /// The doctrine each Medium player plays now (for debugging).
  Map<String, String> get doctrines => {
        for (final e in _agents.entries)
          if (e.value is RuleBasedAgent && (e.value as RuleBasedAgent).memory.doctrine != null)
            e.key: (e.value as RuleBasedAgent).memory.doctrine!.name,
      };

  /// Forgets agent memory, e.g. when a new game starts or a game is loaded.
  void reset() => _agents.clear();

  /// The level each player was last given from a game state (so a loaded game
  /// plays on the levels it was saved with).
  final Map<String, String> _appliedLevels = {};

  GameState runAiPlayers(GameState state) {
    var last = state;
    for (final step in runAiPlayersSteps(state)) {
      last = step;
    }
    return last;
  }

  /// The same round as [runAiPlayers], one state after each computer player
  /// has moved (the state given when there is none), so that a caller can
  /// leave the screen time to draw between two of them.
  Iterable<GameState> runAiPlayersSteps(GameState state) sync* {
    state.aiLevels.forEach((id, name) {
      if (_appliedLevels[id] == name) return;
      final level = AiDifficulty.byName(name);
      if (level == null || !level.available) return;
      _appliedLevels[id] = name;
      setPlayerProfile(id, level.profile);
    });
    final ids = state.playerManager.allPlayers
        .where((p) => p.isAI && !state.isEliminated(p.id))
        .map((p) => p.id)
        .toList();
    if (ids.isEmpty) {
      yield state;
      return;
    }
    final start = state.turn % ids.length;
    var current = state;
    for (var i = 0; i < ids.length; i++) {
      final id = ids[(start + i) % ids.length];
      current = _beginTurn(current, id);
      final session = AgentSession(current, id);
      // A scripted side of a mission has no memory: it is not kept among the agents.
      final role = current.scenario?.seats[id];
      try {
        (role != null ? scriptedAgentFor(role) : _agents.putIfAbsent(id, () => _agentFactory(id))).playTurn(session);
      } catch (e, st) {
        // A broken agent must never block the round for everyone else.
        agentErrors++;
        engineLog('AI player $id failed: $e\n$st');
      }
      if (verbose) _log(session, _agents[id]);
      current = session.real;
      yield current;
    }
  }

  /// The patrols and reveals of [id] end as its turn begins (a command, so that a replay ends them here too).
  GameState _beginTurn(GameState state, String id) =>
      AirOrders.hasSomethingToEnd(state, id) ? executeCommand(state, BeginTurn(id)).state : state;

  /// The profile each side played by [playPlayer] was last given.
  final Map<String, AiProfile> _sides = {};

  /// Lets [playerId] take its turn with the logic of a computer player, whoever
  /// the player is (the same agent, the same rules as for the computer players;
  /// used when a human hands their side to the computer). The agent keeps its
  /// memory from round to round; a different [profile] starts a fresh one.
  GameState playPlayer(GameState state, String playerId, {AiProfile? profile}) {
    final was = _sides[playerId];
    if (profile != null && (was == null || !was.sameDials(profile) || was.fixedDoctrine != profile.fixedDoctrine)) {
      _sides[playerId] = profile;
      setPlayerProfile(playerId, profile);
    }
    // A person's turn began with the round: handing the side over must not end the patrols they just ordered.
    final begun = state.playerManager.getPlayer(playerId)?.isAI ?? false ? _beginTurn(state, playerId) : state;
    final session = AgentSession(begun, playerId);
    try {
      _agents.putIfAbsent(playerId, () => _agentFactory(playerId)).playTurn(session);
    } catch (e, st) {
      agentErrors++;
      engineLog('Side $playerId failed: $e\n$st');
    }
    if (verbose) _log(session, _agents[playerId]);
    return session.real;
  }

  /// Forgets that [playerId] was played by a computer logic (the human plays again).
  void releasePlayer(String playerId) {
    _sides.remove(playerId);
    _agents.remove(playerId);
    _playerProfiles.remove(playerId);
    _appliedLevels.remove(playerId);
  }

  /// The `[AI]` line of a computer turn: one pass over the units and one over the buildings.
  void _log(AgentSession s, PlayerAgent? agent) {
    final st = s.state;
    final id = s.playerId;
    var units = 0, army = 0;
    final types = <String, int>{}; // by first appearance among the player's units
    for (final u in st.units) {
      if (u.ownerID != id) continue;
      units++;
      if (u.isCombatUnit && u.type != UnitType.commander) army++;
      types[u.type.name] = (types[u.type.name] ?? 0) + 1;
    }
    var cities = 0, barracks = 0;
    for (final b in st.buildings) {
      if (b.ownerID != id) continue;
      if (b.type == BuildingType.cityCenter) cities++;
      if (b.type == BuildingType.barracks) barracks++;
    }
    final r = st.getPlayerResources(id);
    final phase = agent is RuleBasedAgent ? agent.lastPhase.name : '-';
    final plan = agent is RuleBasedAgent ? agent.lastPlan : null;
    final mood = plan == null
        ? ''
        : 'posture=${plan.posture.name} threat=${plan.threat.level.toStringAsFixed(2)} '
            'gate=${plan.economyGate} (${plan.threat.reasons}) ';
    engineLog('[AI] turn ${st.turn} $id phase=$phase $mood' 'units=$units army=$army '
        'cities=$cities barracks=$barracks '
        'res(w/s/i/f)=${r.getAmount(ResourceType.wood)}/${r.getAmount(ResourceType.stone)}/'
        '${r.getAmount(ResourceType.iron)}/${r.getAmount(ResourceType.food)} '
        'types=$types ok=${s.accepted} rejected=${s.rejected}');
  }
}
