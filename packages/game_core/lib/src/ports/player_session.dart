import '../commands/commands.dart';
import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/research/mastery.dart';
import '../models/units/unit.dart';
import '../rules/action_result.dart';
import '../rules/fog_of_war.dart';
import '../rules/stealth_rules.dart';
import 'unit_lock.dart';

/// What a session says to a command before it is sent: null when it is allowed.
typedef Permits = ActionError? Function(PlayerSession session, GameCommand command);

/// How an allowed command reaches the game.
typedef Send = ActionResult Function(PlayerSession session, GameCommand command);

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
///
/// [issue] is the one way for a command. It asks three things in turn: the [lock], what the session permits, and how the
/// command is sent. Kinds of session differ in the last two only, which are handed in.
final class PlayerSession implements UpgradeHost {
  /// The game itself.
  @override
  GameState real;
  @override
  final String playerId;

  PlayerSession(this.real, this.playerId, {this.levelSight = true, this.ignoresFog = false, Permits? permits, Send? send})
      : _permits = permits,
        _send = send;

  final Permits? _permits;
  final Send? _send;

  /// Whether the better sight of a level counts in this turn. It depends on whose turn it is, not on what is done in it:
  /// for the troops of a human on combat autopilot it does not.
  final bool levelSight;

  /// Whether the player sees the whole map although the game has fog of war: a side directed by its mission. Stealth
  /// units stay hidden from it.
  final bool ignoresFog;
  GameState? _wholeOf, _whole;

  /// The units this session gives no orders to.
  final UnitLock lock = UnitLock();

  late final PerceptionTracker _known = PerceptionTracker(playerId);

  /// The game as [playerId] knows it: without fog of war the game itself.
  @override
  GameState get state {
    if (!ignoresFog) return _known.of(real);
    // (a state never changes: the same game has the same answer, and a turn asks again and again)
    if (!identical(real, _wholeOf)) {
      _whole = Perception.conceal(real, playerId, real);
      _wholeOf = real;
    }
    return _whole!;
  }

  /// Sets the game itself (for tests and tools that place things by hand).
  /// The known game follows it on: a game whose remembered buildings differ
  /// while units and buildings are the same is not noticed, so such a state
  /// belongs in a new session.
  set state(GameState state) => real = state;

  /// Accepted commands by type, and rejected ones by "type:reason" (for logs).
  @override
  final Map<String, int> accepted = {};
  final Map<String, int> rejected = {};

  /// Applies [command]; the state only changes if the rules accept it.
  ActionResult issue(GameCommand command) {
    if (lock.refuses(real, command)) return ActionResult.fail(real, ActionError.cannotAct);
    final refusal = (_permits ?? usualPermits)(this, command);
    return refusal != null ? ActionResult.fail(real, refusal) : (_send ?? usualSend)(this, command);
  }

  /// What a session permits unless it says otherwise: everything but what [allowsPurchase] holds back.
  static ActionError? usualPermits(PlayerSession session, GameCommand command) =>
      session.allowsPurchase?.call(command, session._trainingTarget) == false ? ActionError.notEnoughResources : null;

  /// How a session sends unless it says otherwise: by the rules, into [real].
  static ActionResult usualSend(PlayerSession session, GameCommand command) {
    final result = executeCommand(session.real, command);
    if (result.ok) {
      session.real = result.state;
      session.accepted[command.type] = (session.accepted[command.type] ?? 0) + 1;
    } else {
      final key = '${command.type}:${result.error!.name}';
      session.rejected[key] = (session.rejected[key] ?? 0) + 1;
    }
    return result;
  }

  /// For a [Send] that sends elsewhere: takes over what came of [command] there.
  ActionResult adopt(GameCommand command, ActionResult result) {
    if (result.ok) {
      real = result.state;
      accepted[command.type] = (accepted[command.type] ?? 0) + 1;
    }
    return result;
  }

  /// Whether commands are permitted and sent as usual ([usualPermits], [usualSend]); only then may many be applied at
  /// once, without asking about each and writing straight into [real].
  @override
  bool get batches => _permits == null && _send == null;

  /// The rule-based player may protect a research payment during its turn.
  /// Check before execution so a refused purchase consumes no ids.
  @override
  bool Function(GameCommand, String?)? allowsPurchase;

  // Convenience wrappers so agents do not repeat the player id.
  bool move(String unitId, Position target, {bool covert = false}) => issue(MoveUnit(playerId, unitId, target, covert: covert)).ok;
  /// Moves [unitIds], which stand like one another, to [target] as one [move] each would, but faster: the first one or
  /// two as usual and the others after their pattern ([executeMovesAlike]). Returns how many of them (from the first on)
  /// have moved; the others are left to the caller.
  int moveAlike(List<String> unitIds, Position target) {
    if (unitIds.isEmpty) return 0;
    // A session that permits or sends its own way gets one command for each.
    if (!batches) {
      var sent = 0;
      while (sent < unitIds.length && move(unitIds[sent], target)) {
        sent++;
      }
      return sent;
    }
    // Those after the first two are not asked about one by one below: a locked one ends the stack.
    if (!lock.isEmpty) {
      unitIds = unitIds.takeWhile((id) => !lock.refuses(real, MoveUnit(playerId, id, target))).toList();
      if (unitIds.isEmpty) return 0;
    }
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
  @override
  bool upgrade(String buildingId) => issue(UpgradeBuilding(playerId, buildingId)).ok;
  bool upgradeUnit(String unitId) => issue(UpgradeUnit(playerId, unitId)).ok;
  bool hack(String target) => issue(Hack(playerId, target)).ok;
}
