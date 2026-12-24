import '../models/buildings/building.dart';
import '../models/game/deal.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/game/text_ref.dart';
import '../models/research/technology.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'diplomacy_rules.dart';
import 'rule_helpers.dart';
import 'tech_trade_rules.dart';
import 'territory.dart';

abstract final class EspionageRules {
  static const reach = 3;

  /// The territory owner determines the victim even where two cities overlap.
  static String? targetOf(GameState state, Unit spy) {
    if (spy.type != UnitType.spy || state.isEmbarked(spy.id)) return null;
    final at = spy.position;
    final target = Territory.of(state).ownerIdAt(at.x, at.y);
    if (target == null || target == spy.ownerID ||
        state.diplomacy.status(spy.ownerID, target) == DiplomaticStatus.alliance) {
      return null;
    }
    for (final b in state.buildings) {
      if (b.ownerID == target && b.type == BuildingType.cityCenter && b.position.manhattanDistance(at) <= reach) return target;
    }
    return null;
  }

  /// The thief requests the technology. The other party gives it.
  static String? problem(GameState state, String actor, String target, String techId) =>
      _problem(state, actor, target, techId)?.$1;

  /// [problem] as a key and values, for other languages; null when there is none.
  static TextRef? problemRef(GameState state, String actor, String target, String techId) =>
      _problem(state, actor, target, techId)?.$2;

  static (String, TextRef?)? _problem(GameState state, String actor, String target, String techId) {
    final trade = TechTradeRules.problem(state, actor, target, DealTerms(techGet: techId));
    if (trade != null) return (trade.reason, trade.reasonRef);
    final tech = TechTree.standard.byId(techId)!;
    final known = state.researchOf(actor).completed;
    for (final id in tech.requires) {
      if (!known.contains(id)) {
        return ('Requires ${TechTree.standard.byId(id)!.name}', TextRef('tradeReason:requires', {'techId': id}));
      }
    }
    return null;
  }

  static ActionResult steal(GameState state, String actor, String spyId, String techId) {
    final (spy, error) = RuleLookup.ownedUnit(state, actor, spyId);
    if (spy == null) return ActionResult.fail(state, error!);
    if (spy.type != UnitType.spy) return ActionResult.fail(state, ActionError.wrongUnitType);
    if (!spy.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    final target = targetOf(state, spy);
    if (target == null) return ActionResult.fail(state, ActionError.outOfRange);
    if (problem(state, actor, target, techId) != null) return ActionResult.fail(state, ActionError.techTradeInvalid);
    var next = TechTradeRules.apply(state, actor, target, DealTerms(techGet: techId));
    if (state.researchOf(target).completed.contains('counter_intelligence')) {
      next = DiplomacyRules.recordCovertIntrusion(next, actor, target, kind: IncidentKind.espionage);
    }
    return ActionResult.ok(next.copyWith(units: next.units.where((u) => u.id != spyId).toList()));
  }
}
