import 'dart:convert';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'overseas_layout.dart';

/// Builds a save for trying the hunt over the water by hand: you
/// (`human_player_1`) and one computer player at the start of a game on the
/// huge start circle, one of you on an island ringed by water (see
/// overseasLayout). Prints the save (the format the app loads) to stdout.
///
///   dart run tool/overseas_save.dart [--seed 7] [--island ai|human] [--layout ring|damring]
///       [--water 20] [--level mediumEnhanced] [--fog] > tool/overseas_demo.json
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  CentralPlayers.verbose = false;
  GameRng.seed(int.parse(opt('seed', '7')));
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame(
        setup: GameSetup(
          levels: [opt('level', 'mediumEnhanced')],
          distance: StartDistance.huge,
          fogOfWar: args.contains('--fog'),
        ),
      );
  final notifier = c.read(gameStateProvider.notifier);
  final islander = opt('island', 'ai') == 'human' ? 'human_player_1' : 'ai_player_1';
  notifier.updateState(overseasLayout(c.read(gameStateProvider), opt('layout', 'ring'), islander,
      water: int.parse(opt('water', '20'))));
  // ignore: avoid_print
  print(jsonEncode(c.read(gameStateProvider).toJson()));
}
