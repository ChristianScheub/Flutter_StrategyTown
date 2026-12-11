import '../models/game/game_state.dart';

/// Why a game action was rejected.
enum ActionError {
  unitNotFound,
  buildingNotFound,
  notOwner,
  cannotAct,
  notWalkable,
  outOfRange,
  wrongUnitType,
  cannotBuildHere,
  notEnoughResources,
  nothingToHarvest,
  cannotHarvest,
  cannotFoundCity,
  cannotTrain,
  nothingToRepair,
  nothingToAttack,

  /// Ranged units cannot take over a building: that needs a unit on the spot.
  cannotCaptureAtRange,

  /// The player already has as many of this building as allowed (libraries: 3).
  alreadyBuilt,

  /// Research needs a library first.
  noLibrary,
  universityBusy,
  unknownTechnology,
  alreadyResearched,
  missingPrerequisite,

  /// The building needs a technology the player has not researched.
  notResearched,

  /// The technology is in the tree but its effect is not built yet.
  notAvailableYet,

  /// The era of this technology is not open yet.
  eraLocked,

  /// A harbour must stand right next to the water.
  needsCoast,

  /// No free water tile beside the harbour for a new boat.
  noSpawnTile,

  /// A unit on board a boat cannot act.
  embarked,
  notEmbarked,
  boatFull,
  notAdjacent,
  notWater,
  alreadyMined,
  occupied,
  noPath,
  gameOver,
  eliminated,

  /// A diplomatic step the current relation does not allow.
  diplomacyInvalid,

  /// War cannot be declared yet after a peace treaty.
  peaceLock,

  /// An alliance cannot be left in its first rounds.
  allianceLocked,

  /// An alliance would have more than three members.
  groupTooBig,

  /// There is no such open proposal.
  noProposal,

  /// The same proposal is already open.
  alreadyProposed,

  /// The building is at the highest level its type has.
  maxLevel,

  /// A city centre cannot be torn down.
  cannotDemolish,
}

/// Outcome of applying a rule to a [GameState].
///
/// On success [state] is the new state; on failure it is the unchanged input
/// state and [error] says why.
class ActionResult {
  final GameState state;
  final ActionError? error;

  const ActionResult.ok(this.state) : error = null;
  const ActionResult.fail(this.state, ActionError this.error);

  bool get ok => error == null;
}
