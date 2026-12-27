import '../../rules/air/air_losses.dart';
import '../../rules/objectives/objective_rules.dart';
import 'package:game_core/src/agents/agents.dart';
import 'package:game_core/src/commands/game_event_log.dart';
import 'package:game_core/src/commands/game_recorder.dart';
import 'package:game_core/src/rules/air/air_defence.dart';
import 'package:game_core/src/rules/air/air_orders.dart';
import 'package:game_core/src/rules/capital_rules.dart';
import 'package:game_core/src/rules/research_rules.dart';
import 'package:game_core/src/rules/fog_of_war.dart';
import 'package:game_core/src/rules/upkeep_rules.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/buildings/defensive_tower.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/game/round_stats.dart';
import 'package:game_core/src/services/stats_service.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/selection.dart';

/// Ends a round: AI players act, towers fire, then the round advances
/// (resources are collected once for everyone and all units get their action
/// points back).
class TurnService extends BaseGameService {
  TurnService(super.notifier);

  final TurnOrchestrator _orchestrator = TurnOrchestrator();

  /// Phase each AI player chose in its latest turn (for debugging).
  Map<String, String> get aiPhases => _orchestrator.phases;
  Map<String, String> get aiDoctrines => _orchestrator.doctrines;
  Map<String, RuleBasedAgent> get ruleAgents => _orchestrator.ruleAgents;
  Map<String, RuleBasedAgent> get allRuleLogic => _orchestrator.allRuleLogic;

  AiProfile get aiProfile => _orchestrator.profile;

  void setAiProfile(AiProfile profile) => _orchestrator.setProfile(profile);
  AiProfile aiProfileOf(String playerId) => _orchestrator.profileOf(playerId);
  void setAiPlayerProfile(String playerId, AiProfile profile) =>
      _orchestrator.setPlayerProfile(playerId, profile);

  /// Forget agent memory (new game or loaded game).
  void reset() => _orchestrator.reset();

  /// The computer logic [profile] plays the side of [playerId] for this round's
  /// turn (a human who handed over their side). Changes the state like any turn.
  void playSide(String playerId, AiProfile profile) {
    if (state.isGameOver) return;
    updateState(_orchestrator.playPlayer(state, playerId, profile: profile));
  }

  /// The human plays [playerId] again.
  void releaseSide(String playerId) => _orchestrator.releasePlayer(playerId);

  void nextTurn() {
    if (state.isGameOver) return;
    final next = finishRound(_orchestrator.runAiPlayers(state), recordRound: true);
    updateState(next);
    setSelection(Selection.none);
  }

  /// How long the screen gets before the first step of a round in steps: one
  /// frame, so that the answer to the tap is drawn before the work begins.
  static Duration firstBreath = const Duration(milliseconds: 16);

  /// How long each later pause of a round in steps is. Zero hands the event loop
  /// what waits (input, a frame that is due) and goes on at once, so the pauses
  /// cost no time of their own (a browser may round a zero timer up to 4 ms).
  static Duration breath = Duration.zero;

  /// How much work a round in steps does before it pauses again (checked after
  /// each computer player, so a pause comes after the player that fills the
  /// slice): input waits no longer than about this, or one player's turn.
  static Duration slice = const Duration(milliseconds: 50);

  /// The same round as [nextTurn], but each computer player moves in a step of
  /// its own, with pauses for the screen: one before the first step, so that the
  /// screen answers the tap at once, then one whenever the work since the last
  /// pause adds up to [slice] or more, so that it keeps drawing instead of
  /// standing still for the whole round. The result is the same state as
  /// [nextTurn] gives.
  Future<void> nextTurnAsync() async {
    final start = state;
    if (start.isGameOver) return;
    await Future<void>.delayed(firstBreath);
    final worked = Stopwatch()..start();
    var current = start;
    for (final step in _orchestrator.runAiPlayersSteps(start)) {
      current = step;
      if (worked.elapsed >= slice) {
        await Future<void>.delayed(breath);
        worked.reset();
      }
    }
    updateState(finishRound(current, recordRound: true));
    setSelection(Selection.none);
  }

