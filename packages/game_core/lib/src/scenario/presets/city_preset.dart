import '../../models/buildings/building.dart';

/// How a start city is built up: its level, the housing on its core, the buildings beside the housing, a ring of walls round the
/// core, harbours at the coast, and the farms, lumber camps and mines in its countryside. The table of what a scenario (or one
/// of its factions) can pick; the buildings are placed without cost and without research (the start is not paid for).
///
/// Library and university are an example of why presets differ: `ResearchRules.advance` forgets the research of a player
/// without a library, so a faction that starts in a later era needs one (the rule stays, nothing checks the author).
final class CityPreset {
  const CityPreset({
    required this.cityLevel,
    required this.capitalLevel,
    required this.housing,
    required this.capitalHousing,
    required this.farms,
    required this.lumberCamps,
    required this.mines,
    this.capitalCore = const [],
    this.cityCore = const [],
    this.cityCoreCities = 0,
    this.wallRing = false,
    this.harbours = 0,
  });

  /// A city starts as a town (level [cityLevel], the capital level [capitalLevel]: a bigger area of its own), with the
  /// [housing] that level needs people for (see `CityArea.peopleNeededFor`).
  final int cityLevel, capitalLevel;
  final int housing, capitalHousing;

  /// What stands in the countryside of every city, on the nearest tiles that fit.
  final int farms, lumberCamps, mines;

  /// What stands on the core of the capital and of the first [cityCoreCities] other cities beside the housing (a library, a
  /// university), as far as the core has room: the housing comes first, a city is never made a village for lack of room for
  /// these. (A player may have three libraries: `BuildRules.maxPerPlayer`.)
  final List<BuildingType> capitalCore, cityCore;
  final int cityCoreCities;

  /// Whether a ring of walls closes round the core of every city, on the tiles just outside it (walls stand on any land a unit
  /// can walk on, a wood or a field too; water and bare mountain leave a gap, a core of another city is not walled through).
  final bool wallRing;

  /// How many harbours a city at the coast gets, on its core or right next to it where a tile touches open water (a city
  /// that has no such tile gets none: a harbour needs the coast).
  final int harbours;

  /// The plain start where a profile says nothing (first values, not tuned): towns round a larger capital, each with housing, two farms,
  /// two lumber camps and a mine.
  static const CityPreset modern = CityPreset(
    cityLevel: 3,
    capitalLevel: 5,
    housing: 2,
    capitalHousing: 3,
    farms: 2,
    lumberCamps: 2,
    mines: 1,
  );

  /// The Middle Ages: the same towns, but the capital has a library and a university (the research of a start in a later era
  /// lives in the library) and the next two cities a library of their own: three libraries, the most a player may have.
  static const CityPreset medieval = CityPreset(
    cityLevel: 3,
    capitalLevel: 5,
    housing: 2,
    capitalHousing: 3,
    farms: 2,
    lumberCamps: 2,
    mines: 1,
    capitalCore: [BuildingType.library, BuildingType.university],
    cityCore: [BuildingType.library],
    cityCoreCities: 2,
  );

  /// Villages: level 2, no housing and nothing beside it, a farm and a lumber camp (a people that has not built towns yet).
  static const CityPreset village = CityPreset(
    cityLevel: 2,
    capitalLevel: 2,
    housing: 0,
    capitalHousing: 0,
    farms: 1,
    lumberCamps: 1,
    mines: 0,
  );
}

/// The city presets of a scenario by the strength of a faction (for Europe today the gross domestic product of its countries),
/// as [CityCount] gives the number of cities: the strongest tier whose threshold the strength reaches, else [otherwise]. So a
/// large country is built up more than a small one.
final class CityPresets {
  /// [tiers] are (smallest strength, preset) pairs, strongest first.
  const CityPresets.byStrength(this.tiers, {required this.otherwise});

  final List<(int, CityPreset)> tiers;
  final CityPreset otherwise;

  /// The preset of a faction of [strength].
  CityPreset of(int strength) {
    for (final (least, preset) in tiers) {
      if (strength >= least) return preset;
    }
    return otherwise;
  }
}
