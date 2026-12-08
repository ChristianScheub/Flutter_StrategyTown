import '../models/game/game_state.dart';
import '../rules/rules.dart';
import 'game_command.dart';
import 'game_event_log.dart';

/// The single place where commands become rule calls. Everything that changes
/// the game (UI, REST, AI) goes through here.
ActionResult executeCommand(GameState state, GameCommand command) {
  final result = _apply(state, command);
  if (result.ok) GameEventLog.record(state, result.state, command);
  return result;
}

ActionResult _apply(GameState state, GameCommand command) {
  if (state.isGameOver) return ActionResult.fail(state, ActionError.gameOver);
  if (state.isEliminated(command.playerId)) {
    return ActionResult.fail(state, ActionError.eliminated);
  }
  return switch (command) {
    MoveUnit c => MovementRules.moveUnit(state, c.playerId, c.unitId, c.target),
    FoundCity c => BuildRules.foundCity(state, c.playerId, c.unitId),
    BuildWithUnit c =>
      BuildRules.buildWithUnit(state, c.playerId, c.unitId, c.buildingType),
    BuildAt c => BuildRules.buildAt(state, c.playerId, c.buildingType, c.position),
    Harvest c => HarvestRules.harvest(state, c.playerId, c.unitId),
    TrainUnit c => TrainingRules.trainUnit(state, c.playerId, c.buildingId, c.unitType),
    UpgradeBuilding c => BuildRules.upgradeBuilding(state, c.playerId, c.buildingId),
    RepairWall c => BuildRules.repairWall(state, c.playerId, c.buildingId),
    Attack c => CombatRules.attack(state, c.playerId, c.unitId, c.target),
    Exchange c =>
      TradeRules.exchange(state, c.playerId, c.marketId, c.from, c.to, c.amount),
    StartResearch c =>
      ResearchRules.startResearch(state, c.playerId, c.universityId, c.techId),
  };
}