  /// What happens when every player has moved: the towers fire, resources and
  /// research move on, eliminated players are removed. Pure: the same state
  /// always gives the same result, which a replay relies on.
  static GameState finishRound(GameState state, {bool recordRound = false}) {
    if (recordRound) GameRecorder.active?.endRound(state);
    // A base that falls to the towers is settled at once: the air rules of the new round must not see it without one.
    var next = AirLosses.settle(state, _processTowerAttacks(state).cleanedCargo());
    final afterTowers = next;
    // For the event log only: the units that desert for want of food are told
    // as such, not as kills (the state is the same with or without the log).
    final mission = state.scenario?.objectives != null;
    final deserters = GameEventLog.enabled || mission ? <String>{} : null;
    UpkeepRules.deserterLog = deserters;
    try {
      // Countdowns that are over hand their realm on before the players who
      // are out are removed (see [CapitalRules]).
      next = CapitalRules.endOfRound(next, next.nextTurn()).withoutEliminatedAssets();
      next = AirLosses.settle(afterTowers, next);
      next = AirOrders.prunePatrols(next);
    } finally {
      UpkeepRules.deserterLog = null;
    }
    GameEventLog.recordChanges(afterTowers, next, 'end of round (eliminated players are removed)', starved: deserters);
    if (mission) next = AirLosses.settle(next, ObjectiveRules.endOfRound(state, next, starved: deserters!));
    next = AirLosses.spentAfterRoundEnd(state, next);
    // With fog of war every player remembers what it sees at the round's end.
    var seen = FogRules.endOfRound(next, round: state.turn);
    // The next turn of a person begins with the new round, after what its scouts saw was remembered; a computer
    // player's begins as it is moved (its patrols have to last through the turn of the people).
    for (final player in seen.playerManager.allPlayers) {
      if (!player.isAI) seen = AirOrders.beginTurn(seen, player.id);
    }
    return withRoundStats(seen, state.turn);
  }

  /// [state] with the statistics of the round [round] that just ended added
  /// to its history (players who are out are left out).
  static GameState withRoundStats(GameState state, int round) {
    final players = <String, PlayerRoundStats>{};
    final ids = [
      for (final id in state.playerManager.playerIds)
        if (!state.isEliminated(id)) id,
    ];
    for (final s in StatsService.ofEach(state, ids)) {
      players[s.playerId] = PlayerRoundStats(
          score: s.total, production: s.totalProduction, army: s.armyStrength, cities: s.cities);
    }
    final next = state.copyWith(history: [...state.history, RoundStats(round: round, players: players)]);
    StatsService.carryOver(state, next);
    return next;
  }

  static GameState _processTowerAttacks(GameState current) {
    var updated = current;
    for (final building in current.buildings) {
      if (building.type == BuildingType.fortress) {
        // A fortress fires like a tower of its level.
        final before = updated;
        final tower = DefensiveTower.create(building.position, ownerID: building.ownerID)
            .copyWith(level: building.level);
        updated = tower.performAutoAttack(updated,
            rangeBonus: ResearchRules.towerRangeBonus(updated, building.ownerID));
        GameEventLog.recordChanges(before, updated, 'fortress ${building.ownerID} L${building.level}');
      } else if (building.type == BuildingType.defensiveTower) {
        final before = updated;
        updated = (building as DefensiveTower).performAutoAttack(updated,
            rangeBonus: ResearchRules.towerRangeBonus(updated, building.ownerID));
        GameEventLog.recordChanges(before, updated, 'tower ${building.ownerID} L${building.level}');
      }
    }
    // Flak, airfield flak and the units built for it fire the shots they have left.
    final before = updated;
    updated = AirDefence.endOfRound(updated);
    GameEventLog.recordChanges(before, updated, 'air defence');
    return updated;
  }
}
