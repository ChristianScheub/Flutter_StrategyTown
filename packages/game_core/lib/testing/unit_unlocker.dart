// Small worlds and helpers of the tests (`unit_unlocker_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

/// The unit types that no technology unlocks: `ResearchRules.canTrain` is true for everybody without an
/// unlocker (research_rules.dart, `canTrain`), so a type with no unlocking technology is free to train
/// whether or not that was meant. The list is the whole set of such types today; a new unit type either
/// gets a technology that unlocks it or is added here with a reason (arsenal concept, R-24).
const free = <UnitType, String>{
  UnitType.settler: 'the founding unit of a city, trained from the start',
  UnitType.farmer: 'a worker of the first era',
  UnitType.lumberjack: 'a worker of the first era',
  UnitType.miner: 'a worker of the first era',
  UnitType.architect: 'a worker of the first era',
  UnitType.commander: 'the leader, trained from the start',
  UnitType.knight: 'the first heavy cavalry: gated by the level of the barracks (3), not by a technology',
  UnitType.soldierTroop: 'the first infantry, trained from the start',
  UnitType.archer: 'the first ranged unit, trained from the start',
  UnitType.virtualTower: 'never trained: the stand-in of a tower in a fight',
};
