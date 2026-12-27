import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// An order of aircraft that waits for its target on the map and then for the confirm button. Nothing is sent before
/// that; closing it changes nothing.
class AirDraft {
  final String playerId;
  final AirOrder order;
  final List<String> unitIds;

  /// Where the aircraft stand.
  final Position base;
  final Position? target;

  const AirDraft({required this.playerId, required this.order, required this.unitIds, required this.base, this.target});

  AirDraft aimedAt(Position at) =>
      AirDraft(playerId: playerId, order: order, unitIds: unitIds, base: base, target: at);

  /// The aircraft of the draft that still are where it was made, in [state]; null when one is gone or the turn moved on.
  List<Unit>? flyers(GameState state) {
    if (state.currentPlayerId != playerId) return null;
    final out = [
      for (final u in state.units)
        if (unitIds.contains(u.id) && u.position == base) u,
    ];
    return out.length == unitIds.length ? out : null;
  }

  /// The tiles that can be tapped as the target.
  List<Position> targets(GameState state) {
    final squad = flyers(state);
    if (squad == null || order != AirOrder.relocate) return const [];
    return relocationTargets(state, squad);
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

  /// The command of the draft (null: it has no target yet).
  GameCommand? get command {
    final at = target;
    if (at == null) return null;
    return switch (order) {
      AirOrder.relocate => AirRelocate(playerId, unitIds, at),
      _ => null,
    };
  }
}

final airDraftProvider = StateProvider<AirDraft?>((ref) => null);
