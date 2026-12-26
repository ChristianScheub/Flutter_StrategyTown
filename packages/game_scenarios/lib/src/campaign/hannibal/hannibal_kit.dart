export '../army_kit.dart';

/// What Carthage knows; [siegeTechs] adds what it takes to build engines for a siege.
const punicTechs = {'bronze_weapons', 'horseback_riding', 'archery', 'war_elephants', 'drill', 'tools', 'writing', 'mathematics'};
const siegeTechs = {...punicTechs, 'siege_engineering', 'siege_crews'};
