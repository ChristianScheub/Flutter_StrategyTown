import 'package:game_core/game_core.dart';
// The AI's own check of a flood: a site the water reaches next is no site.
// ignore: implementation_imports
import 'package:game_core/src/agents/rule_based/event_response.dart';

import 'auto_harvest_service.dart';

/// What a worker type does by itself when it has no order.
enum WorkerMode {
  /// Nothing: the player gives the orders (the default).
  off('Off', 'You give the orders.'),

  /// Harvests its resource, as the auto-harvest of a single unit does.
  harvest('Harvest', 'Every new worker harvests by itself.'),

  /// Walks to the next free site and builds there: the worker becomes the
  /// building. If it cannot pay yet it waits at the site.
  build('Build', 'Every new worker goes to the next free site, waits there until it can pay, and builds.');

  final String label;
  final String help;
  const WorkerMode(this.label, this.help);
}

/// The autopilot of the workers of the human player: for each worker type
/// whether a worker without an order harvests, builds or waits for the
/// player. It lives in the app (not in the game state), per game; the default
/// is off.
class WorkerAutopilot {
  /// The worker types the autopilot knows, in the order the sheet lists them.
  static const List<UnitType> types = [UnitType.farmer, UnitType.lumberjack, UnitType.miner];

  /// What a type harvests under the autopilot. The miner takes stone only:
  /// iron has no autopilot.
  static ResourceType? resourceFor(UnitType type) => switch (type) {
        UnitType.farmer => ResourceType.food,
        UnitType.lumberjack => ResourceType.wood,
        UnitType.miner => ResourceType.stone,
        _ => null,
      };

  /// What a type builds under [WorkerMode.build].
  static BuildingType? buildingFor(UnitType type) => switch (type) {
        UnitType.farmer => BuildingType.farm,
        UnitType.lumberjack => BuildingType.lumberCamp,
        UnitType.miner => BuildingType.mine,
        _ => null,
      };

  final Map<UnitType, WorkerMode> _modes;

  const WorkerAutopilot([Map<UnitType, WorkerMode> modes = const {}]) : _modes = modes;

  static const WorkerAutopilot off = WorkerAutopilot();

  WorkerMode modeOf(UnitType type) => _modes[type] ?? WorkerMode.off;

  bool get isOn => _modes.values.any((m) => m != WorkerMode.off);

  WorkerAutopilot withMode(UnitType type, WorkerMode mode) {
    final next = {..._modes};
    if (mode == WorkerMode.off) {
      next.remove(type);
    } else {
      next[type] = mode;
    }
    return WorkerAutopilot(next);
  }

  Map<String, dynamic> toJson() => {
        for (final t in types)
          if (modeOf(t) != WorkerMode.off) t.name: modeOf(t).name,
      };

  /// The settings in [json]; anything unreadable is off.
  static WorkerAutopilot fromJson(Object? json) {
    if (json is! Map) return off;
    final modes = <UnitType, WorkerMode>{};
    for (final t in types) {
      final name = json[t.name];
      for (final m in WorkerMode.values) {
        if (m.name == name && m != WorkerMode.off) modes[t] = m;
      }
    }
    return WorkerAutopilot(modes);
  }

  @override
  bool operator ==(Object other) =>
      other is WorkerAutopilot && [for (final t in types) other.modeOf(t) == modeOf(t)].every((e) => e);

  @override
  int get hashCode => Object.hashAll([for (final t in types) modeOf(t)]);

  @override
  String toString() => 'WorkerAutopilot(${[for (final t in types) '${t.name}: ${modeOf(t).name}'].join(', ')})';
}

/// Finds the sites workers build on. Pure: it only reads the state.
class AutoWorkerService {
  AutoWorkerService._();

  /// How far (in steps) a worker looks for a site, and how far from one of
  /// the player's cities a site may lie.
  static const int searchRadius = 14;

  /// Whether [tile] is a site for [type] that a worker may build on: the farm
  /// on open grass without a resource (a field with food is for harvesting),
  /// the lumber camp in a forest, the mine on stone (iron has no autopilot).
  static bool fits(BuildingType type, Tile tile) => switch (type) {
        BuildingType.farm => tile.canBuildFarm() && tile.resourceType == null,
        BuildingType.lumberCamp => tile.canBuildLumberCamp(),
        BuildingType.mine => tile.canBuildMine() && tile.resourceType == ResourceType.stone,
        _ => false,
      };

  /// The nearest free site for [unit] to build [type] on, or null. [claimed]
  /// are the sites other workers are already on their way to: no two workers
  /// get the same one. The site lies in reach of the unit, within
  /// [searchRadius] of one of the player's cities, where the rules let the
  /// building stand, not under an enemy's guns, not where a flood comes, and
  /// on a tile the player has seen. The nearest by steps wins, ties go to
  /// (y, x): the same state always gives the same site.
  static Position? site(GameState state, String playerId, Unit unit, BuildingType type, Set<Position> claimed,
      {bool Function(Position)? seen}) {
    final cities = [
      for (final b in state.buildings)
        if (b.ownerID == playerId && b.type == BuildingType.cityCenter) b.position,
    ];
    if (cities.isEmpty) return null;
    final reach = PathFinder.reachableSteps(state, unit, searchRadius);
    final enemies = AutoHarvestService.enemiesOf(state, playerId);
    final candidates = <(int, int, int)>[]; // (steps, y, x)
    for (final entry in reach.entries) {
      final p = entry.key;
      if (p == unit.position || claimed.contains(p)) continue;
      final tile = state.map.getTile(p);
      if (!fits(type, tile)) continue;
      if (seen != null && !seen(p)) continue;
      if (!cities.any((c) => c.manhattanDistance(p) <= searchRadius)) continue;
      if (PathFinder.blocked(state, unit, p)) continue;
      if (state.getBuildingAt(p) != null) continue;
      if (BuildRules.zoneError(state, playerId, type, p) != null) continue;
      if (AutoHarvestService.inEnemyReach(p, enemies, state: state, viewer: unit.ownerID)) continue;
      if (EventResponse.floodSite(state, playerId, p)) continue;
      candidates.add((entry.value, p.y, p.x));
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final byCost = a.$1.compareTo(b.$1);
      if (byCost != 0) return byCost;
      final byY = a.$2.compareTo(b.$2);
      return byY != 0 ? byY : a.$3.compareTo(b.$3);
    });
    final best = candidates.first;
    return Position(x: best.$3, y: best.$2);
  }
}
