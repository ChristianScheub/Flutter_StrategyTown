/// A place on the Europe map where a country starts a city (tile of the game).
class EuropeSite {
  final String name;
  final int x;
  final int y;
  const EuropeSite(this.name, this.x, this.y);
}

/// A country of the Europe scenario (see `europe_data.dart`, which the tool
/// `tool/europe_map/build_europe.py` writes).
class EuropeNation {
  /// Short code, e.g. `DEU`; the id of the country in the game and in saves.
  final String id;
  final String name;

  /// How many tiles of the map the country covers.
  final int tiles;

  /// The gross domestic product in million US dollars (Natural Earth, 2019; the
  /// sum of the parts for a country made of several).
  final int gdp;

  /// How many cities the country starts with besides its capital: by its [gdp]
  /// (from 1,000,000: 8, from 250,000: 7, from 50,000: 6, else 5).
  final int cities;

  /// The capital first, then the other start cities by size, then spare
  /// sites for when one of them cannot be founded.
  final List<EuropeSite> sites;

  const EuropeNation({
    required this.id,
    required this.name,
    required this.tiles,
    required this.gdp,
    required this.cities,
    required this.sites,
  });

  EuropeSite get capital => sites.first;
}
