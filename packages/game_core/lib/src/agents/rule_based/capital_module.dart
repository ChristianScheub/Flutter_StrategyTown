import '../../commands/game_command.dart';
import '../../models/buildings/city_center.dart';
import '../../models/game/capital_claim.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/resource/resource.dart';
import '../../models/resource/resources_collection.dart';
import '../../rules/build_rules.dart';
import '../../rules/capital_rules.dart';
import '../agent_session.dart';

/// What a computer player does about its captured capital (see
/// [CapitalRules]): it names another city its capital as soon as it can pay,
/// and holds the price back while its income brings it in time. Taking the old
/// one back is the business of the plan and the diplomacy.
class CapitalModule {
  final AgentSession session;

  CapitalModule(this.session);

  /// Names a new capital, if one is wanted and can be paid for.
  void run() {
    final state = session.state;
    final me = session.playerId;
    if (CapitalRules.claimOf(state, me) == null) return;
    final city = bestCity(state, me);
    if (city == null) return;
    if (BuildRules.moveCapitalError(state, me, city.id) != null) return;
    session.issue(MoveCapital(me, city.id));
  }

  /// The city of [playerId] that makes the safest capital: far from the
  /// fighters of others (an ally's guard it), and a big one. The old capital of
  /// somebody else cannot be named while its countdown runs.
  static CityCenter? bestCity(GameState state, String playerId) {
    final foes = [
      for (final u in state.units)
        if (u.ownerID != playerId && u.isCombatUnit && state.diplomacy.status(playerId, u.ownerID) != DiplomaticStatus.alliance)
          u.position,
    ];
    CityCenter? best;
    var bestScore = 0;
    for (final b in state.buildings) {
      if (b is! CityCenter || b.ownerID != playerId || CapitalRules.claimOnCity(state, b.id) != null) continue;
      var near = 40;
      for (final p in foes) {
        final d = p.manhattanDistance(b.position);
        if (d < near) near = d;
      }
      final score = near * 2 + b.level * 3;
      if (best == null || score > bestScore) {
        best = b;
        bestScore = score;
      }
    }
    return best;
  }

  /// What [playerId] holds back for a new capital: the price, while the
  /// countdown runs against it, it cannot pay yet and its income brings the
  /// rest in time. Else nothing (the stores go into the fight for the old one).
  static Map<ResourceType, int> reserve(GameState state, String playerId) {
    final CapitalClaim? claim = CapitalRules.claimOf(state, playerId);
    if (claim == null) return const {};
    final price = CapitalRules.moveCost(state, playerId);
    final stores = state.getPlayerResources(playerId);
    if (stores.hasEnoughMultiple(price)) return price;
    final income = state.collectResourcesForPlayer(playerId, ResourcesCollection.empty());
    final rounds = CapitalRules.roundsLeft(state, claim) - 1;
    final reachable = price.entries.every((e) => stores.getAmount(e.key) + income.getAmount(e.key) * rounds >= e.value);
    return reachable ? price : const {};
  }
}
