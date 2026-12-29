import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// An order of aircraft that waits for its target on the map and then for the confirm button. Nothing is sent before
/// that; closing it changes nothing. What it can aim at and what it would do is asked about the state as the player
/// sees it, so that neither gives anything away.
class AirDraft {
  final String playerId;
  final AirOrder order;
  final List<String> unitIds;

  /// Where the aircraft stand.
  final Position base;
  final Position? target;

  /// How many fighters of the base fly along with an attack.
  final int escorts;

  /// The units an airlift takes, and whether the player is done choosing them.
  final List<String> passengers;
  final bool loaded;

  /// The tile whose units the bar offers to an airlift.
  final Position? liftAt;

  const AirDraft(
      {this.passengers = const [],
      this.loaded = false,
      this.liftAt,
      required this.playerId,
      required this.order,
      required this.unitIds,
      required this.base,
      this.target,
      this.escorts = 0});

  AirDraft _with({Position? target, int? escorts, List<String>? passengers, bool? loaded, Position? liftAt}) => AirDraft(
      playerId: playerId,
      order: order,
      unitIds: unitIds,
      base: base,
      target: target ?? this.target,
      escorts: escorts ?? this.escorts,
      passengers: passengers ?? this.passengers,
      loaded: loaded ?? this.loaded,
      liftAt: liftAt ?? this.liftAt);

  AirDraft aimedAt(Position at) => _with(target: at);

  AirDraft withEscorts(int count) => _with(escorts: count);

  AirDraft withPassengers(List<String> ids) => _with(passengers: ids);

  AirDraft lookingAt(Position at) => _with(liftAt: at);

  AirDraft withAllAboard() => _with(loaded: true);

  /// Whether an airlift still chooses whom it takes.
  bool get picking => order == AirOrder.airlift && !loaded;

  /// Own units on the ground that the helicopter could pick up.
  List<Unit> liftable(GameState state) {
    final squad = flyers(state);
    if (squad == null) return const [];
    final radius = AirFlight.radiusOf(state, squad.first);
    return [
      for (final u in state.units)
        if (u.ownerID == playerId &&
            !u.isAir &&
            !u.isNaval &&
            !state.isEmbarked(u.id) &&
            base.manhattanDistance(u.position) <= radius &&
            AirMissions.pathTo(state, squad.first, u.position).$1 != null)
          u,
    ];
  }

  /// How many units one airlift takes.
  int seats(GameState state) => flyers(state)?.first.spec.capacity ?? 0;

  /// The paratroopers aboard the plane of a jump.
  List<Unit> jumpers(GameState state) => [
        for (final id in state.cargo[unitIds.first] ?? const <String>[])
          if (GameState.unitById(state.units, id) case final u? when u.spec.dropRange > 1) u,
      ];

  /// Where the paratroopers would land around [at].
  List<Position> landing(GameState state, Position at) =>
      AirMissions.landing(state, playerId, at, jumpers(state).length);

  /// The aircraft of the draft that still are where it was made, in [state]; null when one is gone or the turn moved on.
  List<Unit>? flyers(GameState state) {
    if (state.currentPlayerId != playerId) return null;
    final out = [
      for (final u in state.units)
        if (unitIds.contains(u.id) && u.position == base) u,
    ];
    return out.length == unitIds.length ? out : null;
  }

  /// The fighters of the base that could fly along.
  List<Unit> escortChoice(GameState state) => order != AirOrder.attack
      ? const []
      : [
          for (final u in AirBases.aircraftAt(state, playerId, base))
            if (!unitIds.contains(u.id) &&
                AirApproach.intercepts(u) &&
                AirOrders.cannotOrder(state, u, AirOrder.attack) == null)
              u,
        ];

  List<String> escortIds(GameState state) => [for (final u in escortChoice(state).take(escorts)) u.id];

  /// How far from the base the flight may go (0: not a flight with a radius).
  int radius(GameState state) {
    final squad = flyers(state);
    return squad == null || order == AirOrder.relocate ? 0 : AirFlight.radiusOf(state, squad.first);
  }

  /// The tiles the map marks as targets: the bases of a relocation, the things an attack can hit. A scouting flight or a
  /// patrol may go to any tile in the radius and marks none.
  List<Position> targets(GameState known) {
    final squad = flyers(known);
    if (squad == null) return const [];
    return switch (order) {
      AirOrder.relocate => relocationTargets(known, squad),
      AirOrder.attack => _attackTargets(known, squad.first),
      AirOrder.airlift when picking => {for (final u in liftable(known)) u.position}.toList(),
      _ => const [],
    };
  }

  List<Position> _attackTargets(GameState known, Unit unit) {
    final radius = AirFlight.radiusOf(known, unit);
    final places = <Position>{
      // (a patrolling aircraft is hit at the centre of its patrol)
      for (final u in AirPatrols.deployed(known).units)
        if (u.ownerID != playerId && unit.position.manhattanDistance(u.position) <= radius) u.position,
      for (final b in known.buildings)
        if (b.ownerID != playerId && unit.position.manhattanDistance(b.position) <= radius) b.position,
    };
    return [
      for (final at in places)
        if (AirMissions.attack(known, playerId, unitIds, at).$1.ok) at,
    ];
  }

  /// The own bases [squad] can relocate to: in range of each of them, open to fly to and with a seat for all.
  static List<Position> relocationTargets(GameState state, List<Unit> squad) {
    final owner = squad.first.ownerID;
    final bases = {
      for (final b in state.buildings)
        if (b.type == BuildingType.airfield && b.ownerID == owner) b.position,
      for (final u in state.units)
        if (u.ownerID == owner && u.spec.hangar > 0) u.position,
    };
    return [
      for (final at in bases)
        if (AirBases.freeSeatsAt(state, owner, at) >= squad.length &&
            squad.every((u) => AirOrders.cannotRelocate(state, u, at) == null))
          at,
    ];
  }

  /// What the rules would do with a flight to [at] as far as the player knows (null for a relocation).
  AirOutcome? preview(GameState known, Position at) => switch (order) {
        AirOrder.attack => AirMissions.attack(known, playerId, unitIds, at, escortIds: escortIds(known)),
        AirOrder.scout => AirMissions.scout(known, playerId, unitIds, at),
        AirOrder.patrol => AirMissions.patrol(known, playerId, unitIds, at),
        AirOrder.jump => AirMissions.jump(known, playerId, unitIds.first, at),
        AirOrder.airlift => AirMissions.lift(known, playerId, unitIds.first, passengers, at),
        _ => null,
      };

  /// The command of the draft (null: it has no target yet).
  GameCommand? command(GameState state) {
    final at = target;
    if (at == null) return null;
    return switch (order) {
      AirOrder.relocate => AirRelocate(playerId, unitIds, at),
      AirOrder.attack => AirAttack(playerId, unitIds, at, escortIds: escortIds(state)),
      AirOrder.scout => AirScout(playerId, unitIds, at),
      AirOrder.patrol => AirPatrol(playerId, unitIds, at),
      AirOrder.jump => AirJump(playerId, unitIds.first, at),
      AirOrder.airlift => AirLift(playerId, unitIds.first, passengers, at),
    };
  }
}

final airDraftProvider = StateProvider<AirDraft?>((ref) => null);
