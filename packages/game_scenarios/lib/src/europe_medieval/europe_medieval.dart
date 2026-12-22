import 'package:game_core/game_core.dart';

/// How the cities of a realm are built up, by its strength (the sum over its lands): the stronger the realm, the more stands round
/// each city. All of them are towns round a larger capital, with the libraries of the Middle Ages (the capital a library and a
/// university, the next two cities a library each: three libraries, the most a player may have), a ring of walls round the core
/// and harbours where the city lies at the coast. The numbers are those of Europe 2020 (first values, not tuned; concept D-89), except
/// the housing of a capital: 3 in every tier, because the housing is placed before the library and the university and a cramped
/// capital would lose them (a capital of level 5 needs 18 people, and 3 housing give 19).
const _great = CityPreset(
    cityLevel: 3, capitalLevel: 5, housing: 3, capitalHousing: 3, farms: 8, lumberCamps: 5, mines: 3, wallRing: true, harbours: 2,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);
const _large = CityPreset(
    cityLevel: 3, capitalLevel: 5, housing: 3, capitalHousing: 3, farms: 6, lumberCamps: 4, mines: 2, wallRing: true, harbours: 2,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);
const _medium = CityPreset(
    cityLevel: 3, capitalLevel: 5, housing: 3, capitalHousing: 3, farms: 5, lumberCamps: 3, mines: 2, wallRing: true, harbours: 1,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);
const _small = CityPreset(
    cityLevel: 3, capitalLevel: 5, housing: 2, capitalHousing: 3, farms: 4, lumberCamps: 3, mines: 1, wallRing: true, harbours: 1,
    capitalCore: [BuildingType.library, BuildingType.university], cityCore: [BuildingType.library], cityCoreCities: 2);

/// Europe around 1300: the realms of the Middle Ages on the map of Europe. The proof that a second scenario is a file and
/// nothing else (concept 6.2): the lands of today are grouped into realms (one faction owns several regions of the layer), a
/// start in the Middle Ages (research of era II, libraries and a university in the cities), the Ottomans an era ahead, an alliance
/// of the western realms and two old wars. Everything else is the free game's: its rules, its computer players, its victory and
/// its scoring.
///
/// The borders are those of the countries of today (the region layer of Europe): a layer with the borders of 1300 is a second
/// layer file on the same map, and this scenario would name it instead of `Maps.europeModern`.
final europeMedieval = Scenario(
  id: 'europe_medieval',
  title: 'Europe, Middle Ages',
  blurb: 'Lead one of the realms of Europe around 1300, with its allies and its old wars.',
  group: 'Middle Ages',
  factionNoun: 'realm',
  start: SiteStart(
    mapId: Maps.europe,
    regions: Maps.europeModern,
    defaultFaction: 'FRA',
    // From 3,000,000 (the sum over the lands of the realm) 8 cities beside the capital, from 1,000,000 7, from 400,000 6, else 5.
    cities: CityCount.byStrength([(3000000, 8), (1000000, 7), (400000, 6)], otherwise: 5),
    factions: [
      Faction(id: 'HRE', name: 'Holy Roman Empire', regions: ['DEU', 'AUT', 'CZE', 'CHE', 'NLD', 'BEL', 'SVN'], colour: 0xFFC9A96A),
      Faction(id: 'FRA', name: 'Kingdom of France', regions: ['FRA'], colour: 0xFFB8963E),
      Faction(id: 'ENG', name: 'Kingdom of England', regions: ['GBR', 'IRL'], colour: 0xFFB5483A),
      Faction(id: 'ESP', name: 'Castile and Aragon', regions: ['ESP'], colour: 0xFFD08B3A),
      Faction(id: 'PRT', name: 'Portugal', regions: ['PRT'], colour: 0xFF5E9A4B),
      Faction(id: 'ITA', name: 'The Italian Republics', regions: ['ITA'], colour: 0xFFA5558F),
      Faction(id: 'POL', name: 'Poland and Lithuania', regions: ['POL', 'LTU'], colour: 0xFFC8553D),
      Faction(id: 'HUN', name: 'Hungary', regions: ['HUN', 'HRV', 'SVK', 'ROU'], colour: 0xFF7A9E3C),
      Faction(id: 'BYZ', name: 'Byzantium', regions: ['GRC', 'BGR', 'SRB', 'ALB', 'WBK', 'BIH'], colour: 0xFF8E57A8),
      // The Ottomans stand in the next era: a faction's own profile wins over the scenario's.
      Faction(id: 'OTT', name: 'The Ottomans', regions: ['TUR'], colour: 0xFF8A3B3B, profile: StartProfile(era: 3)),
      Faction(id: 'SCA', name: 'The Northern Kingdoms', regions: ['SWE', 'NOR', 'DNK', 'FIN', 'ISL'], colour: 0xFF6FA06A),
      Faction(id: 'RUS', name: "Rus'", regions: ['UKR', 'BLR', 'MDA', 'LVA', 'EST'], colour: 0xFFCF9E4E),
    ],
  ),
  // The same tiers as the cities: from 3,000,000 the biggest build-up, from 1,000,000 the large one, from 400,000 the medium one,
  // else the small one.
  // The land is built up as in Europe 2020: a wall along the border of every realm and outposts (level 5) that fill its inside, so
  // that every realm holds its land from the first round through what its buildings claim (concept D-91).
  profile: StartProfile(
    era: 2,
    citiesByStrength: CityPresets.byStrength([(3000000, _great), (1000000, _large), (400000, _medium)], otherwise: _small),
    land: LandPreset(),
  ),
  alliances: [
    Alliance(['FRA', 'ESP', 'PRT']),
  ],
  wars: [
    War(['FRA', 'ENG']),
    War(['OTT', 'BYZ']),
  ],
  allianceLimit: 4,
);
