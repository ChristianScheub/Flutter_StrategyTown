import '../commands/command_executor.dart';
import '../commands/game_command.dart';
import '../models/game/game_state.dart';
import '../rules/air/air_bases.dart';

/// The units a session gives no orders to: those somebody else steers, and those under an order of their mission once
/// the order has been carried out. It holds for every command and every way of giving it, so no part of a computer
/// player has to agree with another about them.
final class UnitLock {
  final Set<String> _locked = {};

  /// The units there were when [holdNewcomers] was called, or null.
  Set<String>? _known;

  bool get isEmpty => _locked.isEmpty && _known == null;

  /// Also holds every armed unit that is not in [state]: what is trained in this turn would else act under no order.
  void holdNewcomers(GameState state) => _known = {for (final u in state.units) u.id};

  void lock(Iterable<String> unitIds) => _locked.addAll(unitIds);

  /// Whether [command] would move or use a locked unit in [state].
  bool refuses(GameState state, GameCommand command) =>
      !isEmpty && unitsMovedBy(state, command).any((id) => _locked.contains(id) || _newcomer(state, id));

  bool _newcomer(GameState state, String id) =>
      _known != null && !_known!.contains(id) && (GameState.unitById(state.units, id)?.isCombatUnit ?? false);
}

/// The units [command] moves or acts with, each with its group: what it carries, and the boat it is aboard. A carrier
/// that moves takes the aircraft based on it along. No default: a new command does not compile until somebody has
/// decided it.
Iterable<String> unitsMovedBy(GameState state, GameCommand command) sync* {
  final Iterable<String> named = switch (command) {
    MoveUnit c => [c.unitId, ..._aircraftOn(state, c)],
    Attack() ||
    Harvest() ||
    FoundCity() ||
    BuildWithUnit() ||
    BuildOnWater() ||
    UpgradeUnit() ||
    LayMine() ||
    Demolish() ||
    StealTechnology() =>
      [actorOf(command)!],
    Embark c => [c.unitId, c.boatId],
    Disembark c => [c.unitId],
    AirAttack c => [...c.unitIds, ...c.escortIds],
    AirLift c => [c.unitId, ...c.passengerIds],
    AirScout c => c.unitIds,
    AirPatrol c => c.unitIds,
    AirRelocate c => c.unitIds,
    AirJump c => [c.unitId],
    BuildAt() ||
    TrainUnit() ||
    UpgradeBuilding() ||
    RepairWall() ||
    SetAutoRepair() ||
    StartResearch() ||
    BuyMastery() ||
    ChooseEraGift() ||
    Exchange() ||
    MoveCapital() ||
    DeclareWar() ||
    Propose() ||
    Respond() ||
    LeaveAlliance() ||
    ChooseEventOption() ||
    EndDeal() ||
    Hack() ||
    GiveUp() ||
    BeginTurn() =>
      const <String>[],
  };
  for (final id in named) {
    yield id;
    yield* state.cargo[id] ?? const <String>[];
    if (state.isEmbarked(id)) {
      for (final MapEntry(key: boat, value: aboard) in state.cargo.entries) {
        if (aboard.contains(id)) yield boat;
      }
    }
  }
}

Iterable<String> _aircraftOn(GameState state, MoveUnit move) {
  final unit = GameState.unitById(state.units, move.unitId);
  if (unit == null || unit.spec.hangar == 0) return const [];
  return AirBases.aircraftAt(state, move.playerId, unit.position).map((a) => a.id);
}
