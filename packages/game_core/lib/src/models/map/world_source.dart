/// Where the water of a map comes from: what [kindAt] says about a tile is one
/// of the `WorldKind`s (sea, river, lake, ford or plain land). The generated
/// world (`WorldGen`) and the fixed map of a scenario (`EuropeWorld`) both are one.
abstract interface class WorldSource {
  /// The `WorldKind` of the tile ([x], [y]).
  int kindAt(int x, int y);
}
