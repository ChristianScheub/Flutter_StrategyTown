import '../models/buildings/building.dart';
import '../models/game/deal.dart';
import '../models/game/diplomacy.dart';
import '../models/map/position.dart';
import '../models/resource/resource.dart';
import '../models/units/unit.dart';

/// Something a player wants to do. Commands are plain data: the UI, the REST
/// API and AI agents all build the same commands, and a single executor
/// applies them to the game state.
sealed class GameCommand {
  /// The player issuing the command; ownership is checked by the rules.
  final String playerId;
  const GameCommand(this.playerId);

  /// Stable wire name used in JSON.
  String get type;
}

class MoveUnit extends GameCommand {
  final String unitId;
  final Position target;

  /// A covert move (arsenal concept 6.2.3, D-23 of that document, ADR-009): a unit with a stealth treats closed land as closed on the
  /// tiles that hold a building of the land owners only, so it may pass beside a city and cross the land of a player at peace
  /// without a declaration of war. Ignored for every other unit. Only a caller that asks for it can cause an incident: the player
  /// after a confirmation, `CovertModule` at `advanced`, and the senders of a move out of closed land.
  final bool covert;
  const MoveUnit(super.playerId, this.unitId, this.target, {this.covert = false});
  @override
  String get type => 'moveUnit';
}

class FoundCity extends GameCommand {
  final String unitId;
  const FoundCity(super.playerId, this.unitId);
  @override
  String get type => 'foundCity';
}

/// A specialised unit builds [buildingType] on the tile it stands on.
class BuildWithUnit extends GameCommand {
  final String unitId;
  final BuildingType buildingType;
  const BuildWithUnit(super.playerId, this.unitId, this.buildingType);
  @override
  String get type => 'buildWithUnit';
}

/// Places a building at [position] without a builder unit.
class BuildAt extends GameCommand {
  final BuildingType buildingType;
  final Position position;
  const BuildAt(super.playerId, this.buildingType, this.position);
  @override
  String get type => 'buildAt';
}

class Harvest extends GameCommand {
  final String unitId;
  const Harvest(super.playerId, this.unitId);
  @override
  String get type => 'harvest';
}

class TrainUnit extends GameCommand {
  final String buildingId;
  final UnitType unitType;
  const TrainUnit(super.playerId, this.buildingId, this.unitType);
  @override
  String get type => 'trainUnit';
}

class UpgradeBuilding extends GameCommand {
  final String buildingId;
  const UpgradeBuilding(super.playerId, this.buildingId);
  @override
  String get type => 'upgradeBuilding';
}

class UpgradeUnit extends GameCommand {
  final String unitId;
  const UpgradeUnit(super.playerId, this.unitId);
  @override
  String get type => 'upgradeUnit';
}

/// Repairs a building by a tenth of its health (once a round). Named after
/// the walls, the first buildings that could be repaired (old recordings).
class RepairWall extends GameCommand {
  final String buildingId;
  const RepairWall(super.playerId, this.buildingId);
  @override
  String get type => 'repairWall';
}

/// Switches the self-repair of [buildingId] on or off.
class SetAutoRepair extends GameCommand {
  final String buildingId;
  final bool on;
  const SetAutoRepair(super.playerId, this.buildingId, this.on);
  @override
  String get type => 'setAutoRepair';
}

/// [unitId] attacks the hostile unit or building at [target].
class Attack extends GameCommand {
  final String unitId;
  final Position target;
  const Attack(super.playerId, this.unitId, this.target);
  @override
  String get type => 'attack';
}

/// A university starts researching [techId].
class StartResearch extends GameCommand {
  final String universityId;
  final String techId;
  const StartResearch(super.playerId, this.universityId, this.techId);
  @override
  String get type => 'startResearch';
}

/// Buys the next level of the mastery [line] (the name of a `MasteryLine`).
/// [level], when given, must be that next level. A free university works on it.
class BuyMastery extends GameCommand {
  final String line;
  final int? level;
  const BuyMastery(super.playerId, this.line, {this.level});
  @override
  String get type => 'buyMastery';
}

/// Uses a free mastery level (the gift of a new era) on [line].
class ChooseEraGift extends GameCommand {
  final String line;
  const ChooseEraGift(super.playerId, this.line);
  @override
  String get type => 'chooseEraGift';
}

/// Exchanges [amount] of [from] for [to] at a market (2:1).
class Exchange extends GameCommand {
  final String marketId;
  final ResourceType from;
  final ResourceType to;
  final int amount;
  const Exchange(super.playerId, this.marketId, this.from, this.to, this.amount);
  @override
  String get type => 'exchange';
}

/// A land unit steps on board a boat next to it.
class Embark extends GameCommand {
  final String unitId;
  final String boatId;
  const Embark(super.playerId, this.unitId, this.boatId);
  @override
  String get type => 'embark';
}

/// A passenger steps off a boat onto the land tile at [target].
class Disembark extends GameCommand {
  final String unitId;
  final Position target;
  const Disembark(super.playerId, this.unitId, this.target);
  @override
  String get type => 'disembark';
}

/// A minelayer lays a mine on the water tile it is on.
/// An architect tears down the own building it stands on.
class Demolish extends GameCommand {
  final String unitId;
  const Demolish(super.playerId, this.unitId);
  @override
  String get type => 'demolish';
}

