/// A map or a region layer was asked for that is neither built in nor loaded: a programming error (a save or a
/// scenario was used before `ensureLoaded`), never a reason to fall back to another world.
class MapNotLoadedError extends Error {
  MapNotLoadedError(this.id, {this.what = 'map'});

  /// The id that is not there.
  final String id;

  /// What was asked for: `map` or `region layer`.
  final String what;

  @override
  String toString() => 'MapNotLoadedError: the $what "$id" is not built in and has not been loaded';
}
