import 'package:game_core/game_core.dart';

import '../ww2/kit.dart';

/// What Elin Varga's forces know at the start of the chapter.
final modernTechs = {
  ...ww2Techs,
  ...EraPresets.techsFor(6),
  'jet_engines', 'stealth_technology', 'special_forces', 'aesa_radar', 'sonar_networks', 'drone_warfare',
  'autonomous_vessels', 'drone_swarms', 'rocketry', 'integrated_air_defence', 'composite_hulls', 'naval_guidance',
  'main_battle_tank', 'combined_arms',
};

/// Era VI is the last one, so nothing is locked. To lock the nuclear weapons, this is the one line to fill, e.g.
/// `Locks(techs: {'nuclear_weapons', 'intercontinental_missiles', 'submarine_launched_missiles'})`.
const Locks modernLocks = Locks();

/// Every unit type that fights on land.
final Set<UnitType> landFighters = {
  for (final t in UnitType.values)
    if (UnitSpecs.of(t).domain == UnitDomain.land && UnitSpecs.of(t).role != CombatRole.none || t == UnitType.commander) t,
};

/// An airfield with a long reach, for drones and stealth aircraft.
Piece airbase(int x, int y) => Piece.building(BuildingType.airfield, x, y, level: 6);
