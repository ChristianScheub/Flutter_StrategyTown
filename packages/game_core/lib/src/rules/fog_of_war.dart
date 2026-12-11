import '../commands/game_command.dart';
import '../models/buildings/building.dart';
import '../models/game/fog_memory.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';

/// What one player sees now in a game with fog of war: everything within
/// [sight] tiles of its own and its allies' units and buildings (scout planes
/// see farther). Answers by looking only at the eyes near the tile asked.
class Vision {
  /// How far every unit and building sees (as the computer players always did).
  static const int sight = 12;

  final Map<int, List<Position>> _cells;
  final List<(Position, int)> _far;

  Vision._(this._cells, this._far);

  /// The players who share what they see with [player]: itself and its allies.
  static Set<String> sideOf(GameState state, String player) =>
      {player, ...state.diplomacy.alliesOf(player)};

  factory Vision.of(GameState state, String player) {
    final side = sideOf(state, player);
    final cells = <int, List<Position>>{};
    final far = <(Position, int)>[];
    final seen = <int>{};
    void eye(Position p) {
      if (!seen.add(_key(p.x, p.y))) return;
      (cells[_key(_cell(p.x), _cell(p.y))] ??= []).add(p);
    }

    for (final b in state.buildings) {
      if (side.contains(b.ownerID)) eye(b.position);
    }
    for (final u in state.units) {
      if (!side.contains(u.ownerID)) continue;
      eye(u.position);
      if (u.spec.vision > 0) far.add((u.position, sight + u.spec.vision));
    }
    return Vision._(cells, far);
  }

  static int _cell(int v) => (v / sight).floor();
  static int _key(int x, int y) => (x + 100000) * 200001 + (y + 100000);

  /// Whether [p] is in sight.
  bool sees(Position p) {
    final cx = _cell(p.x), cy = _cell(p.y);
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        final eyes = _cells[_key(cx + dx, cy + dy)];
        if (eyes == null) continue;
        for (final e in eyes) {
          if ((e.x - p.x).abs() + (e.y - p.y).abs() <= sight) return true;
        }
      }
    }
    for (final (e, r) in _far) {
      if (e.manhattanDistance(p) <= r) return true;
    }
    return false;
  }
}

/// The game as one player knows it. Without fog of war that is the game
/// itself (the same object); with it, the others' units out of sight are left
/// out and their buildings out of sight are shown as last seen.
class Perception {
  Perception._();

  static GameState of(GameState state, String player) {
    if (!state.fogOfWar) return state;
    final vision = Vision.of(state, player);
    final side = Vision.sideOf(state, player);
    final units = <Unit>[
      for (final u in state.units)
        if (side.contains(u.ownerID) || vision.sees(u.position)) u,
    ];
    final shown = <String>{};
    final buildings = <Building>[];
    for (final b in state.buildings) {
      if (side.contains(b.ownerID) || vision.sees(b.position)) {
        buildings.add(b);
        shown.add(b.id);
      }
    }
    for (final r in remembered(state, player)) {
      final b = r.building;
      // A tile in sight shows what stands there now.
      if (shown.contains(b.id) || side.contains(b.ownerID) || vision.sees(b.position)) continue;
      buildings.add(b);
      shown.add(b.id);
    }
    return state.copyWith(units: units, buildings: buildings);
  }

  /// What [player] and its allies remember, each building once (the latest
  /// sighting), in the order of the building ids.
  static List<RememberedBuilding> remembered(GameState state, String player) {
    final out = <String, RememberedBuilding>{};
    for (final id in Vision.sideOf(state, player)) {
      for (final e in (state.fogMemory[id] ?? FogMemory.empty).buildings.entries) {
        final had = out[e.key];
        if (had == null || e.value.round > had.round) out[e.key] = e.value;
      }
    }
    final ids = out.keys.toList()..sort();
    return [for (final id in ids) out[id]!];
  }

  /// When [player] last saw building [id] (null: it sees it now or never did).
  static int? lastSeen(GameState state, String player, String id) {
    for (final r in remembered(state, player)) {
      if (r.building.id == id) return r.round;
    }
    return null;
  }
}

/// How the memories of a game with fog of war follow the game. They change
/// only through commands and the end of a round, so a replay of the same
/// commands remembers the same.
class FogRules {
  FogRules._();

  /// After [command] was carried out (from [before] to [after]): its player
  /// remembers the buildings around the unit or building that acted.
  static GameState afterCommand(GameState before, GameState after, GameCommand command) {
    if (!after.fogOfWar) return after;
    final at = _actorPosition(before, after, command);
    if (at == null) return after;
    return _remember(after, command.playerId, (p) => p.manhattanDistance(at) <= _reachAt(after, command.playerId, at));
  }

  /// At the end of a round: every player remembers everything in its sight.
  static GameState endOfRound(GameState state) {
    if (!state.fogOfWar) return state;
    var next = state;
    final players = <String>{
      ...state.playerManager.playerIds,
      for (final b in state.buildings) b.ownerID,
      for (final u in state.units) u.ownerID,
    };
    for (final id in players) {
      final vision = Vision.of(next, id);
      next = _remember(next, id, vision.sees);
    }
    return next;
  }

  /// How far [player] sees from [at] (farther with a scout plane there).
  static int _reachAt(GameState state, String player, Position at) {
    var reach = Vision.sight;
    for (final u in state.units) {
      if (u.ownerID == player && u.position == at && u.spec.vision > 0) {
        final r = Vision.sight + u.spec.vision;
        if (r > reach) reach = r;
      }
    }
    return reach;
  }

  static Position? _actorPosition(GameState before, GameState after, GameCommand command) {
    final unitId = switch (command) {
      MoveUnit c => c.unitId,
      FoundCity c => c.unitId,
      BuildWithUnit c => c.unitId,
      Harvest c => c.unitId,
      Attack c => c.unitId,
      LayMine c => c.unitId,
      Demolish c => c.unitId,
      BuildOnWater c => c.unitId,
      Embark c => c.unitId,
      Disembark c => c.unitId,
      _ => null,
    };
    if (unitId != null) {
      return (GameState.unitById(after.units, unitId) ?? GameState.unitById(before.units, unitId))?.position;
    }
    return switch (command) {
      BuildAt c => c.position,
      TrainUnit c => after.buildings.where((b) => b.id == c.buildingId).firstOrNull?.position,
      _ => null,
    };
  }

  /// [player] looks at every tile for which [inSight] holds: the others'
  /// buildings there are remembered as they are now, remembered ones no
  /// longer there (or taken by its side) are forgotten.
  static GameState _remember(GameState state, String player, bool Function(Position p) inSight) {
    final side = Vision.sideOf(state, player);
    final old = state.fogMemory[player] ?? FogMemory.empty;
    Map<String, RememberedBuilding>? next;
    Map<String, RememberedBuilding> edit() => next ??= Map.of(old.buildings);
    final here = <String, Building>{};
    for (final b in state.buildings) {
      if (!inSight(b.position)) continue;
      here[b.id] = b;
      if (side.contains(b.ownerID)) continue;
      final had = old.buildings[b.id];
      if (had == null || had.round != state.turn || !identical(had.building, b)) {
        edit()[b.id] = RememberedBuilding(b, state.turn);
      }
    }
    for (final e in old.buildings.entries) {
      final b = e.value.building;
      if (!inSight(b.position)) continue;
      final now = here[e.key];
      if (now == null || now.position != b.position || side.contains(now.ownerID)) edit().remove(e.key);
    }
    final changed = next;
    if (changed == null) return state;
    return state.copyWith(fogMemory: {...state.fogMemory, player: FogMemory(changed)});
  }
}
