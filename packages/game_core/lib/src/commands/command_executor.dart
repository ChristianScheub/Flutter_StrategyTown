import '../models/game/game_state.dart';
import '../models/game_rng.dart';
import '../rules/objectives/objective_rules.dart';
import '../rules/rules.dart';
import 'game_command.dart';
import 'game_event_log.dart';
import 'game_recorder.dart';

/// The one unit that acts in [command], or null. A unit aboard a boat cannot act, so `Disembark` is not one of them.
String? actorOf(GameCommand command) => switch (command) {
      StealTechnology c => c.spyId,
      MoveUnit c => c.unitId,
      FoundCity c => c.unitId,
      BuildWithUnit c => c.unitId,
      Harvest c => c.unitId,
      Attack c => c.unitId,
      LayMine c => c.unitId,
      Demolish c => c.unitId,
      UpgradeUnit c => c.unitId,
      BuildOnWater c => c.unitId,
      AirJump c => c.unitId,
      AirLift c => c.unitId,
      _ => null,
    };

/// The single place where commands become rule calls. Everything that changes
/// the game (UI, REST, AI) goes through here.
ActionResult executeCommand(GameState state, GameCommand command) {
  final idsBefore = GameRng.idCalls;
  // A unit on board a boat can only be told to step off.
  final actor = actorOf(command);
  if (actor != null && state.isEmbarked(actor)) {
    return ActionResult.fail(state, ActionError.embarked);
  }
  final applied = _apply(state, command);
  if (!applied.ok) return applied;
  // Passengers of a sunk boat are lost.
  // With fog of war its player remembers what the actor sees now.
  // Ruins: a unit that stepped on one takes it (nothing happens without events).
  // A mission moves on before the borders are settled, so that a war or peace it makes settles them too.
  // Aircraft whose base the command took are lost, or fly to another one (before a mission looks at what is left).
  final based = AirLosses.settle(state, applied.state.cleanedCargo());
  final moved = ObjectiveRules.afterCommand(state, EventRules.afterCommand(based),
      actor: command.playerId,
      usedUp: command is FoundCity || command is BuildWithUnit ? actor : null,
      harvested: command is Harvest,
      declaredWar: command is DeclareWar);
  final settled = AirLosses.settle(based, _bordersSettled(state, moved));
  final result = ActionResult.ok(FogRules.afterCommand(state, settled, command));
  GameEventLog.record(state, result.state, command);
  GameRecorder.active?.command(state, command, idsBefore);
  return result;
}

/// Moves further units as [template] was just moved, with one copy of the unit list: the same states, event log and recording
/// as one [MoveUnit] each, without working the rules out again for each. [template] is an accepted move that took [state]
/// from [before]; [unitIds] are moved to the same place, as far as they stood there like its unit did (same owner, type,
/// tile and actions left). Returns the new state and how many of [unitIds] (from the first on) were moved: none when the
/// move did more than move its unit, or when this game keeps something per move (fog, finds, goals, the event log).
(GameState, int) executeMovesAlike(GameState before, GameState state, MoveUnit template, List<String> unitIds) {
  final none = (state, 0);
  final objectives = state.scenario?.objectives;
  if (template.covert ||
      GameEventLog.enabled ||
      state.fogOfWar ||
      state.events.sites.isNotEmpty ||
      (objectives != null && objectives.verdict == null) ||
      !identical(before.buildings, state.buildings) ||
      !identical(before.mines, state.mines) ||
      before.units.length != state.units.length) {
    return none;
  }
  final (units, moved) = MovementRules.moveAlike(before, state, template.unitId, template.target, unitIds);
  if (moved == 0) return none;
  final next = state.copyWith(units: units);
  final ids = GameRng.idCalls;
  for (var i = 0; i < moved; i++) {
    GameRecorder.active?.command(state, MoveUnit(template.playerId, unitIds[i], template.target), ids);
  }
  return (next, moved);
}

