import 'relief_layer.dart';
import 'world_frame.dart';

/// Where the water and the land of a map come from. What [kindAt] says about a tile is one of
/// the `WorldKind`s (sea, river, lake, ford or plain land). The generated world (`WorldGen`)
/// and every fixed map (Europe today, the map assets later) are one.
///
/// A source says only what it knows: the [frame] of a fixed map, its real [relief]. The engine
/// (`TileMap`) asks for these capabilities instead of testing which kind of world it holds.
abstract class WorldSource {
  const WorldSource();

  /// The `WorldKind` of the tile ([x], [y]).
  int kindAt(int x, int y);

  /// The extent of the world, or null when it has none (the generated world).
  WorldFrame? get frame => null;

  /// The real mountains of the world, or null when it has none.
  ReliefLayer? get relief => null;

  /// The index of the country of the tile in the interim Europe table (`europeNations`), or -1.
  /// Interim: it goes when the countries come from a region layer (concept D-30, PR 5).
  int nationIndexAt(int x, int y) => -1;
}
