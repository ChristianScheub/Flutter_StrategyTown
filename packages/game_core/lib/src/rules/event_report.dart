import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import 'event_rules.dart';
import 'terrain_events.dart';

/// What a player can know about the events to come, worked out once a round: the weather report and the land an
/// announced flood will cover. The computer players and the autopilot of the workers read it.
abstract final class EventReport {
  static final Map<String, (int, List<EventForecast>)> _reports = {};

  /// The weather report of [player] this round (worked out once a round).
  static List<EventForecast> of(GameState state, String player) {
    final kept = _reports[player];
    final key = state.turn ^ (state.map.seed << 12);
    if (kept != null && kept.$1 == key) return kept.$2;
    final r = EventRules.upcoming(state, player);
    _reports[player] = (key, r);
    return r;
  }

  static final Map<String, (int, Set<int>)> _flood = {};

  /// Tiles an announced flood of [player] will cover (or covers now).
  static Set<int> floodLand(GameState state, String player) {
    final kept = _flood[player];
    final key = state.turn ^ (state.map.seed << 12) ^ (state.buildings.length << 40);
    if (kept != null && kept.$1 == key) return kept.$2;
    final out = <int>{};
    for (final f in of(state, player)) {
      if (f.kind != EventKind.flood || !f.affected || (f.certain && !f.happens)) continue;
      for (final (p, _) in TerrainEvents.planFor(state, player, f.start).tiles) {
        out.add(TerrainEvents.key(p.x, p.y));
      }
    }
    for (final c in state.events.terrain) {
      if (c.kind == TerrainKind.flood) out.add(TerrainEvents.key(c.x, c.y));
    }
    _flood[player] = (key, out);
    return out;
  }

  /// Whether a building of [player] at [p] would stand in the water soon. Never without events.
  static bool floodSite(GameState state, String player, Position p) =>
      state.eventFrequency.isOn && floodLand(state, player).contains(TerrainEvents.key(p.x, p.y));
}
