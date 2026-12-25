import 'package:game_core/game_core.dart';

export '../army_kit.dart';

/// What the missions of Frederick the Great's life share.

/// What the armies of the powder age know.
const powderTechs = {
  'tools', 'writing', 'mathematics', 'quarrying', 'bronze_weapons', 'ironworking', 'horseback_riding', 'siege_engineering',
  'gunpowder', 'cavalry_tactics', 'artillery',
};

/// Every mission of the chapter closes what comes after the powder age; training and building stay open.
final Locks powderAge = Locks(techs: {for (final t in TechTree.standard.technologies) if (t.era > 3) t.id});

/// Food of the computer sides: they never starve before the round limit.
const hostFood = 99999;
