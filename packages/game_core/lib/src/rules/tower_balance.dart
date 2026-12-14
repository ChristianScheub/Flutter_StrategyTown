/// The numbers that set how strong towers are and what they cost: the only
/// place to turn when towers prove too strong or too weak (see docs/tower-fire.md).
abstract final class TowerBalance {
  /// The attack of a level-1 tower.
  static const int baseAttack = 10;

  /// By how much the attack grows with each level (one factor, no second one).
  /// (A variable and the limit below only on the experiment branch.)
  static double attackGrowth = 1.3;
  static int? experimentMaxLevel;

  /// By how much each upgrade costs more than the one before.
  static const double costGrowth = 1.36;

  /// The cost of the first upgrade as a share of base cost x upgrade factor.
  static const double costShare = 0.147;

  /// By how much the maximum health of a tower, a fortress and a flak tower
  /// grows with each level. 1.25 is the knob to turn when towers fall too
  /// easily (level 25: 31 800 instead of 11 900 health); see docs/tower-breach.md.
  static const double healthGrowth = 1.2;

  /// A tower, fortress or flak tower is in breach while its health is below
  /// this share of its maximum (see docs/tower-breach.md).
  static const double breachShare = 0.25;

  /// How many units of the tile a tower, fortress or flak tower garrisons
  /// (they get the building's defence bonus).
  static const int garrisonRoom = 50;

  /// The defence points per level the garrison of those buildings gets.
  static const int garrisonDefencePerLevel = 3;

  /// A building taken over has its level divided by this (rounded down, at
  /// least 1), and
  static const int captureLevelDivisor = 2;

  /// this share of the new maximum health.
  static const double captureHealthShare = 0.5;
}
