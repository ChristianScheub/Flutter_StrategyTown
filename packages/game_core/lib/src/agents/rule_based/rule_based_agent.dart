import '../../models/buildings/building.dart';
import '../../models/resource/resource.dart';
import '../agent_session.dart';
import '../player_agent.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'economy_module.dart';
import 'expansion_module.dart';
import 'military_module.dart';
import 'training_module.dart';

/// The built-in AI. It plays by the same rules and commands as a human.
///
/// Each turn it picks a phase from the game state (found the first city, grow
/// the economy, expand to new land, arm up, defend, attack), then runs its
/// modules in a fixed order: training first (new units can act right away),
/// then settlers, workers and the military.
class RuleBasedAgent implements PlayerAgent {
  final AiMemory _memory = AiMemory();

  /// The phase chosen in the most recent turn (for logging and debugging).
  AiPhase lastPhase = AiPhase.found;

  @override
  void playTurn(AgentSession session) {
    _memory.forgetMissing(session.state.units.map((u) => u.id).toSet());

    final plan = AiPlan.decide(AiView(session.state, session.playerId));
    lastPhase = plan.phase;

    TrainingModule(session, plan).run();
    ExpansionModule(session, _memory).run();
    EconomyModule(session, _memory, plan).run();
    MilitaryModule(session, _memory, plan).run();
    if (!plan.savingForBarracks) _upgradeWithSurplus(session);
  }

  /// Spends surplus wood and stone on better production buildings.
  void _upgradeWithSurplus(AgentSession session) {
    final v = AiView(session.state, session.playerId);
    if (v.amount(ResourceType.wood) < 250 || v.amount(ResourceType.stone) < 100) return;
    const order = [BuildingType.mine, BuildingType.farm, BuildingType.lumberCamp];
    final candidates = v.myBuildings
        .where((b) => order.contains(b.type) && b.level < 3)
        .toList()
      ..sort((a, b) => a.level != b.level
          ? a.level.compareTo(b.level)
          : order.indexOf(a.type).compareTo(order.indexOf(b.type)));
    var upgraded = 0;
    for (final b in candidates) {
      if (upgraded >= 2) break;
      if (session.upgrade(b.id)) upgraded++;
    }
  }
}
