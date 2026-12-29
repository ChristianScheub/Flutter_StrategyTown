import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// What may be played without having bought the full version. The one place that says so: screens ask here.
///
/// Free are the first two chapters of the campaign and the free game on the [smallWorldName] against one rival.
/// Scenarios, the player's own maps and every other world need the full version. A saved game is never touched; one
/// that needs the full version just does not open without it.
final class Access {
  const Access({required this.full});

  /// Whether everything is open: bought, or a build that sells nothing.
  final bool full;

  static const Set<String> freeChapters = {'foundations', 'alexander'};
  static const int freeRivals = 1;

  /// The side of the small world, and the name its map carries into the saved game.
  static const int smallWorldSide = 48;
  static const String smallWorldName = 'Small world';

  bool get scenarios => full;
  bool get ownMaps => full;

  /// A chapter of the campaign, by its id.
  bool chapter(String id) => full || freeChapters.contains(id);

  /// A mission of the campaign, by its id (the one it has now or had before).
  bool mission(String id) {
    if (full) return true;
    final now = Campaign.formerIds[id] ?? id;
    return Campaign.chapters.any((c) => freeChapters.contains(c.id) && c.missions.any((m) => m.id == now));
  }

  /// A free game: [drawn] is the map it is played on (null: the endless random world).
  bool freeGame(GameSetup setup, DrawnMap? drawn, {bool endless = false}) =>
      full || (_isSmallWorld(drawn) && !endless && setup.opponents <= freeRivals);

  /// A game as it was saved. A small world has two start places, so it never held more than one rival.
  bool savedGame(GameState state) {
    if (full) return true;
    final scenario = state.scenario;
    if (scenario != null && scenario.id != Scenario.free.id) return mission(scenario.id);
    return _isSmallWorld(state.map.drawn) && !(state.map.mapId?.endsWith(':endless') ?? false);
  }

  static bool _isSmallWorld(DrawnMap? map) =>
      map != null &&
      map.name == smallWorldName &&
      map.width <= smallWorldSide &&
      map.height <= smallWorldSide &&
      map.starts.length <= freeRivals + 1;
}
