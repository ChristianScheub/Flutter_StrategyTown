import '../models/game/game_state.dart';
import '../rules/rules.dart';
import 'game_command.dart';
import 'game_event_log.dart';
import '../models/game_rng.dart';
import 'game_recorder.dart';

/// The single place where commands become rule calls. Everything that changes
/// the game (UI, REST, AI) goes through here.
ActionResult executeCommand(GameState state, GameCommand command) {
  final idsBefore = GameRng.idCalls;
  // A unit on board a boat can only be told to step off.
  final actor = switch (command) {
    MoveUnit c => c.unitId,
    FoundCity c => c.unitId,
    BuildWithUnit c => c.unitId,
    Harvest c => c.unitId,
    Attack c => c.unitId,
    LayMine c => c.unitId,
    Demolish c => c.unitId,
    BuildOnWater c => c.unitId,
    _ => null,
  };
  if (actor != null && state.isEmbarked(actor)) {
    return ActionResult.fail(state, ActionError.embarked);
  }
  final applied = _apply(state, command);
  if (!applied.ok) return applied;
  // Passengers of a sunk boat are lost.
  // With fog of war its player remembers what the actor sees now.
  // Ruins: a unit that stepped on one takes it (nothing happens without events).
  final settled = EventRules.afterCommand(applied.state.cleanedCargo());
  final result = ActionResult.ok(FogRules.afterCommand(state, settled, command));
  GameEventLog.record(state, result.state, command);
  GameRecorder.active?.command(state, command, idsBefore);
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
    RepairWall c => BuildRules.repair(state, c.playerId, c.buildingId),
    SetAutoRepair c => BuildRules.setAutoRepair(state, c.playerId, c.buildingId, c.on),
    Attack c => CombatRules.attack(state, c.playerId, c.unitId, c.target),
    LayMine c => EngineeringRules.layMine(state, c.playerId, c.unitId),
    Demolish c => BuildRules.demolish(state, c.playerId, c.unitId),
    MoveCapital c => BuildRules.moveCapital(state, c.playerId, c.cityId),
    BuildOnWater c => EngineeringRules.buildOnWater(
        state, c.playerId, c.unitId, c.buildingType, c.target),
    Embark c => NavalRules.embark(state, c.playerId, c.unitId, c.boatId),
    Disembark c => NavalRules.disembark(state, c.playerId, c.unitId, c.target),
    Exchange c =>
      TradeRules.exchange(state, c.playerId, c.marketId, c.from, c.to, c.amount),
    StartResearch c =>
      ResearchRules.startResearch(state, c.playerId, c.universityId, c.techId),
    BuyMastery c => switch (MasteryRules.lineByName(c.line)) {
        final line? => MasteryRules.buy(state, c.playerId, line, level: c.level),
        null => ActionResult.fail(state, ActionError.masteryLocked),
      },
    ChooseEraGift c => switch (MasteryRules.lineByName(c.line)) {
        final line? => MasteryRules.chooseGift(state, c.playerId, line),
        null => ActionResult.fail(state, ActionError.masteryLocked),
      },
    DeclareWar c => DiplomacyRules.declareWar(state, c.playerId, c.other),
    Propose c => DiplomacyRules.propose(state, c.playerId, c.other, c.kind, terms: c.terms),
    EndDeal c => DealRules.end(state, c.playerId, c.other),
    ChooseEventOption c => EventRules.choose(state, c.playerId, c.eventKey, c.option),
    Respond c => DiplomacyRules.respond(state, c.playerId, c.from, c.accept),
    LeaveAlliance c => DiplomacyRules.leaveAlliance(state, c.playerId),
  };
}
