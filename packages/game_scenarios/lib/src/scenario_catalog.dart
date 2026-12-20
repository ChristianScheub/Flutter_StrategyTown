import 'package:game_core/game_core.dart';

import 'europe_2020/europe_2020.dart';
import 'europe_medieval/europe_medieval.dart';

/// The scenarios of the game, in the order of the menu: the one composition root that imports every scenario file (a new
/// scenario is its file and one line here). The free game is not in it.
abstract final class ScenarioCatalog {
  static final List<Scenario> all = [europe2020, europeMedieval];

  /// The scenario with this id, or null.
  static Scenario? byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }
}
