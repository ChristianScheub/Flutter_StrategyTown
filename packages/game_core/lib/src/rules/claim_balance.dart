/// How far each kind of building claims land around itself. The one place of these numbers (the knobs of Q-03 in the concept),
/// like [CityGrowth] for the city and [TowerBalance] for the towers.
abstract final class ClaimBalance {
  /// A fortress claims a diamond of this radius.
  static const int fortressRadius = 4;

  /// A harbour claims a diamond of this radius.
  static const int harbourRadius = 2;

  /// A defensive tower claims 2 tiles around it, one more from level 5 and one more from level 10 (at most 4).
  static const int towerRadius = 2;
  static const List<int> towerGrowthLevels = [5, 10];

  /// A mine, lumber camp or farm claims 1 tile around it, 2 from level 5 and 3 from level 10 (they have no level cap, so the
  /// radius has one).
  static const int outpostRadius = 1;
  static const List<int> outpostGrowthLevels = [5, 10];

  /// [base] plus one for each of [levels] that [level] has reached.
  static int grown(int base, List<int> levels, int level) {
    var r = base;
    for (final l in levels) {
      if (level >= l) r++;
    }
    return r;
  }
}
