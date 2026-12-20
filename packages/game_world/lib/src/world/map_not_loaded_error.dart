/// A map was asked for that is neither built in nor loaded: a programming error (a save or a
/// scenario was used before `ensureLoaded`), never a reason to fall back to another world.
class MapNotLoadedError extends Error {
  MapNotLoadedError(this.mapId);

  /// The id of the map that is not there.
  final String mapId;

  @override
  String toString() => 'MapNotLoadedError: the map "$mapId" is not built in and has not been loaded';
}
