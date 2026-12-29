import 'dart:math';

import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../agent_session.dart';
import '../../rules/fog_of_war.dart';
import 'ai_memory.dart';
import 'ai_view.dart';
import '../../rules/map_scan.dart';
import '../../models/same_sort.dart';

/// With fog of war a computer player that knows no enemy city sends one fast
/// fighter out to look: to points ever farther around its first city, one
/// direction after the other, until a city of another player comes into
/// sight. Without fog of war it does nothing.
class ExploreModule {
  final AgentSession s;
  final AiMemory mem;

  ExploreModule(this.s, this.mem);

  /// The eight directions the scout tries in turn.
  static const _directions = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)];

  /// How far the first round of points lies from home, and how much farther each next one.
  static const int firstReach = 16, reachStep = 8;

  void run() {
    final state = s.state;
    if (!state.fogOfWar) return;
    _search(state);
    _pickets(state);
  }

  /// How far out a lookout stands from its city, toward the enemy.
  static const int picketReach = 6;

  /// Under fog an attack is seen only a round before it reaches a
  /// city, and most cities were lost with no fighter of ours near. So at war
  /// each city near a known enemy city keeps one fighter as a lookout a few
  /// tiles out on the side of that enemy: what it sees, the whole army knows
  /// (posture, garrisons, defence) in time. The army leaves the lookouts be;
  /// they strike an enemy beside them from their post ([MilitaryModule]).
  /// Measured against the network under fog (500 rounds, 16 games): cities
  /// held 48.3 % against 41.1 %, players out 6 against 8.
  void _pickets(GameState state) {
    final v = AiView(state, s.playerId);
    final enemies = v.enemyCities;
    if (v.opponents.isEmpty || enemies.isEmpty) {
      mem.pickets.clear();
      return;
    }
    final fronts = <(int, Building, Building)>[];
    for (final c in v.myCities) {
      Building? near;
      var d = 1 << 30;
      for (final e in enemies) {
        final x = c.position.manhattanDistance(e.position);
        if (x < d) {
          d = x;
          near = e;
        }
      }
      if (near != null && d <= 40) fronts.add((d, c, near));
    }
    fronts.sortSame((a, b) => a.$1.compareTo(b.$1));
    final wanted = (v.army.length ~/ 20).clamp(1, 4);
    final keep = {for (final f in fronts.take(wanted)) f.$2.id};
    mem.pickets.removeWhere((city, _) => !keep.contains(city));
    final busy = {...mem.scouts.values, ...mem.pickets.values};
    for (final (d, city, enemy) in fronts.take(wanted)) {
      final reach = min(picketReach, d ~/ 2);
      final dx = enemy.position.x - city.position.x, dy = enemy.position.y - city.position.y;
      final len = sqrt(dx * dx + dy * dy);
      if (len == 0) continue;
      final post = Position(
          x: city.position.x + (dx * reach / len).round(), y: city.position.y + (dy * reach / len).round());
      final id = mem.pickets[city.id];
      var unit = id == null ? null : GameState.unitById(state.units, id);
      if (unit == null || unit.ownerID != s.playerId) {
        final candidates = [
          for (final u in v.army)
            if (!u.isNaval && !u.isAir && !u.isSiege && u.actionsLeft > 0 && !mem.drafted.contains(u.id) &&
                !busy.contains(u.id))
              u,
        ]..sortSame((a, b) => a.position.manhattanDistance(post).compareTo(b.position.manhattanDistance(post)));
        unit = candidates.firstOrNull;
        if (unit == null) continue;
        mem.pickets[city.id] = unit.id;
        busy.add(unit.id);
      }
      if (unit.canMove && unit.position.manhattanDistance(post) > 1) {
        final next = MapScan(state).stepToward(unit, post);
        if (next != null && next != unit.position) s.move(unit.id, next);
      }
      mem.drafted.add(unit.id);
    }
  }

  /// The scout of the last rounds while it lives, else the fastest land
  /// fighter that can still act.
  Unit? _scout(GameState state, AiView v) {
    final id = mem.scoutId;
    final kept = id == null ? null : GameState.unitById(state.units, id);
    if (kept != null && kept.ownerID == s.playerId) return kept;
    final candidates = [
      for (final u in v.army)
        if (!u.isNaval && !u.isAir && u.actionsLeft > 0 && !mem.drafted.contains(u.id)) u,
    ]..sortSame((a, b) => a.maxActions != b.maxActions ? b.maxActions.compareTo(a.maxActions) : a.id.compareTo(b.id));
    final scout = candidates.firstOrNull;
    mem.scoutId = scout?.id;
    mem.scoutTarget = null;
    return scout;
  }

  // The improved search -------------------------------------------------------

  /// How far apart the points along the circle of the starts lie (sight is
  /// 12 tiles each way).
  static const int searchStep = 18;

  /// From this radius of the circle of the starts on, two units search, one
  /// each way round.
  static const int twoScoutsFrom = 30;

  /// The players start on a circle around the middle of the map (as every
  /// player of this game knows). While a rival's city is unknown, scouts
  /// walk along that circle from home, one each way round where the circle
  /// is large; once every rival still in the game has been found they come
  /// home to the army.
  void _search(GameState state) {
    final me = s.playerId;
    final side = Vision.sideOf(state, me);
    final rivals = {
      for (final p in state.playersIn ?? state.activePlayerIds)
        if (!side.contains(p)) p,
    };
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) rivals.remove(b.ownerID);
    }
    final v = AiView(state, me);
    if (rivals.isEmpty || v.myCities.isEmpty) {
      mem.scouts.clear();
      return;
    }
    final home = v.myCities.first.position;
    final radius = sqrt(home.x * home.x + home.y * home.y);
    if (radius < searchStep) {
      // No circle to follow: look around home as before.
      _ring(state, v, home);
      return;
    }
    final ways = radius >= twoScoutsFrom && v.army.length >= 4 ? const [1, -1] : const [1];
    for (final way in mem.scouts.keys.toList()) {
      if (!ways.contains(way)) mem.scouts.remove(way);
    }
    final angle = atan2(home.y.toDouble(), home.x.toDouble());
    final step = searchStep / radius;
    for (final way in ways) {
      final scout = _scoutFor(state, v, way);
      if (scout == null) continue;
      for (var tries = 0; tries < 3; tries++) {
        final k = mem.scoutSteps[way] ?? 1;
        // Once round the whole circle (both ways together): a wider and a
        // narrower circle next, then the old rings round home.
        final lap = k * step * ways.length ~/ (2 * pi);
        if (lap >= 3) {
          _ring(state, v, home);
          return;
        }
        final r = radius * const [1.0, 1.4, 0.6][lap];
        final a = angle + way * (k * step - lap * 2 * pi / ways.length);
        final target = Position(x: (r * cos(a)).round(), y: (r * sin(a)).round());
        if (scout.position.manhattanDistance(target) <= 3) {
          mem.scoutSteps[way] = k + 1;
          continue;
        }
        final next = MapScan(state).stepToward(scout, target);
        if (next == null || next == scout.position || !s.move(scout.id, next)) {
          // No way there: the next point.
          mem.scoutSteps[way] = k + 1;
          continue;
        }
        break;
      }
    }
  }

  /// The scout of [way] while it lives, else the fastest land fighter that
  /// can still act and is no other way's scout.
  Unit? _scoutFor(GameState state, AiView v, int way) {
    final id = mem.scouts[way];
    final kept = id == null ? null : GameState.unitById(state.units, id);
    if (kept != null && kept.ownerID == s.playerId) return kept.actionsLeft > 0 ? kept : null;
    final taken = mem.scouts.values.toSet();
    final candidates = [
      for (final u in v.army)
        if (!u.isNaval && !u.isAir && u.actionsLeft > 0 && !mem.drafted.contains(u.id) && !taken.contains(u.id)) u,
    ]..sortSame((a, b) => a.maxActions != b.maxActions ? b.maxActions.compareTo(a.maxActions) : a.id.compareTo(b.id));
    final scout = candidates.firstOrNull;
    if (scout == null) {
      mem.scouts.remove(way);
    } else {
      mem.scouts[way] = scout.id;
    }
    return scout;
  }

  /// The old search: rings of points round home, one direction after the other.
  void _ring(GameState state, AiView v, Position home) {
    final scout = _scout(state, v);
    if (scout == null) return;
    var target = mem.scoutTarget;
    if (target == null || scout.position.manhattanDistance(target) <= 2) {
      final leg = mem.scoutLeg++;
      final (dx, dy) = _directions[leg % _directions.length];
      final reach = firstReach + reachStep * (leg ~/ _directions.length);
      target = mem.scoutTarget = Position(x: home.x + dx * reach, y: home.y + dy * reach);
    }
    final step = MapScan(state).stepToward(scout, target);
    if (step == null || step == scout.position || !s.move(scout.id, step)) mem.scoutTarget = null;
  }
}
