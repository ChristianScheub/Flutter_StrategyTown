// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';

/// What the start flow shows for a play style (a doctrine of the computer players).
/// The names are for the player; the game keeps the doctrine names.
class PlayStyle {
  /// The doctrine name the game uses (`Doctrine.name`), or null: the opponent chooses
  /// its style by itself as the game goes.
  final String? doctrine;
  final IconData icon;

  /// How much it leans on attack, defence and growth (1 to 5); null: it adapts.
  final (int, int, int)? traits;

  const PlayStyle(this.doctrine, this.icon, this.traits);

  bool get adapts => doctrine == null;

  String get _texts => 'playStyle:${doctrine ?? 'strategist'}';
  String nameIn(BuildContext context) => context.t('$_texts.name');
  String lineIn(BuildContext context) => context.t('$_texts.line');

  static const strategist = PlayStyle(null, Icons.explore_outlined, null);

  /// All styles in the order they are offered.
  static const all = <PlayStyle>[
    strategist,
    PlayStyle('rusher', Icons.gavel, (5, 2, 2)),
    PlayStyle('turtle', Icons.fort, (1, 5, 2)),
    PlayStyle('boomer', Icons.home_work_outlined, (1, 3, 5)),
    PlayStyle('skyAndSea', Icons.anchor, (2, 3, 3)),
    PlayStyle('raider', Icons.bolt, (5, 1, 2)),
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
  /// resources; Very hard also sees one tile farther).
  final bool bonusStart;

  /// The level plays differently rather than harder (the Adaptive AI).
  final bool different;

  const LevelInfo(this.level, this.challenge, this.bonusStart, {this.different = false});

  /// One line for the player.
  String blurbIn(BuildContext context) => context.t('difficulty:${level.name}.blurb');

  /// The levels as they are offered, easiest first.
  static const ladder = <LevelInfo>[
    LevelInfo(AiDifficulty.veryEasy, 1, false),
    LevelInfo(AiDifficulty.easy, 2, false),
    LevelInfo(AiDifficulty.medium, 3, true),
    LevelInfo(AiDifficulty.hardRules, 4, false),
    LevelInfo(AiDifficulty.mediumEnhanced, 5, true),
    LevelInfo(AiDifficulty.hard, 4, false, different: true),
  ];

  static LevelInfo of(String name) => ladder.firstWhere((i) => i.level.name == name, orElse: () => ladder[1]);

  /// The levels a player can pick right now.
  static List<LevelInfo> get available => [for (final i in ladder) if (i.level.available) i];
}
