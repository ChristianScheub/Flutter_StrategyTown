import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/resource/resource.dart';
import 'action_result.dart';
import 'rule_helpers.dart';

/// Trading at a market: every two units given buy one unit of another resource.
class TradeRules {
  TradeRules._();

  static const int rate = 2;

  static ActionResult exchange(GameState state, String playerId, String marketId,
      ResourceType from, ResourceType to, int amount) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, marketId);
    if (building == null) return ActionResult.fail(state, err!);
    if (building.type != BuildingType.market) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    if (from == to || amount < rate) return ActionResult.fail(state, ActionError.notEnoughResources);
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnough(from, amount)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }
    final gained = amount ~/ rate;
    final next = resources.subtract(from, gained * rate).add(to, gained);
    return ActionResult.ok(state.updatePlayerResources(playerId, next));
  }
}
