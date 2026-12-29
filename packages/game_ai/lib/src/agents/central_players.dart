import 'dart:math';

import 'package:game_core/ai_support.dart';

import '../dials/ai_difficulty.dart';
import '../dials/ai_profile.dart';
import '../orders/directed_turn.dart';
import '../orders/directive_reader.dart';
import '../orders/scripted_agents.dart';
import '../session/player_agent.dart';
import 'erratic_agent.dart';
import 'network/neural_agent.dart';
import 'rule_based_agent.dart';

/// The computer players: they fill the port [ComputerPlayers]. One agent with a memory of its own for each player,
/// made with the dials of the level and play style the engine names.
class CentralPlayers implements ComputerPlayers {
  /// Prints one line per AI player and turn (phase, commands, empire size).
  /// The app switches it on only with `--dart-define=EVENT_LOG=true`.
  static bool verbose = true;

  /// How many times an agent threw while playing its turn (for the tournament tool): the engine counts it.
  static int get agentErrors => ComputerRound.agentErrors;
  static set agentErrors(int count) => ComputerRound.agentErrors = count;

  late final PlayerAgent Function(String playerId, AiProfile dials) _agentFactory;
  final Map<String, PlayerAgent> _agents = {};

  /// The dials each kept agent was made with.
  final Map<String, AiProfile> _agentDials = {};

  /// The dials of players without a level (see [setProfile]).
  AiProfile _profile;

  /// Hand-made dials of single players (see [setPlayerProfile]), for tools and tests: they win over the setting the
  /// engine names, until [reset] (a new or loaded game), [handBack] for the player, or a tool drops them with
  /// [forgetDials], [setProfile] or [setDefaultProfile]. Choosing a level does not. Empty in play.
  final Map<String, AiProfile> dialsOverride = {};

  CentralPlayers({PlayerAgent Function(String playerId)? agentFactory, AiProfile? profile})
      : _profile = profile ?? AiDifficulty.easy.profile {
    _agentFactory = agentFactory != null
        ? (id, _) => agentFactory(id)
        : (id, p) {
            final PlayerAgent agent = p.neural ? NeuralAgent(profile: p) : RuleBasedAgent(profile: p);
            if (p.noise <= 0) return agent;
            // The seed depends on the player only, so the same game plays out the same.
            var seed = 17;
            for (final c in id.codeUnits) {
              seed = (seed * 31 + c) & 0x7fffffff;
            }
            return ErraticAgent(agent, Random(seed), p.noise);
          };
  }

  /// The difficulty of players without one of their own.
  AiProfile get profile => _profile;

  /// The dials [playerId] plays with in [state].
  AiProfile profileOf(GameState state, String playerId) =>
      _dials(state, playerId, AiSetting.resolve(state.aiLevels[playerId], style: state.aiStyles[playerId]) ?? _profile.setting);

  AiProfile _dials(GameState state, String playerId, AiSetting setting) {
    final own = dialsOverride[playerId];
    if (own != null) return own;
    // A side without a level plays the default dials, which a tool may have made by hand.
    if (AiSetting.resolve(state.aiLevels[playerId]) == null && setting == _profile.setting) return _profile;
    return setting.profile;
  }

  /// Changes the difficulty of every AI player. The agents are recreated, so
  /// they start with fresh memory but play on from the current game state.
  void setProfile(AiProfile profile) {
    _profile = profile;
    dialsOverride.clear();
    _forget();
  }

  /// Changes the dials of players without a level. Who is there keeps its memory unless its dials differ now.
  void setDefaultProfile(AiProfile profile) {
    _profile = profile;
    dialsOverride.keys.toList().forEach(forgetDials);
  }

  /// [playerId] plays what the engine names again. Its agent goes with the hand-made dials: they may differ in ways
  /// [AiProfile.sameDials] does not see.
  void forgetDials(String playerId) {
    if (dialsOverride.remove(playerId) == null) return;
    _agents.remove(playerId);
    _agentDials.remove(playerId);
  }

  /// Gives one AI player hand-made dials.
  void setPlayerProfile(String playerId, AiProfile profile) {
    dialsOverride[playerId] = profile;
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

  /// Forgets agent memory and hand-made dials of single players, e.g. when a new game starts or a game is loaded.
  @override
  void reset() {
    dialsOverride.clear();
    _forget();
  }

  void _forget() {
    _agents.clear();
    _agentDials.clear();
  }

  GameState runAiPlayers(GameState state) {
    var last = state;
    for (final step in runAiPlayersSteps(state)) {
      last = step;
    }
    return last;
  }

  /// The round of [ComputerRound] with these computer players, one state after each of them has moved.
  Iterable<GameState> runAiPlayersSteps(GameState state) => ComputerRound.steps(state, this, _profile.setting);

  @override
  void playTurn(PlayerSession session, AiSetting setting) {
    final state = session.real;
    final playerId = session.playerId;
    final dials = _dials(state, playerId, setting);
    final was = _agentDials[playerId];
    if (was != null && (!was.sameDials(dials) || was.fixedDoctrine != dials.fixedDoctrine)) _agents.remove(playerId);
    // A scripted side of a mission has no memory: it is not kept among the agents. A directed one plays like any other.
    final role = state.scenario?.seats[playerId];
    try {
      final agent = role != null && role != SeatRole.directed
          ? scriptedAgentFor(role)
          : _agents.putIfAbsent(playerId, () {
              _agentDials[playerId] = dials;
              return _agentFactory(playerId, dials);
            });
      DirectedTurn.play(agent, session, DirectiveReader.of(state, playerId), dials: dials);
    } finally {
      if (verbose) _log(session, _agents[playerId]);
    }
  }

  /// Lets [playerId] take its turn with the logic of a computer player, whoever
  /// the player is (for the tools and tests; the game asks [playTurn]). With [profile] the player keeps these dials.
  GameState playPlayer(GameState state, String playerId, {AiProfile? profile}) {
    if (profile != null) {
      final was = dialsOverride[playerId];
      if (was == null || !was.sameDials(profile) || was.fixedDoctrine != profile.fixedDoctrine) {
        setPlayerProfile(playerId, profile);
      }
    }
    // A person's turn began with the round: handing the side over must not end the patrols they just ordered.
    final begun = state.playerManager.getPlayer(playerId)?.isAI ?? false ? ComputerRound.beginTurn(state, playerId) : state;
    return ComputerRound.turn(begun, this, playerId,
        AiSetting.resolve(state.aiLevels[playerId], style: state.aiStyles[playerId]) ?? _profile.setting);
  }

  @override
  void handBack(String playerId) {
    _agents.remove(playerId);
    _agentDials.remove(playerId);
    dialsOverride.remove(playerId);
  }

  /// The `[AI]` line of a computer turn: one pass over the units and one over the buildings.
  void _log(PlayerSession s, PlayerAgent? agent) {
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
