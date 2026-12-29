import 'ai_difficulty.dart';

/// Level and play style of one computer player, by name. The engine knows settings, only the computer players know
/// the dials behind them.
final class AiSetting {
  const AiSetting(this.level, {this.style});

  final AiDifficulty level;

  /// The name of the doctrine it keeps all game, or null to let it choose.
  final String? style;

  @override
  bool operator ==(Object other) => other is AiSetting && other.level == level && other.style == style;

  @override
  int get hashCode => Object.hash(level, style);

  @override
  String toString() => 'AiSetting(${level.name}, style: $style)';
}
