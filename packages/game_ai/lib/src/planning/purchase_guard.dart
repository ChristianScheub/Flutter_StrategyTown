import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';
import '../perception/ai_view.dart';
import 'ai_plan.dart';

/// What a turn holds back. All training, construction and building upgrades pass through the session, including the
/// modules which normally decide using only a food floor.
abstract final class PurchaseGuard {
  /// Optional benchmark observer. Called once per player turn when the reserve alone blocks an otherwise affordable
  /// training request.
  static void Function(int turn, String player)? onTrainingReserved;

  /// Sets the guard of [session] for the turn of [plan], if anything is to be held back: the price of a new capital and
  /// of the research that wins. [view] is the game as the player sees it at the moment of a purchase.
  static void protect(PlayerSession session, AiPlan plan, AiProfile effective, AiView Function() view) {
    final capitalReserve = CapitalRules.reserve(session.state, session.playerId);
    if (capitalReserve.isEmpty && AiPlan.agiReserve(view(), effective).isEmpty) return;
    var reported = false;
    session.allowsPurchase = (command, against) {
      final state = session.state;
      final me = session.playerId;
      Map<ResourceType, int> cost;
      var hires = false;
      if (command is TrainUnit) {
        final at = RuleLookup.placeOfBuilding(state.buildings, command.buildingId);
        final b = at < 0 ? null : state.buildings[at];
        if (b is! UnitTrainer) return true;
        cost = ResearchRules.trainingCost(state, me, b as UnitTrainer, command.unitType);
        hires = b is CityCenter && CityCenter.hired.contains(command.unitType);
      } else if (command is UpgradeBuilding) {
        final at = RuleLookup.placeOfBuilding(state.buildings, command.buildingId);
        final b = at < 0 ? null : state.buildings[at];
        if (b == null) return true;
        cost = ResearchRules.upgradeCost(state, me, b);
      } else if (command is BuildWithUnit) {
        cost = ResearchRules.buildCost(state, me, command.buildingType);
      } else if (command is BuildAt) {
        cost = ResearchRules.buildCost(state, me, command.buildingType);
      } else if (command is BuildOnWater) {
        cost = ResearchRules.buildCost(state, me, command.buildingType);
      } else {
        return true;
      }
      final seen = view();
      // The price of a new capital is held back while it can be saved up in time.
      final keepsCapital = capitalReserve.entries
          .every((e) => (cost[e.key] ?? 0) == 0 || seen.amount(e.key) - (cost[e.key] ?? 0) >= e.value);
      final allowed = keepsCapital && (hires ? plan.canHire(seen, cost) : plan.canSpend(seen, cost, against: against));
      if (!allowed && command is TrainUnit && !reported && onTrainingReserved != null &&
          !plan.savingForBarracks && seen.canAfford(cost)) {
        reported = true;
        onTrainingReserved!(state.turn, me);
      }
      return allowed;
    };
  }
}
