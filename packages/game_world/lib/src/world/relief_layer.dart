/// The real mountains of a fixed world: where the land is high. The engine turns them into
/// mountain tiles (the Alps, the Pyrenees); a world without a relief layer has only the
/// mountains of the ordinary generator.
abstract interface class ReliefLayer {
  /// Whether the tile ([x], [y]) is part of a mountain range of the real map.
  bool isMountain(int x, int y);
}
