import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/resource/resource.dart';
import 'action_result.dart';
import 'city_area.dart';
import 'rule_helpers.dart';

/// Trading at a market: every two units given buy one unit of another resource.
class TradeRules {
  TradeRules._();

  static const int rate = 2;

  /// A market next to housing or a harbour gives one more for every ten
  /// bought, for each such neighbour (two at most).
  static int neighbourBonus(GameState state, String playerId, Building market, int gained) =>
      (gained ~/ 10) * neighboursOf(state, playerId, market);

  /// How many of housing and harbour stand right next to [market] (0 to 2).
  static int neighboursOf(GameState state, String playerId, Building market) =>
      (CityArea.hasNeighbour(state, playerId, market.position, BuildingType.housing) ? 1 : 0) +
      (CityArea.hasNeighbour(state, playerId, market.position, BuildingType.harbour) ? 1 : 0);

  /// Whether the store of [to] can take what trading [amount] brings at
  /// [market] (see [Resource.maxAmount]).
  static bool hasRoom(GameState state, Building market, ResourceType to, int amount) {
    final owner = market.ownerID;
    final gained = amount ~/ rate;
    return state.getPlayerResources(owner).getAmount(to) +
            gained +
            neighbourBonus(state, owner, market, gained) <=
        Resource.maxAmount;
  }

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
    // A trade into a full store would take the price and give nothing.
    if (!hasRoom(state, building, to, amount)) {
      return ActionResult.fail(state, ActionError.storeFull);
    }
    final gained = amount ~/ rate;
    final next = resources.subtract(from, gained * rate).add(to, gained + neighbourBonus(state, playerId, building, gained));
    return ActionResult.ok(state.updatePlayerResources(playerId, next));
  }
}
