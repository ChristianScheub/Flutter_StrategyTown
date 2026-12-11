import 'dart:math';

import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../agent_session.dart';
import '../../rules/fog_of_war.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'map_scan.dart';

/// With fog of war a computer player that knows no enemy city sends one fast
/// fighter out to look: to points ever farther around its first city, one
/// direction after the other, until a city of another player comes into
/// sight. Without fog of war it does nothing.
class ExploreModule {
  final AgentSession s;
  final AiMemory mem;

  /// This round's plan (whom the army goes for), if known.
  final AiPlan? plan;

  ExploreModule(this.s, this.mem, [this.plan]);

  /// The eight directions the scout tries in turn.
  static const _directions = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)];

  /// How far the first round of points lies from home, and how much farther each next one.
  static const int firstReach = 16, reachStep = 8;

  void run() {
    final state = s.state;
    if (!state.fogOfWar) return;
    if (AiExperiment.fogNew(s.playerId)) {
      _search(state);
      return;
    }
    final v = AiView(state, s.playerId);
    if (v.enemyCities.isNotEmpty || v.myCities.isEmpty) {
      mem.scoutId = null;
      mem.scoutTarget = null;
      return;
    }
    final scout = _scout(state, v);
    if (scout == null) return;
    final home = v.myCities.first.position;
    var target = mem.scoutTarget;
    if (target == null || scout.position.manhattanDistance(target) <= 2) {
      final leg = mem.scoutLeg++;
      final (dx, dy) = _directions[leg % _directions.length];
      final reach = firstReach + reachStep * (leg ~/ _directions.length);
      target = mem.scoutTarget = Position(x: home.x + dx * reach, y: home.y + dy * reach);
    }
    final step = MapScan(state).stepToward(scout, target);
    if (step == null || step == scout.position || !s.move(scout.id, step)) {
      // No way there: the next direction from the next round on.
      mem.scoutTarget = null;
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
    ]..sort((a, b) => a.maxActions != b.maxActions ? b.maxActions.compareTo(a.maxActions) : a.id.compareTo(b.id));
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
      mem.scouts.remove(1);
      mem.scouts.remove(-1);
      if (AiExperiment.fogNew(me) && v.myCities.isNotEmpty) {
        _watch(state, v, side);
      } else {
        mem.scouts.clear();
      }
      return;
    }
    mem.scouts.remove(0);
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
    ]..sort((a, b) => a.maxActions != b.maxActions ? b.maxActions.compareTo(a.maxActions) : a.id.compareTo(b.id));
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

  // Watching -------------------------------------------------------------------

  /// How far from the watched city the sentry stands (out of reach of its
  /// towers, close enough to see an army gather there).
  static const int watchDistance = 16;

  /// Once every rival has been found, one unit stands watch before the
  /// nearest city of the rival the army goes for (or of the nearest rival):
  /// what it sees there is known in time, an army gathering, new towers. A
  /// rival whose city is near home needs no sentry: home sees it.
  void _watch(GameState state, AiView v, Set<String> side) {
    final home = v.myCities.first.position;
    final aim = plan?.targetOwner;
    Building? city;
    var best = 1 << 30;
    for (final b in state.buildings) {
      if (b.type != BuildingType.cityCenter || side.contains(b.ownerID)) continue;
      if (aim != null && b.ownerID != aim) continue;
      final d = b.position.manhattanDistance(home);
      if (d < best) {
        best = d;
        city = b;
      }
    }
    if (city == null || best < watchDistance + 12) {
      mem.scouts.remove(0);
      return;
    }
    final c = city.position;
    final dx = (home.x - c.x).toDouble(), dy = (home.y - c.y).toDouble();
    final length = sqrt(dx * dx + dy * dy);
    final post = Position(x: (c.x + dx * watchDistance / length).round(), y: (c.y + dy * watchDistance / length).round());
    final sentry = _scoutFor(state, v, 0);
    if (sentry == null) return;
    // The army leaves the sentry be.
    mem.drafted.add(sentry.id);
    if (sentry.position.manhattanDistance(post) <= 2) return;
    final next = MapScan(state).stepToward(sentry, post);
    if (next != null && next != sentry.position) s.move(sentry.id, next);
  }
}
