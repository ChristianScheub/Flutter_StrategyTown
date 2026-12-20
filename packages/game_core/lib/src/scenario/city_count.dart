/// How many cities beside its capital a faction starts with, from its strength (for Europe today the gross domestic
/// product of its countries): the strongest tier whose threshold the strength reaches, else [otherwise]. The numbers are
/// the scenario's, not the map's (the pipeline no longer decides them).
final class CityCount {
  /// [tiers] are (smallest strength, cities) pairs, strongest first.
  const CityCount.byStrength(this.tiers, {required this.otherwise});

  final List<(int, int)> tiers;
  final int otherwise;

  /// The number of cities besides the capital for a faction of [strength].
  int of(int strength) {
    for (final (least, cities) in tiers) {
      if (strength >= least) return cities;
    }
    return otherwise;
  }
}
