import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/resource/resource.dart';
import '../../rules/trade_rules.dart';
import '../agent_session.dart';
import 'ai_view.dart';

/// Trading at the market (improved logic). The economy of a grown empire
/// makes far more food than it can use (stocks of a hundred thousand and
/// more), while iron limits the soldiers it can train and stone and wood the
/// towers, walls and upgrades. At the market every two units of a resource buy
/// one of another, so what lies idle is turned into what is short.
class TradeModule {
  final AgentSession s;

  final Map<ResourceType, int> reserve;
  TradeModule(this.s, {this.reserve = const {}});

  static const _traded = [ResourceType.food, ResourceType.wood, ResourceType.stone, ResourceType.iron];

  /// The stock the AI wants of each resource for a few rounds of spending.
  static int target(ResourceType t, int cities) => switch (t) {
        ResourceType.food => 2000 + 200 * cities,
        ResourceType.iron => 800 + 150 * cities,
        _ => 800 + 100 * cities,
      };

  void run() {
    final v = AiView(s.state, s.playerId);
    final market = v.myBuildings.where((b) => b.type == BuildingType.market).firstOrNull;
    if (market == null) return;
    final cities = v.myCities.length;
    int have(ResourceType t) => AiView(s.state, s.playerId).amount(t);
    // Whatever lies beyond twice its wanted stock may be sold, to whatever
    // lies furthest below its own; the biggest gaps first.
    for (var round = 0; round < 6; round++) {
      ResourceType? seller, buyer;
      var surplus = 0, deficit = 0;
      for (final t in _traded) {
        final want = target(t, cities);
        final over = have(t) - (reserve[t] ?? 0) - 2 * want;
        if (over > surplus) {
          surplus = over;
          seller = t;
        }
        // Surplus can close a chapter shortfall even when ordinary stocks
        // are comfortable. Never offer the reserved amount for sale.
        final under = want + (reserve[t] ?? 0) - have(t);
        if (under > deficit) {
          deficit = under;
          buyer = t;
        }
      }
      if (seller == null || buyer == null || seller == buyer) break;
      final amount = (surplus < deficit * TradeRules.rate ? surplus : deficit * TradeRules.rate) ~/ 2 * 2;
      if (amount < TradeRules.rate) break;
      if (!s.issue(Exchange(s.playerId, market.id, seller, buyer, amount)).ok) break;
    }
    // Food far beyond any use becomes iron, the scarce part of every soldier.
    final food = have(ResourceType.food);
    final foodWant = target(ResourceType.food, cities);
    if (food > 4 * foodWant && have(ResourceType.iron) < 6 * target(ResourceType.iron, cities)) {
      final amount = (food - 4 * foodWant) ~/ 2 * 2;
      if (amount >= TradeRules.rate) {
        s.issue(Exchange(s.playerId, market.id, ResourceType.food, ResourceType.iron, amount));
      }
    }
  }
}
