// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// The difficulty a computer player plays on, for the diplomacy views.
class AiLevelLabel {
  AiLevelLabel._();

  /// The level of [playerId], or null for a human player. Taken from the
  /// game (saved with it); the controller's level when the game has none.
  static AiDifficulty? of(WidgetRef ref, GameState state, String playerId) {
    if (state.playerManager.isHumanPlayer(playerId)) return null;
    final name = state.aiLevels[playerId] ?? ref.read(gameControllerProvider).aiDifficultyOf(playerId);
    return AiDifficulty.byName(name);
  }

  /// The level as the name of a player kind: "Hard AI", "Medium AI", and
  /// "Adaptive AI" (whose label says it already) as it is.
  static String kind(AiDifficulty level) => level.label.endsWith('AI') ? level.label : '${level.label} AI';

  /// A small chip "AI: Medium" ("Adaptive AI" as it is) with the level's description as tooltip, or
  /// nothing for a human player.
  static Widget? chip(WidgetRef ref, GameState state, String playerId,
      {Color background = const Color(0xFFE0E0E0), Color foreground = Colors.black87}) {
    final level = of(ref, state, playerId);
    if (level == null) return null;
    return Tooltip(
      key: ValueKey('ai-level-$playerId'),
      message: level.description,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
        child: Text(level.label.endsWith('AI') ? level.label : 'AI: ${level.label}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: foreground, fontSize: 12, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
