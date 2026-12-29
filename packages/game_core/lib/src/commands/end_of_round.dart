import '../models/buildings/building.dart';
import '../models/buildings/defensive_tower.dart';
import '../models/game/game_state.dart';
import '../models/game/round_stats.dart';
import '../rules/air/air_defence.dart';
import '../rules/air/air_losses.dart';
import '../rules/air/air_orders.dart';
import '../rules/capital_rules.dart';
import '../rules/fog_of_war.dart';
import '../rules/objectives/objective_rules.dart';
import '../rules/research_rules.dart';
import '../rules/stats.dart';
import '../rules/upkeep_rules.dart';
import 'game_event_log.dart';

/// The end of a round: a rule of the game, so it lies below the services that run a round. Pure: the same state always
/// gives the same result, which a replay relies on.
abstract final class EndOfRound {
  /// What happens when every player has moved: the towers fire, resources and
  /// research move on, eliminated players are removed. Pure: the same state
  /// always gives the same result, which a replay relies on.
  static GameState finish(GameState state) {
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
