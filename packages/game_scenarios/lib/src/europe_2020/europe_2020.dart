import 'package:game_core/game_core.dart';

/// How the cities of a country are built up, by its strength: the stronger the country, the more stands round each city. All of
/// them are towns round a larger capital, with a ring of walls round the core, harbours where the city lies at the coast, and the
/// libraries that keep the research of a start in a later era (the capital a library and a university, the next two cities a
/// library each: three libraries, the most a player may have). The numbers are first values, not tuned (concept D-86); the
/// levels are three above those of the other Europe map (cities here, every other building by [StartProfile.extraLevels]).
const _great = CityPreset(
    cityLevel: 6, capitalLevel: 8, housing: 3, capitalHousing: 4, farms: 8, lumberCamps: 5, mines: 3, wallRing: true, harbours: 2,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);
const _large = CityPreset(
    cityLevel: 6, capitalLevel: 8, housing: 3, capitalHousing: 4, farms: 6, lumberCamps: 4, mines: 2, wallRing: true, harbours: 2,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);
const _medium = CityPreset(
    cityLevel: 6, capitalLevel: 8, housing: 3, capitalHousing: 3, farms: 5, lumberCamps: 3, mines: 2, wallRing: true, harbours: 1,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);
const _small = CityPreset(
    cityLevel: 6, capitalLevel: 8, housing: 2, capitalHousing: 3, farms: 4, lumberCamps: 3, mines: 1, wallRing: true, harbours: 1,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);

/// Europe today: every country of the map is a faction and a player; the human plays one of them (Germany if the set-up names
/// none), each starts with its capital and the cities its strength (gross domestic product) earns, built up as towns with their
/// walls, harbours and fields. The rest is the free game: its rules, its computer players, its victory and its scoring.
final europe2020 = Scenario(
  id: 'europe_2020',
  title: 'Europe 2020',
  blurb: 'Lead one of the countries of Europe as it is today.',
  group: 'Modern',
  factionNoun: 'country',
  start: SiteStart(
    mapId: Maps.europe,
    regions: Maps.europeModern,
    defaultFaction: 'DEU',
    // From 1,000,000 million US dollars 8 cities beside the capital, from 250,000 7, from 50,000 6, else 5.
    cities: CityCount.byStrength([(1000000, 8), (250000, 7), (50000, 6)], otherwise: 5),
  ),
  // The same tiers as the cities: from 1,000,000 million US dollars the biggest build-up, from 250,000 the large one, from 50,000
  // the medium one, else the small one.
  // The land is built up as the cities are: a wall along the border of every country and outposts (level 5) that fill its inside, so
  // that every country holds its land from the first round through what its buildings claim (concept D-90).
  // Today is the modern age (era V): what its start knows, kept by the libraries in the cities.
  profile: StartProfile(
    era: 5,
    extraLevels: 3,
    citiesByStrength: CityPresets.byStrength([(1000000, _great), (250000, _large), (50000, _medium)], otherwise: _small),
    land: LandPreset(),
  ),
);
