import 'package:game_core/ai_support.dart';

import 'central_players.dart';

/// The central computer player, the one that plays every side.
abstract final class CentralAi {
  /// Fills the port of the engine. One line at the start of every program in which a computer player moves, like
  /// `Campaign.install` for the missions.
  static void install() => ComputerPlayers.install(CentralPlayers.new);
}