/// After a command that moved a border (a war or a peace, an alliance, a new or grown source of land), units that stand on land
/// they have no right to be on are moved out: one place for every event (a war ended by a peace treaty, a city founded or grown
/// around a unit). A change of who is closed to whom also ends what the route memo of an AI turn remembers.
GameState _bordersSettled(GameState before, GameState after) {
  final borders = TerritoryRules.sameBorders(before.diplomacy, after.diplomacy);
  if (!borders && PathFinder.memoize) PathFinder.clearMemo();
  if (borders && identical(before.buildings, after.buildings)) return after;
  // The same territory (a unit trained, a wall hit) and the same borders: nobody can have been stranded by this command.
  if (borders && identical(Territory.of(before), Territory.of(after))) return after;
  return TerritoryExpulsion.settle(after).$1;
}

/// Aircraft with a base attack only by their air order ([AirAttack]); [CombatRules.attack] is what that order strikes with.
ActionResult _attack(GameState state, Attack c) {
  final unit = GameState.unitById(state.units, c.unitId);
  if (unit != null && unit.ownerID == c.playerId && AirBases.isBased(unit)) {
    return ActionResult.fail(state, ActionError.wrongUnitType);
  }
  return CombatRules.attack(state, c.playerId, c.unitId, c.target);
}

ActionResult _apply(GameState state, GameCommand command) {
  if (state.isGameOver) return ActionResult.fail(state, ActionError.gameOver);
  if (state.isEliminated(command.playerId)) {
    return ActionResult.fail(state, ActionError.eliminated);
  }
  return switch (command) {
    MoveUnit c => MovementRules.moveUnit(state, c.playerId, c.unitId, c.target, covert: c.covert),
    FoundCity c => BuildRules.foundCity(state, c.playerId, c.unitId),
    BuildWithUnit c =>
      BuildRules.buildWithUnit(state, c.playerId, c.unitId, c.buildingType),
    BuildAt c => BuildRules.buildAt(state, c.playerId, c.buildingType, c.position),
    Harvest c => HarvestRules.harvest(state, c.playerId, c.unitId),
    TrainUnit c => TrainingRules.trainUnit(state, c.playerId, c.buildingId, c.unitType),
    UpgradeBuilding c => BuildRules.upgradeBuilding(state, c.playerId, c.buildingId),
    UpgradeUnit c => UnitUpgradeRules.upgrade(state, c.playerId, c.unitId),
    RepairWall c => BuildRules.repair(state, c.playerId, c.buildingId),
    SetAutoRepair c => BuildRules.setAutoRepair(state, c.playerId, c.buildingId, c.on),
    Attack c => _attack(state, c),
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
    Respond c => DiplomacyRules.respond(state, c.playerId, c.from, c.accept, kind: c.kind),
    LeaveAlliance c => DiplomacyRules.leaveAlliance(state, c.playerId),
    StealTechnology c => EspionageRules.steal(state, c.playerId, c.spyId, c.techId),
    Hack c => CyberRules.hack(state, c.playerId, c.target),
    GiveUp c => SurrenderRules.giveUp(state, c.playerId),
    AirRelocate c => AirOrders.relocate(state, c.playerId, c.unitIds, c.base),
    BeginTurn c => ActionResult.ok(AirOrders.beginTurn(state, c.playerId)),
    AirAttack c => AirMissions.attack(state, c.playerId, c.unitIds, c.target, escortIds: c.escortIds).$1,
    AirScout c => AirMissions.scout(state, c.playerId, c.unitIds, c.target).$1,
    AirPatrol c => AirMissions.patrol(state, c.playerId, c.unitIds, c.centre).$1,
    AirJump c => AirMissions.jump(state, c.playerId, c.unitId, c.target).$1,
    AirLift c => AirMissions.lift(state, c.playerId, c.unitId, c.passengerIds, c.drop).$1,
  };
}
