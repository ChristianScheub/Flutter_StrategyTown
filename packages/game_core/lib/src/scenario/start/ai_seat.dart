import '../../agents/rule_based/ai_difficulty.dart';
import '../../agents/rule_based/ai_profile.dart';
import '../../models/game/game_state.dart';

/// The profile of one computer seat: the one place that turns a level name and a play style into an [AiProfile]
/// (before this there were six copies of the rule).
abstract final class AiSeat {
  /// Whether the level [levelName] plays doctrines, so that a fixed play style means anything on it (the
  /// adaptive network and the levels that are not built do not).
  static bool allowsPlaystyle(String levelName) {
    final level = AiDifficulty.byName(levelName);
    return level != null && level.allowsPlaystyle;
  }

  /// The profile of the level [levelName], with the fixed play style [style] (a doctrine name) when the level
  /// plays doctrines. Null when the level does not resolve: an unknown name, or a level that is not built yet;
  /// the seat then keeps the default profile of the game and has no level in the state.
  static AiProfile? resolve(String? levelName, {String? style}) {
    final level = AiDifficulty.byName(levelName ?? '');
    if (level == null || !level.available) return null;
    return style != null && level.allowsPlaystyle ? level.profile.copyWith(fixedDoctrine: style) : level.profile;
  }

  /// The profile table of a game as its state records it: every computer player that has a level in `aiLevels` gets
  /// the profile of that level, with its saved play style (`aiStyles`). Used when a game is loaded.
  static Map<String, AiProfile> tableOf(GameState state) {
    final table = <String, AiProfile>{};
    for (final e in state.aiLevels.entries) {
      final profile = resolve(e.value, style: state.aiStyles[e.key]);
      if (profile != null) table[e.key] = profile;
    }
    return table;
  }

  /// [state] with the levels and play styles of [profiles] recorded in it (`aiLevels`, `aiStyles`), in the order of the
  /// table: what the notifier does when it sets the profile of one player. (A start builds the state first and hands the
  /// profiles to `adoptGame` together with it; the two must say the same.)
  static GameState recordIn(GameState state, Map<String, AiProfile> profiles) {
    final levels = {...state.aiLevels};
    final styles = {...state.aiStyles};
    for (final e in profiles.entries) {
      levels[e.key] = AiDifficulty.of(e.value).name;
      final doctrine = e.value.fixedDoctrine;
      doctrine == null ? styles.remove(e.key) : styles[e.key] = doctrine;
    }
    return state.copyWith(aiLevels: levels, aiStyles: styles);
  }
}
