import '../models/game/game_state.dart';

/// Why a game action was rejected.
enum ActionError {
  /// Closed in this mission.
  missionLocked,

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
  siloLimit,
  wonderMissing,
  nothingToRepair,
  nothingToAttack,

  /// Ranged units cannot take over a building: that needs a unit on the spot.
  cannotCaptureAtRange,
  /// An amphibious unit in the water cannot attack.
  swimming,

  /// No free seat on the airfield or carrier.
  airfieldFull,

  /// An airfield with aircraft on it cannot be demolished.
  aircraftAboard,
  carrierFull,

  /// The aircraft has had its order of this round.
  alreadyFlown,

  /// The way leads over land that is closed to the player.
  noOverflight,

  /// The aircraft, or the place it should fly to, is no airfield or carrier of its owner.
  noAirBase,

  /// The paratroopers or passengers find no free tile to land on.
  notEnoughFreeTiles,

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

  /// The mastery line cannot be bought: it is unknown or a row of the table
  /// that is not open (`MasteryLineInfo.available`).
  masteryLocked,

  /// The line stands at the highest level its era allows (2 per era).
  masteryCapReached,

  /// The line has reached its last level (30).
  masteryMaxLevel,

  /// A level above 10 can only be bought by a line that stands at level 10.
  masteryTailNeedsTen,

  /// A level of this line is being researched already, or the level asked
  /// for is not the next one.
  masteryRunning,
  masteryWrongLevel,

  /// There is no university to do the work (build one first).
  noUniversity,

  /// There is no free era gift to choose.
  noEraGift,

  /// A harbour must stand right next to the water.
  needsCoast,

  /// No free water tile beside the harbour for a new boat.
  noSpawnTile,

  /// A unit on board a boat cannot act.
  embarked,
  noUpgradeBase,
  cargoAboard,
  actionsSpent,
  notEmbarked,
  boatFull,
  notAdjacent,

  /// A runway-bound transport plane can load or unload ordinary troops only
  /// on an own airfield. Paratroopers are exempt because they jump.
  noRunway,
  notWater,
  alreadyMined,
  occupied,
  noPath,
  gameOver,
  eliminated,

  /// A diplomatic step the current relation does not allow.
  diplomacyInvalid,

  /// A technology may not change hands in this deal (`TechTradeRules.problem`
  /// says why).
  techTradeInvalid,

  /// War cannot be declared yet after a peace treaty.
  peaceLock,

  /// An alliance cannot be left in its first rounds.
  allianceLocked,

  /// An alliance would have more members than the limit of the game (three, or the scenario's own).
  groupTooBig,

  /// The alliance would unite everybody still in the game (which would end
  /// it at once): with two players left there is no alliance at all.
  allianceEndsGame,

  /// There is no such open proposal.
  noProposal,

  /// The same proposal is already open.
  alreadyProposed,

  /// The building is at the highest level its type has.
  maxLevel,
  storeFull,

  /// A city centre cannot be torn down.
  cannotDemolish,

  /// City buildings (library, university, market, the workshops, housing,
  /// landmarks) only stand on a tile of an own city.
  notInCityArea,

  /// Farms, fortresses and airfields do not stand on city tiles.
  reservedForCity,

  /// Nobody builds on the tiles of another player's city.
  foreignCityArea,

  /// Nobody builds or founds a city on land that another player holds (every building claims at least its own tile, cities,
  /// towers, fortresses and outposts more; see `Territory`).
  foreignTerritory,

  /// A tower or fortress must touch land of an own city, tower or fortress when it is built.
  notLinked,

  /// A building put up without a unit (`BuildAt`) only goes on land of the player.
  notOwnTerritory,

  /// The way leads over the land of a player at peace or in a pact: it is closed (war opens it, a pact allows no war). The
  /// war prompt asks `TerritoryRules.ownersToCross` whom to fight.
  borderClosed,

  /// A new city cannot be founded on the tiles of a city.
  tooCloseToCity,

  /// The game keeps a wider distance between city centres (see
  /// `GameState.cityGap`) and another city stands closer than that.
  cityGap,

  /// The city has as many of this building as its size allows (universities:
  /// 1, from a town 2; landmarks: 1 in a city, 2 in the capital).
  cityLimit,

  /// The city needs more people for its next level (build housing).
  needsPeople,

  /// Landmarks need a city of level 5 or more.
  cityTooSmall,

  /// Only the capital reaches city level 8 (move the capital first).
  capitalTaken,

  /// The city is the capital already.
  isCapital,

  /// The capital moved a short while ago.
  capitalPause,

  /// Not while a captured capital is counting down (see `CapitalRules`).
  capitalClaim,

  /// A capital cannot be demolished.
  capitalStands,

  /// The building was repaired this round already (a tenth a round).
  repairedThisRound,

  /// The event is not one that can be decided now.
  noSuchEvent,

  /// The choice needs a market of the player's.
  noMarket,

  /// A plague runs: the cities do not grow now.
  plague,

  /// The boat lies on dry land (the water fell away in a drought).
  stranded,

  /// A hack needs a data centre of the player and a completed technology that enables it (`cyber_warfare`).
  hackUnavailable,

  /// The target was hacked within the last `CyberRules.hackCooldown` rounds (the cooldown is per target).
  hackCooldown,

  /// The target has not researched `networks`: a player that stayed offline cannot be hacked.
  notOnline,

  /// The target of a hack is the player itself, an ally, an eliminated player or nobody.
  hackTargetInvalid,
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
