import 'ai_difficulty.dart';

/// Level and play style of one computer player, by name. The engine knows settings, only the computer players know
/// the dials behind them.
final class AiSetting {
  const AiSetting(this.level, {this.style});

  final AiDifficulty level;

  /// The name of the doctrine it keeps all game, or null to let it choose.
  final String? style;

  /// The level [levelName], with the fixed play style [style] (a doctrine name) when the level plays doctrines.
  /// Null when the level does not resolve: an unknown name, or a level that is not built yet.
  static AiSetting? resolve(String? levelName, {String? style}) {
    final level = AiDifficulty.byName(levelName ?? '');
    if (level == null || !level.available) return null;
    return AiSetting(level, style: level.allowsPlaystyle ? style : null);
  }

  @override
  bool operator ==(Object other) => other is AiSetting && other.level == level && other.style == style;

  @override
  int get hashCode => Object.hash(level, style);

  @override
  String toString() => 'AiSetting(${level.name}, style: $style)';
}
