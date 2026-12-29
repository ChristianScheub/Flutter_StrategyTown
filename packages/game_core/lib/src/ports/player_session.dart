import '../commands/commands.dart';
import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/research/mastery.dart';
import '../models/units/unit.dart';
import '../rules/action_result.dart';
import '../rules/fog_of_war.dart';
import '../rules/stealth_rules.dart';

/// One player's working copy of the game during that player's turn.
///
/// The engine opens it and hands it to the computer players; it is their one way to change the game. A player issues
/// commands against [state]; each accepted command updates it
/// through the same [executeCommand] the UI and REST API use. Because the
/// state is an immutable value, a player can also copy it for what-if
/// planning. The engine takes the game ([real]) once the turn ends.
///
/// With fog of war the player sees the game as its player knows it ([state],
/// see `Perception`), while its commands change the game itself ([real]).
class PlayerSession {
  /// The game itself.
  GameState real;
  final String playerId;

  PlayerSession(this.real, this.playerId);

  /// Whether the better sight of a level counts in this turn. It depends on whose turn it is, not on what is done in it:
  /// for the troops of a human on combat autopilot it does not.
  bool get levelSight => true;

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
    final result = executeCommand(real, command);
    if (result.ok) {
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
  /// Moves [unitIds], which stand like one another, to [target] as one [move] each would, but faster: the first one or
  /// two as usual and the others after their pattern ([executeMovesAlike]). Returns how many of them (from the first on)
  /// have moved; the others are left to the caller.
  int moveAlike(List<String> unitIds, Position target) {
    if (unitIds.isEmpty) return 0;
    // With stealth units on the map what the first of a kind finds on its way can differ from what the next one finds
    // (it is seen from the target by then): the pattern is then taken from the second.
    var done = 0;
    var before = real;
    do {
      before = real;
      if (!move(unitIds[done], target)) return done;
      done++;
    } while (done < 2 && done < unitIds.length && StealthRules.anyStealth(real.units));
    if (done == unitIds.length) return done;
    final (next, moved) = executeMovesAlike(
        before, real, MoveUnit(playerId, unitIds[done - 1], target), unitIds.sublist(done));
    if (moved > 0) {
      real = next;
      accepted['moveUnit'] = accepted['moveUnit']! + moved;
    }
    return done + moved;
  }

  bool disembark(String unitId, Position target) => issue(Disembark(playerId, unitId, target)).ok;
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
