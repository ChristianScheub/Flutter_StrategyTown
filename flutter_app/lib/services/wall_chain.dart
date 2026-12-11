import 'package:game_core/game_core.dart';

/// Walls in a row: the walls of one owner joined to a wall, side by side or
/// across a corner (as the map draws them), and upgrading all of them at
/// once. Each wall goes up one level from where it is, so a row of level 1
/// and level 5 walls costs what each of them costs on its own.
class WallChain {
  /// The walls of the row, the selected one first, then by distance.
  final List<Building> walls;

  /// The walls that go up one level (the others are at their highest level).
  final List<Building> upgradable;

  /// What upgrading all of [upgradable] costs together.
  final Map<ResourceType, int> cost;

  /// Why they cannot all be upgraded now (null: they can).
  final ActionError? error;

  const WallChain._(this.walls, this.upgradable, this.cost, this.error);

  /// The row of walls [wall] belongs to, with what upgrading it costs for
  /// [playerId].
  static WallChain of(GameState state, String playerId, Building wall) {
    final walls = connected(state, wall);
    final upgradable = [for (final w in walls) if (w.ownerID == playerId && !w.atMaxLevel) w];
    // Worked out with the upgrade rule itself, one wall after another on a
    // copy with plenty of everything: exactly what each wall costs.
    final rich = state.updatePlayerResources(
        playerId,
        ResourcesCollection(resources: {
          for (final t in ResourceType.values) t: Resource(type: t, amount: 1000000000),
        }));
    var s = rich;
    for (final w in upgradable) {
      final r = BuildRules.upgradeBuilding(s, playerId, w.id);
      if (r.ok) s = r.state;
    }
    final before = rich.getPlayerResources(playerId), after = s.getPlayerResources(playerId);
    final cost = <ResourceType, int>{
      for (final t in ResourceType.values)
        if (before.getAmount(t) - after.getAmount(t) > 0) t: before.getAmount(t) - after.getAmount(t),
    };
    // Never "free": if the simulation could not pay for some wall, add up
    // the walls' own costs instead.
    if (cost.isEmpty && upgradable.isNotEmpty) {
      for (final w in upgradable) {
        ResearchRules.upgradeCost(state, playerId, w).forEach((t, v) => cost[t] = (cost[t] ?? 0) + v);
      }
      cost.removeWhere((_, v) => v <= 0);
    }
    ActionError? error;
    if (upgradable.isEmpty) {
      error = ActionError.maxLevel;
    } else if (!state.getPlayerResources(playerId).hasEnoughMultiple(cost)) {
      error = ActionError.notEnoughResources;
    }
    return WallChain._(walls, upgradable, cost, error);
  }

  /// [wall] and the walls of its owner joined to it, nearest first.
  static List<Building> connected(GameState state, Building wall) {
    final byTile = <Position, Building>{
      for (final b in state.buildings)
        if (b.type == BuildingType.wall && b.ownerID == wall.ownerID) b.position: b,
    };
    final out = <Building>[wall];
    final seen = <Position>{wall.position};
    for (var i = 0; i < out.length; i++) {
      final p = out[i].position;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          final q = Position(x: p.x + dx, y: p.y + dy);
          final n = byTile[q];
          if (n != null && seen.add(q)) out.add(n);
        }
      }
    }
    return out;
  }

  /// Upgrades every wall of the row by one level through [dispatch] (the
  /// game's own command, one wall after another). Returns how many went up.
  int upgradeAll(String playerId, ActionResult Function(GameCommand) dispatch) {
    if (error != null) return 0;
    var done = 0;
    for (final w in upgradable) {
      if (dispatch(UpgradeBuilding(playerId, w.id)).ok) done++;
    }
    return done;
  }
}
