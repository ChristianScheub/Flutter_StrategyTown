import '../commands/commands.dart';
import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import '../rules/action_result.dart';

/// One player's working copy of the game during that player's turn.
///
/// An agent issues commands against [state]; each accepted command updates it
/// through the same [executeCommand] the UI and REST API use. Because the
/// state is an immutable value, an agent can also copy it for what-if
/// planning. The orchestrator commits the final [state] once the turn ends.
class AgentSession {
  GameState state;
  final String playerId;

  AgentSession(this.state, this.playerId);

  /// Accepted commands by type, and rejected ones by "type:reason" (for logs).
  final Map<String, int> accepted = {};
  final Map<String, int> rejected = {};

  /// Applies [command]; the state only changes if the rules accept it.
  ActionResult issue(GameCommand command) {
    final result = executeCommand(state, command);
    if (result.ok) {
      state = result.state;
      accepted[command.type] = (accepted[command.type] ?? 0) + 1;
    } else {
      final key = '${command.type}:${result.error!.name}';
      rejected[key] = (rejected[key] ?? 0) + 1;
    }
    return result;
  }

  // Convenience wrappers so agents do not repeat the player id.
  bool move(String unitId, Position target) => issue(MoveUnit(playerId, unitId, target)).ok;
  bool foundCity(String unitId) => issue(FoundCity(playerId, unitId)).ok;
  bool build(String unitId, BuildingType type) =>
      issue(BuildWithUnit(playerId, unitId, type)).ok;
  bool harvest(String unitId) => issue(Harvest(playerId, unitId)).ok;
  bool train(String buildingId, UnitType type) =>
      issue(TrainUnit(playerId, buildingId, type)).ok;
  bool attack(String unitId, Position target) =>
      issue(Attack(playerId, unitId, target)).ok;
  bool startResearch(String universityId, String techId) =>
      issue(StartResearch(playerId, universityId, techId)).ok;
  bool upgrade(String buildingId) => issue(UpgradeBuilding(playerId, buildingId)).ok;
}
