import '../world/map_not_loaded_error.dart';
import '../world/world_source.dart';
import 'europe/europe_world.dart';

/// The one plain way from a map id to its world: the table of the built-in maps (today only the
/// interim Dart data of Europe). The engine asks here when it builds a map from an id, so the world
/// layer never imports a map and nothing has to be registered before the first map is made.
abstract final class Maps {
  /// The id of the map of Europe.
  static const String europe = 'europe';

  static final Map<String, WorldSource> _builtIn = {europe: EuropeWorld.instance};

  /// Whether [mapId] names a built-in map.
  static bool isBuiltIn(String mapId) => _builtIn.containsKey(mapId);

  /// The world of the map [mapId]. Throws [MapNotLoadedError] for an id that is not built in.
  static WorldSource worldOf(String mapId) => _builtIn[mapId] ?? (throw MapNotLoadedError(mapId));
}