/// [playerId] makes its city [cityId] the capital.
class MoveCapital extends GameCommand {
  final String cityId;
  const MoveCapital(super.playerId, this.cityId);
  @override
  String get type => 'moveCapital';
}

class LayMine extends GameCommand {
  final String unitId;
  const LayMine(super.playerId, this.unitId);
  @override
  String get type => 'layMine';
}

/// A minelayer (sea barrier) or an architect (dam) builds on the water tile [target].
class BuildOnWater extends GameCommand {
  final String unitId;
  final BuildingType buildingType;
  final Position target;
  const BuildOnWater(super.playerId, this.unitId, this.buildingType, this.target);
  @override
  String get type => 'buildOnWater';
}

/// [playerId] declares war on [other].
class DeclareWar extends GameCommand {
  final String other;
  const DeclareWar(super.playerId, this.other);
  @override
  String get type => 'declareWar';
}

/// [playerId] offers [other] peace (when at war), a pact or an alliance.
class Propose extends GameCommand {
  final String other;
  final ProposalKind kind;

  /// Payments, trade, shared sight, a border guarantee.
  final DealTerms? terms;
  const Propose(super.playerId, this.other, this.kind, [this.terms]);
  @override
  String get type => 'propose';
}

/// [playerId] answers a proposal that [from] made: the one of [kind], or without a kind the oldest one (two can be open at once).
class Respond extends GameCommand {
  final String from;
  final bool accept;
  final ProposalKind? kind;
  const Respond(super.playerId, this.from, this.accept, {this.kind});
  @override
  String get type => 'respond';
}

/// [playerId] leaves its alliance (peace with the allies, not war).
class LeaveAlliance extends GameCommand {
  const LeaveAlliance(super.playerId);
  @override
  String get type => 'leaveAlliance';
}

/// [playerId] settles a coming event ([eventKey] as the weather report names
/// it, [option] 'buyFood' or 'sitOut'). Without a choice the event is sat out.
class ChooseEventOption extends GameCommand {
  final String eventKey;
  final String option;
  const ChooseEventOption(super.playerId, this.eventKey, this.option);
  @override
  String get type => 'chooseEventOption';
}

/// [playerId] ends every running deal with [other] early.
class EndDeal extends GameCommand {
  final String other;
  const EndDeal(super.playerId, this.other);
  @override
  String get type => 'endDeal';
}

/// [playerId] hacks the research of [target] from its data centre: the target's universities work slower for a number of rounds
/// (`CyberRules.hack`). There is one kind of hack, so the command carries none (arsenal concept 6.2.5 rule 6).
class Hack extends GameCommand {
  final String target;
  const Hack(super.playerId, this.target);
  @override
  String get type => 'hack';
}

/// Consume a spy on foreign land to acquire one eligible technology.
class StealTechnology extends GameCommand {
  final String spyId;
  final String techId;
  const StealTechnology(super.playerId, this.spyId, this.techId);
  @override
  String get type => 'stealTechnology';
}

/// [playerId], a person, gives the game up (see `SurrenderRules`).
class GiveUp extends GameCommand {
  const GiveUp(super.playerId);
  @override
  String get type => 'giveUp';
}

/// Aircraft [unitIds] (a squad from one base) strike [target]; [escortIds] are fighters of the same base sent along.
class AirAttack extends GameCommand {
  final List<String> unitIds;
  final Position target;
  final List<String> escortIds;
  const AirAttack(super.playerId, this.unitIds, this.target, {this.escortIds = const []});
  @override
  String get type => 'airAttack';
}

/// Aircraft [unitIds] uncover the area around [target].
class AirScout extends GameCommand {
  final List<String> unitIds;
  final Position target;
  const AirScout(super.playerId, this.unitIds, this.target);
  @override
  String get type => 'airScout';
}

/// Aircraft [unitIds] stay over [centre] until their owner's next turn.
class AirPatrol extends GameCommand {
  final List<String> unitIds;
  final Position centre;
  const AirPatrol(super.playerId, this.unitIds, this.centre);
  @override
  String get type => 'airPatrol';
}

/// Aircraft [unitIds] fly to the own base on [base], which becomes their home.
class AirRelocate extends GameCommand {
  final List<String> unitIds;
  final Position base;
  const AirRelocate(super.playerId, this.unitIds, this.base);
  @override
  String get type => 'airRelocate';
}

/// The paratroopers aboard the transport plane [unitId] jump around [target].
class AirJump extends GameCommand {
  final String unitId;
  final Position target;
  const AirJump(super.playerId, this.unitId, this.target);
  @override
  String get type => 'airJump';
}

/// The transport helicopter [unitId] picks up [passengerIds] and sets them down on [drop].
class AirLift extends GameCommand {
  final String unitId;
  final List<String> passengerIds;
  final Position drop;
  const AirLift(super.playerId, this.unitId, this.passengerIds, this.drop);
  @override
  String get type => 'airLift';
}

/// The turn of the player begins: its patrols and what its scouting flights uncovered end. The computer players send it
/// before they act, so that a replay ends them at the same place.
class BeginTurn extends GameCommand {
  const BeginTurn(super.playerId);
  @override
  String get type => 'beginTurn';
}
