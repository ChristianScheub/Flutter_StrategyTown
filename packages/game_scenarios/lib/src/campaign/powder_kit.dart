import 'package:game_core/game_core.dart';

import 'age_kit.dart';

/// What the chapters of the powder age share.

/// What the armies of the powder age know.
const powderTechs = {
  'tools', 'writing', 'mathematics', 'quarrying', 'bronze_weapons', 'ironworking', 'horseback_riding', 'siege_engineering',
  'gunpowder', 'cavalry_tactics', 'artillery',
};

/// The chapters are set in the third era: what comes after it stays closed, training and building stay open.
final Locks powderAge = ageLocks(3, powderTechs);

/// Food of the computer sides: they never starve before the round limit.
const hostFood = 99999;
