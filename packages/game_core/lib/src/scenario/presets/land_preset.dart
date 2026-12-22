import '../../rules/claim_balance.dart';

/// How the land of a faction is built up at the start, besides its cities: a wall along its border and outposts that fill its
/// inside. All of it is ordinary buildings, placed without cost and without research (the start is not paid for), and the land
/// the faction holds is what the buildings claim, as in every game: no land is given apart from them.
final class LandPreset {
  const LandPreset({this.borderWall = true, this.fillLevel = 5});

  /// Whether a wall runs along the border: a wall on every free tile of the faction that touches land of another faction (not on
  /// water, bare mountain, iron or the core of a city). A wall holds its own tile, so the line marks the border and closes it to
  /// the units of the others at peace. A wall may stand inside a claim of a neighbour that reaches over the border (about one in
  /// nine): a one-tile enclave of its own country, which the territory allows (a building's own tile is always its owner's) and
  /// which closes the line; the rule of the game for a build order (no building on the land of another player) is not asked here.
  final bool borderWall;

  /// The level of the outposts (farms on grass, lumber camps in forest, mines on stone and iron) that fill the inside of the
  /// faction, 0 for no fill. The radius of what an outpost claims follows from its level ([fillRadius]), and the outposts stand
  /// so that their claims cover the land without a gap and never reach over the border.
  final int fillLevel;

  /// How far an outpost of [fillLevel] claims (1 up to level 4, 2 from level 5, 3 from level 10).
  int get fillRadius => ClaimBalance.grown(ClaimBalance.outpostRadius, ClaimBalance.outpostGrowthLevels, fillLevel);
}
