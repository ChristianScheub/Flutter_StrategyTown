import '../commands/commands.dart';
import '../models/game_rng.dart';
import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/research/mastery.dart';
import '../models/units/unit.dart';
import '../rules/action_result.dart';
import '../rules/fog_of_war.dart';

/// One player's working copy of the game during that player's turn.
///
/// An agent issues commands against [state]; each accepted command updates it
/// through the same [executeCommand] the UI and REST API use. Because the
/// state is an immutable value, an agent can also copy it for what-if
/// planning. The orchestrator commits the final [state] once the turn ends.
///
/// With fog of war the agent sees the game as its player knows it ([state],
/// see `Perception`), while its commands change the game itself ([real]).
class AgentSession {
  /// The game itself.
  GameState real;
  final String playerId;

  AgentSession(this.real, this.playerId);

  /// PROTOTYPE (parallel study): told every accepted command and the ids drawn before it.
  static void Function(GameCommand, int)? observer;

  late final PerceptionTracker _known = PerceptionTracker(playerId);

  /// The game as [playerId] knows it: without fog of war the game itself.
  GameState get state => _known.of(real);

  /// Sets the game itself (for tests and tools that place things by hand).
  /// The known game follows it on: a game whose remembered buildings differ
  /// while units and buildings are the same is not noticed, so such a state
  /// belongs in a new session.
  set state(GameState state) => real = state;

  /// Accepted commands by type, and rejected ones by "type:reason" (for logs).
  final Map<String, int> accepted = {};
  final Map<String, int> rejected = {};

  /// Applies [command]; the state only changes if the rules accept it.
  ActionResult issue(GameCommand command) {
    if (allowsPurchase?.call(command, _trainingTarget) == false) {
      return ActionResult.fail(real, ActionError.notEnoughResources);
    }
    final idsBefore = GameRng.idCalls;
    final result = executeCommand(real, command);
    if (result.ok) {
      observer?.call(command, idsBefore);
      real = result.state;
      accepted[command.type] = (accepted[command.type] ?? 0) + 1;
    } else {
      final key = '${command.type}:${result.error!.name}';
      rejected[key] = (rejected[key] ?? 0) + 1;
    }
    return result;
  }

  /// The rule-based player may protect a research payment during its turn.
  /// Check before execution so a refused purchase consumes no ids.
  bool Function(GameCommand, String?)? allowsPurchase;

  // Convenience wrappers so agents do not repeat the player id.
  bool move(String unitId, Position target, {bool covert = false}) => issue(MoveUnit(playerId, unitId, target, covert: covert)).ok;
  bool foundCity(String unitId) => issue(FoundCity(playerId, unitId)).ok;
  bool build(String unitId, BuildingType type) =>
      issue(BuildWithUnit(playerId, unitId, type)).ok;
  bool harvest(String unitId) => issue(Harvest(playerId, unitId)).ok;
  String? _trainingTarget;
  bool train(String buildingId, UnitType type, {String? against}) {
    _trainingTarget = against;
    try {
      return issue(TrainUnit(playerId, buildingId, type)).ok;
    } finally {
      _trainingTarget = null;
    }
  }
  bool attack(String unitId, Position target) =>
      issue(Attack(playerId, unitId, target)).ok;
  bool startResearch(String universityId, String techId) =>
      issue(StartResearch(playerId, universityId, techId)).ok;
  bool buyMastery(MasteryLine line) => issue(BuyMastery(playerId, line.name)).ok;
  bool chooseEraGift(MasteryLine line) => issue(ChooseEraGift(playerId, line.name)).ok;
  bool upgrade(String buildingId) => issue(UpgradeBuilding(playerId, buildingId)).ok;
  bool upgradeUnit(String unitId) => issue(UpgradeUnit(playerId, unitId)).ok;
  bool hack(String target) => issue(Hack(playerId, target)).ok;
}
