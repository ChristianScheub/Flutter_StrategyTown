// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// What the start flow shows for a play style (a doctrine of the computer players).
/// The names are for the player; the game keeps the doctrine names.
class PlayStyle {
  /// The doctrine name the game uses (`Doctrine.name`), or null: the opponent chooses
  /// its style by itself as the game goes.
  final String? doctrine;
  final String label;
  final String line;
  final IconData icon;

  /// How much it leans on attack, defence and growth (1 to 5); null: it adapts.
  final (int, int, int)? traits;

  const PlayStyle(this.doctrine, this.label, this.line, this.icon, this.traits);

  bool get adapts => doctrine == null;

  static const strategist = PlayStyle(null, 'Strategist', 'Reads the game and changes its style.', Icons.explore_outlined, null);

  /// All styles in the order they are offered.
  static const all = <PlayStyle>[
    strategist,
    PlayStyle('rusher', 'Warlord', 'Hits the nearest rival early and hard.', Icons.gavel, (5, 2, 2)),
    PlayStyle('turtle', 'Bastion', 'Towers, walls and pacts. Hard to dislodge.', Icons.fort, (1, 5, 2)),
    PlayStyle('boomer', 'Pioneer', 'Many cities first, the army later. Weak against early attacks.', Icons.home_work_outlined, (1, 3, 5)),
    PlayStyle('skyAndSea', 'Admiral', 'Researches ships and aircraft, then uses them.', Icons.anchor, (2, 3, 3)),
    PlayStyle('raider', 'Raider', 'Raids the weakest rival, however far away.', Icons.bolt, (5, 1, 2)),
  ];

  static PlayStyle of(String? doctrine) => all.firstWhere((s) => s.doctrine == doctrine, orElse: () => strategist);
}

/// What the start flow shows for a difficulty level.
class LevelInfo {
  final AiDifficulty level;

  /// Relative challenge from 1 to 6, in the order the levels are offered. The order is a
  /// proposal until a tournament between the levels confirms it.
  final int challenge;

  /// Whether the level starts with a head start (a second settler, double start
  /// resources, one tile more sight).
  final bool bonusStart;

  /// The level plays differently rather than harder (the Adaptive AI).
  final bool different;

  /// One line for the player.
  final String blurb;

  const LevelInfo(this.level, this.challenge, this.bonusStart, this.blurb, {this.different = false});

  /// The levels as they are offered, easiest first.
  static const ladder = <LevelInfo>[
    LevelInfo(AiDifficulty.veryEasy, 1, false, 'No research. Good for learning the controls.'),
    LevelInfo(AiDifficulty.easy, 2, false, 'Builds a library and universities, researches and uses what it learns.'),
    LevelInfo(AiDifficulty.medium, 3, true, 'Easy plus doctrines and smarter diplomacy, with the bonus start.'),
    LevelInfo(AiDifficulty.hardRules, 4, false, 'Fights only where it is stronger, fortifies, settles all the land it can.'),
    LevelInfo(AiDifficulty.mediumEnhanced, 5, true, 'The Hard logic plus the bonus start. Very hard to beat.'),
    LevelInfo(AiDifficulty.hard, 4, false, 'A trained network adapts its playstyle as the game goes. Plays differently from Hard; no bonus start.',
        different: true),
  ];

  static LevelInfo of(String name) => ladder.firstWhere((i) => i.level.name == name, orElse: () => ladder[1]);

  /// The levels a player can pick right now.
  static List<LevelInfo> get available => [for (final i in ladder) if (i.level.available) i];
}
