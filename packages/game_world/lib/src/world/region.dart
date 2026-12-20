/// A place where a region may found a city: a real city of the map, in the order of the region's list
/// (the capital first, then the other start cities by size, then spares for when one cannot be founded).
final class RegionSite {
  const RegionSite(this.name, this.x, this.y);

  final String name;
  final int x, y;
}

/// One region of a layer: a country, a province, a tribe. Plain data; what a region MEANS in a scenario
/// (who plays it, how many cities it starts with) is the scenario's business.
final class Region {
  const Region({
    required this.id,
    required this.name,
    this.anchorX,
    this.anchorY,
    this.color,
    this.strength = 0,
    this.sites = const [],
  });

  /// A short stable id (`DEU`), the one a scenario names the region by.
  final String id;
  final String name;

  /// Where the name is written on a map (null: the display chooses).
  final int? anchorX, anchorY;

  /// A colour hint as 0xAARRGGBB (null: the display chooses).
  final int? color;

  /// How strong the region is (for Europe its gross domestic product): scenarios turn it into a number of
  /// start cities. It decides nothing by itself.
  final int strength;

  /// The places cities may be founded, in order of preference (see [RegionSite]).
  final List<RegionSite> sites;
}
