import 'package:game_core/game_core.dart';

import '../age_kit.dart';

export '../army_kit.dart';

/// What the riders of the steppe know; [siege] adds the engines they learn from the walled lands.
const steppeTechs = {'tools', 'writing', 'mathematics', 'quarrying', 'bronze_weapons', 'ironworking', 'archery', 'horseback_riding'};
const siegeTechs = {...steppeTechs, 'siege_engineering', 'siege_crews'};

/// The chapter is set in the second era.
final Locks steppeAge = ageLocks(2, siegeTechs);
