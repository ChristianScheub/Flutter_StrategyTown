import 'package:game_core/game_core.dart';

import 'europe_2020/europe_2020.dart';

/// The scenarios of the game, in the order of the menu: the one composition root that imports every scenario file (a new
/// scenario is its file and one line here). The free game is not in it.
abstract final class ScenarioCatalog {
  static final List<Scenario> all = [europe2020];

  /// The scenario with this id, or null.
  static Scenario? byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// The scenario a `GameSetup` of today asks for: its `scenario` field names the MAP of the scenario (the older way,
  /// removed when the set-up drops that field, PR 4 and PR 7); null for a free game or a map without a scenario.
  static Scenario? forSetup(GameSetup setup) {
    final map = setup.scenario;
    if (map == null) return null;
    for (final s in all) {
      final start = s.start;
      if (start is SiteStart && start.mapId == map) return s;
    }
    return null;
  }
}
