import 'package:game_core/ai_support.dart';

import '../session/ai_directive.dart';

/// Says what a computer player is told this turn: a side its mission directs gets the mission's orders and its brief,
/// every other side plays freely.
abstract final class DirectiveReader {
  static AiDirective of(GameState state, String playerId) {
    final scenario = state.scenario;
    if (scenario?.seats[playerId] != SeatRole.directed) return AiDirective.free;
    final brief = ObjectiveLibrary.of(scenario!.id).briefs[scenario.factionOf[playerId]]!;
    return AiDirective(
      economy: brief.economy,
      // A side of a mission founds no cities, and its alliances are the mission's.
      expansion: false,
      diplomacy: DiplomacyRules.negotiates(state, playerId),
      fieldArmy: true,
      orders: OrderRules.of(state, playerId),
      otherwise: OrderRules.otherwiseOf(state, playerId),
    );
  }
}
