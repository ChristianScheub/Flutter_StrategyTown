import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/agent_session.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/strike_module.dart';
import 'package:test/test.dart';

import 'missile_strike_test.dart' show at, silo, unit, world;

/// The strike module stops early without a silo or a missile, and a view keeps what it picked for its opponents.
void main() {
  setUp(() => GameRng.seed(8));

  void strike(AgentSession session) {
    final profile = AiProfile.balanced.copyWith(arsenal: ArsenalSkill.advanced);
    StrikeModule(session, AiPlan.decide(AiView(session.state, 'a'), AiMemory(), profile)).run();
  }

  GameState armed(List<Unit> units, List<Building> buildings) {
    var state = world(units, buildings).copyWith(research: {
      'a': PlayerResearch(completed: {'liquid_rockets', 'rocketry'}),
    });
    return state.updatePlayerResources(
        'a', state.getPlayerResources('a').add(ResourceType.food, 5000).add(ResourceType.iron, 5000));
  }

  test('a silo without a missile still trains one', () {
    final session = AgentSession(armed([unit(UnitType.tank, 'b', 6)], [silo('a', 0)]), 'a');
    strike(session);
    expect(session.state.units.where((u) => u.ownerID == 'a' && u.spec.expendable), isNotEmpty);
  });

  test('a missile on its silo is still fired; without a silo the rules fire none', () {
    for (final standing in [true, false]) {
      final missile = unit(UnitType.cruiseMissile, 'a', 0);
      final session = AgentSession(
          armed([missile, unit(UnitType.tank, 'b', 6)], [if (standing) silo('a', 0)]), 'a');
      strike(session);
      expect(session.state.units.any((u) => u.id == missile.id), !standing);
    }
  });

  test('planning and wars-only views of one state keep their own picks', () {
    final state = world([], [
      CityCenter.create(at(0), ownerID: 'a'),
      CityCenter.create(at(20), ownerID: 'b'),
    ]).copyWith(diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.peace));
    for (var i = 0; i < 2; i++) {
      expect(AiView(state, 'a', planning: true).enemyCities.map((c) => c.ownerID), ['b']);
      expect(AiView(state, 'a').enemyCities, isEmpty);
    }
  });
}
