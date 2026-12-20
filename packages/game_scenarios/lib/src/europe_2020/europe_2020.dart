import 'package:game_core/game_core.dart';

/// Europe today: every country of the map is a faction and a player; the human plays one of them (Germany if the set-up names
/// none), each starts with its capital and the cities its strength (gross domestic product) earns, built up as towns. The
/// rest is the free game: its rules, its computer players, its victory and its scoring.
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
);
