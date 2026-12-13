/// The numbers that set how strong towers are and what they cost: the only
/// place to turn when towers prove too strong or too weak (see docs/tower-fire.md).
abstract final class TowerBalance {
  /// The attack of a level-1 tower.
  static const int baseAttack = 10;

  /// By how much the attack grows with each level (one factor, no second one).
  static const double attackGrowth = 1.3;

  /// By how much each upgrade costs more than the one before.
  static const double costGrowth = 1.36;

  /// The cost of the first upgrade as a share of base cost x upgrade factor.
  static const double costShare = 0.147;
}
