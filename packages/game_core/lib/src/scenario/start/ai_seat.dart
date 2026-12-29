import '../../models/ai/ai_difficulty.dart';
import '../../models/ai/ai_setting.dart';
import '../../models/game/game_state.dart';

/// The setting of one computer seat: the one place that turns a level name and a play style into an [AiSetting]
/// (before this there were six copies of the rule).
abstract final class AiSeat {
  /// Whether the level [levelName] plays doctrines, so that a fixed play style means anything on it (the
  /// adaptive network and the levels that are not built do not).
  static bool allowsPlaystyle(String levelName) {
    final level = AiDifficulty.byName(levelName);
    return level != null && level.allowsPlaystyle;
  }

  /// The level [levelName], with the fixed play style [style] (a doctrine name) when the level plays doctrines.
  /// Null when the level does not resolve: an unknown name, or a level that is not built yet; the seat then keeps the
  /// default setting of the game and has no level in the state.
  static AiSetting? resolve(String? levelName, {String? style}) {
    final level = AiDifficulty.byName(levelName ?? '');
    if (level == null || !level.available) return null;
    return AiSetting(level, style: level.allowsPlaystyle ? style : null);
  }

  /// The settings of a game as its state records them: every computer player that has a level in `aiLevels`, with
  /// its saved play style (`aiStyles`). Used when a game enters the notifier.
  static Map<String, AiSetting> tableOf(GameState state) {
    final table = <String, AiSetting>{};
    for (final e in state.aiLevels.entries) {
      final setting = resolve(e.value, style: state.aiStyles[e.key]);
      if (setting != null) table[e.key] = setting;
    }
    return table;
  }

  /// [state] with [settings] recorded in it (`aiLevels`, `aiStyles`), in the order of the table.
  static GameState recordIn(GameState state, Map<String, AiSetting> settings) {
    final levels = {...state.aiLevels};
    final styles = {...state.aiStyles};
    for (final e in settings.entries) {
      levels[e.key] = e.value.level.name;
      final style = e.value.style;
      style == null ? styles.remove(e.key) : styles[e.key] = style;
    }
    return state.copyWith(aiLevels: levels, aiStyles: styles);
  }
}
