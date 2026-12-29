import 'dart:math';

import 'package:game_core/game_core.dart';
import 'auto_harvest_service.dart';
import 'auto_order.dart';
import 'auto_travel_service.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/player_names.dart';

/// Whether a unit is offered "Auto-explore".
enum ExploreOffer {
  /// A scout: the button is there.
  yes,

  /// A fighter or a warship that could explore but is worth more with its
  /// army: the button asks first.
  ask,

  /// Not offered: workers (they have auto-harvest), settlers and architects,
  /// the commander (every rival sees it), the army that marches in groups,
  /// one-way units, and anything that carries cargo.
  no,
}

/// What exploring units remember between turns (in memory only: after a load
/// the units pick their next goal again).
class ExploreMemory {
  /// The tile each unit is heading for.
  final Map<String, Position> targets = {};

  /// Tiles a unit could not get to; it does not choose them again.
  final Map<String, Set<Position>> unreachable = {};

  /// How far round the circle of the starts the unit has come
  /// ([ExploreMode.rivals]).
  final Map<String, int> laps = {};

  /// Foreign cities the player was already told about, by building id.
  final Set<String> reported = {};

  void forget(String unitId) {
    targets.remove(unitId);
    unreachable.remove(unitId);
    laps.remove(unitId);
  }

  void clear() {
    targets.clear();
    unreachable.clear();
    laps.clear();
    reported.clear();
  }
}

/// Plans the standing "auto-explore" orders of the human player.
///
/// Like [AutoHarvestService] it is pure and gives only the commands a player
/// could give by hand. It only walks to tiles the player has seen and decides
/// by what the player has seen (`seen`): the terrain of unseen tiles is never
/// looked at.
class AutoExploreService {
  AutoExploreService._();

  /// How far (in tiles) around itself a unit looks for the next goal.
  static const int searchRadius = 30;

  /// How far apart the goals tried on one ring are, and the rings.
  static const int ringStep = 2;

  /// A goal is worth going to when unseen land lies this far beyond it (the
  /// view of a unit is [Vision.sight] tiles).
  static const int probe = 10;

  /// An enemy fighter this close (tiles) pauses the order for the turn.
  static const int dangerRadius = AutoHarvestService.dangerRadius;

  /// Goals this close to a known enemy fighter or tower are shunned.
  static const int shyRadius = 8;

  /// Goals this close to another explorer's goal are shunned, so two scouts
  /// do not look at the same corner.
  static const int claimedRadius = 14;

  /// The distance between the points walked along the circle of the starts
  /// (the computer players use the same).
  static const int circleStep = 18;

  /// A circle smaller than this is not followed; the unit fans out instead.
  static const int minCircle = 18;

  /// Laps round the circle (both ways together count the same) before a
  /// "find rivals" order is finished.
  static const int maxCircleLaps = 2;

  // ---- who is offered it ---------------------------------------------------------

  /// Whether [unit] gets the button (see [ExploreOffer]).
  static ExploreOffer offerFor(Unit unit) {
    // Aircraft explore by scouting flights (concept air force, D-24): the armed ones are asked about first.
    if (unit.isAir) {
      if (!unit.spec.airOrders.contains(AirOrder.scout)) return ExploreOffer.no;
      return unit.spec.attack == 0 && unit.spec.capacity == 0 ? ExploreOffer.yes : ExploreOffer.ask;
    }
    switch (unit.type) {
      case UnitType.rider:
      case UnitType.scoutBoat:
        return ExploreOffer.yes;
      case UnitType.dragoon:
      case UnitType.tank:
      case UnitType.warship:
      case UnitType.cruiser:
        return ExploreOffer.ask;
      default:
        return ExploreOffer.no;
    }
  }

  /// The ways [unit] can explore: boats also follow the coast.
  static List<ExploreMode> modesFor(Unit unit) =>
      unit.isNaval
          ? ExploreMode.values
          : (unit.isAir ? const [ExploreMode.outward] : const [ExploreMode.outward, ExploreMode.rivals]);

  /// Whether [unit] can be given an exploring order now.
  static bool canExplore(GameState state, Unit unit) =>
      unit.ownerID == state.currentPlayerId &&
      state.isHumanPlayer(unit.ownerID) &&
      offerFor(unit) != ExploreOffer.no &&
      !state.isEmbarked(unit.id) &&
      ObjectiveLibrary.namedTagOf(state, unit.id) == null &&
      (!unit.isAir || AirBases.hasBaseAt(state, unit.ownerID, unit.position));

  // ---- the plan ------------------------------------------------------------------

  /// The commands for [unitId] this turn and the state they lead to. [dropped]
  /// holds the unit when its order is over (nothing left to explore in reach,
  /// no airfield for an aircraft, the unit is gone).
  static UnitPlan planUnit(
    GameState state,
    String playerId,
    String unitId,
    AutoOrder order, {
    required bool Function(Position)? seen,
    required ExploreMemory memory,
    required TravelRoutes routes,
    Set<Position> claimed = const {},
  }) {
    final steps = <AutoStep>[];
    final notices = <AutoNotice>[];
    final mode = order.explore;
    final unit = GameState.unitById(state.units, unitId);
    if (mode == null) return UnitPlan(steps, notices, const {}, state);
    if (unit == null || unit.ownerID != playerId) {
      memory.forget(unitId);
      return UnitPlan(steps, notices, {unitId}, state);
    }
    if (!state.isHumanPlayer(playerId)) return UnitPlan(steps, notices, const {}, state);
    final name = unit.type.nameIn(null);
    _reportCities(state, playerId, unit, memory, notices);
    if (unit.isAir) return _fly(state, playerId, unit, seen ?? ((_) => true), steps, notices, claimed);
    if (!unit.canAct || state.isEmbarked(unitId)) return UnitPlan(steps, notices, const {}, state);

    final enemies = AutoHarvestService.enemiesOf(state, playerId);
    if (enemies.any((e) => e.position.manhattanDistance(unit.position) <= dangerRadius)) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, tr('autoTravel:waitsEnemyNear', args: {'name': name})));
      return UnitPlan(steps, notices, const {}, state);
    }
    final known = seen ?? ((Position _) => true);
    var now = state;
    // A goal reached with actions left is followed by the next one at once.
    for (var round = 0; round < 2; round++) {
      final here = GameState.unitById(now.units, unitId);
      if (here == null || !here.canAct) break;
      var target = memory.targets[unitId];
      if (target != null && (here.position == target || !_usable(now, here, target))) {
        memory.targets.remove(unitId);
        target = null;
      }
      if (target == null) {
        target = chooseTarget(now, here, order, known, memory, claimed: claimed, enemies: enemies);
        if (target == null) {
          memory.forget(unitId);
          notices.add(AutoNotice(unitId, AutoNoticeKind.finished, tr('autoExplore:finished', args: {'name': name})));
          return UnitPlan(steps, notices, {unitId}, now);
        }
        memory.targets[unitId] = target;
      }

      final plan = AutoTravelService.planUnit(now, playerId, unitId, AutoOrder.travel(target), routes: routes);
      steps.addAll(plan.steps);
      var blocked = false;
      for (final n in plan.notices) {
        if (n.kind == AutoNoticeKind.arrived || n.kind == AutoNoticeKind.removed) continue;
        if (n.kind == AutoNoticeKind.blocked) {
          blocked = true;
          continue;
        }
        notices.add(n);
      }
      now = plan.after;
      if (blocked && plan.steps.isEmpty) {
        (memory.unreachable[unitId] ??= {}).add(target);
        memory.targets.remove(unitId);
        routes.forget(unitId);
        continue;
      }
      if (plan.dropped.contains(unitId)) {
        // Arrived (or the goal cannot be stood on any more): the next goal.
        memory.targets.remove(unitId);
        routes.forget(unitId);
        continue;
      }
      break;
    }
    return UnitPlan(steps, notices, const {}, now);
  }

  /// Tells of a rival city that came into the player's view since last time.
  static void _reportCities(GameState state, String playerId, Unit unit, ExploreMemory memory, List<AutoNotice> notices) {
    final side = Vision.sideOf(state, playerId);
    for (final b in state.buildings) {
      if (b.type != BuildingType.cityCenter || side.contains(b.ownerID)) continue;
      if (!memory.reported.add(b.id)) continue;
      final owner = playerNameIn(state, b.ownerID);
      notices.add(AutoNotice(
          unit.id,
          AutoNoticeKind.found,
          tr('autoExplore:cityFound',
              args: {'name': unit.type.nameIn(null), 'owner': owner, 'at': '(${b.position.x}, ${b.position.y})'})));
    }
  }

  static bool _usable(GameState state, Unit unit, Position target) =>
      // (nobody explores by drifting out to sea: goals are on land)
      !SwimRules.swimsOnto(state, unit, target) && AutoTravelService.canStandOn(state, unit, target);

  // ---- aircraft -------------------------------------------------------------------

  /// How far apart the flight targets that are tried.
  static const int flightStep = 3;

  /// The scouting flight of [unit] this turn: to the tile in its radius that uncovers the most, never one whose way has
  /// known air defence. A damaged one rests until it is repaired; with nothing safe and new left the order ends.
  static UnitPlan _fly(GameState state, String playerId, Unit unit, bool Function(Position) seen, List<AutoStep> steps,
      List<AutoNotice> notices, Set<Position> claimed) {
    final name = unit.type.nameIn(null);
    UnitPlan stop(String key, AutoNoticeKind kind) {
      notices.add(AutoNotice(unit.id, kind, tr(key, args: {'name': name})));
      return UnitPlan(steps, notices, {unit.id}, state);
    }

    if (!AirBases.hasBaseAt(state, playerId, unit.position)) return stop('autoExplore:needsBase', AutoNoticeKind.removed);
    if (unit.currentHealth < unit.maxHealth || AirOrders.cannotOrder(state, unit, AirOrder.scout) != null) {
      return UnitPlan(steps, notices, const {}, state);
    }
    final known = Perception.of(state, playerId);
    final radius = AirFlight.radiusOf(state, unit);
    final look = unit.spec.vision > 0 ? unit.spec.vision : AirMissions.leastReveal;
    final goals = <(int, Position)>[];
    for (var dx = -radius; dx <= radius; dx += flightStep) {
      final rest = radius - dx.abs();
      for (var dy = -rest; dy <= rest; dy += flightStep) {
        final at = Position(x: unit.position.x + dx, y: unit.position.y + dy);
        var gain = _unseen(at, look, seen);
        if (claimed.any((c) => c.manhattanDistance(at) <= claimedRadius)) gain ~/= 4;
        if (gain > 0) goals.add((gain, at));
      }
    }
    // The most first; of equals the nearer one, then by place: the same state gives the same flight.
    goals.sort((a, b) {
      if (a.$1 != b.$1) return b.$1 - a.$1;
      final d = a.$2.manhattanDistance(unit.position) - b.$2.manhattanDistance(unit.position);
      return d != 0 ? d : (a.$2.x != b.$2.x ? a.$2.x - b.$2.x : a.$2.y - b.$2.y);
    });
    for (final (_, at) in goals) {
      final (result, report) = AirMissions.scout(known, playerId, [unit.id], at);
      if (!result.ok || report == null || report.hits.isNotEmpty) continue;
      final flown = AirMissions.scout(state, playerId, [unit.id], at).$1;
      if (!flown.ok) continue;
      steps.add(AutoStep(unit.id, AirScout(playerId, [unit.id], at)));
      return UnitPlan(steps, notices, const {}, flown.state);
    }
    return stop('autoExplore:finishedAir', AutoNoticeKind.finished);
  }

  /// How many tiles within [radius] of [centre] were never seen (every other one is looked at).
  static int _unseen(Position centre, int radius, bool Function(Position) seen) {
    var out = 0;
    for (var dx = -radius; dx <= radius; dx += 2) {
      final rest = radius - dx.abs();
      for (var dy = -rest; dy <= rest; dy += 2) {
        if (!seen(Position(x: centre.x + dx, y: centre.y + dy))) out++;
      }
    }
    return out;
  }

  // ---- choosing a goal -----------------------------------------------------------

  /// The probes round a tile: unseen ground there is what a visit would show.
  static const _probes = [
    (probe, 0),
    (-probe, 0),
    (0, probe),
    (0, -probe),
    (7, 7),
    (-7, 7),
    (7, -7),
    (-7, -7),
  ];

  /// How much of the unknown a visit to [p] would show (0 to 8).
  static int gainAt(Position p, bool Function(Position) seen) {
    var gain = 0;
    for (final (dx, dy) in _probes) {
      if (!seen(Position(x: p.x + dx, y: p.y + dy))) gain++;
    }
    return gain;
  }

  /// The tile [unit] should walk to next, or null when nothing it can reach
  /// would show it anything new. Only seen tiles are goals; of those the one
  /// with the most unknown beyond it and the shortest way wins, by the rules
  /// of the order's mode. Same inputs, same goal.
  static Position? chooseTarget(
    GameState state,
    Unit unit,
    AutoOrder order,
    bool Function(Position) seen,
    ExploreMemory memory, {
    Set<Position> claimed = const {},
    List<Unit> enemies = const [],
  }) {
    final mode = order.explore ?? ExploreMode.outward;
    final bad = memory.unreachable[unit.id] ?? const <Position>{};
    final home = _homeOf(state, unit);
    final towers = [
      for (final b in state.buildings)
        if (b.ownerID != unit.ownerID && DiplomacyRules.atWar(state, unit.ownerID, b.ownerID) && b.type == BuildingType.defensiveTower)
          b.position,
    ];
    final scary = [for (final e in enemies) e.position, ...towers];

    // The circle the players start on, round the middle of the map.
    Position? ideal;
    if (mode == ExploreMode.rivals && home != null) {
      final radius = sqrt(home.x * home.x + home.y * home.y);
      if (radius >= minCircle) {
        ideal = _circlePoint(home, radius, order.way, memory.laps[unit.id] ?? 1, seen, memory, unit.id);
        if (ideal == null) return null; // round the whole circle
      }
    }

    Position? best;
    var bestScore = double.negativeInfinity;
    final at = unit.position;
    for (var d = 4; d <= searchRadius; d += ringStep) {
      for (var dx = -d; dx <= d; dx += ringStep) {
        final room = d - dx.abs();
        for (final dy in room == 0 ? const [0] : [room, -room]) {
          if ((dx + dy).isOdd) continue;
          final p = Position(x: at.x + dx, y: at.y + dy);
          if (bad.contains(p) || !seen(p)) continue;
          final gain = gainAt(p, seen);
          if (gain == 0) continue;
          if (!_usable(state, unit, p)) continue;
          var score = gain * 10.0 - d;
          if (scary.any((s) => s.manhattanDistance(p) <= shyRadius)) score -= 60;
          if (claimed.any((c) => c.manhattanDistance(p) <= claimedRadius)) score -= 40;
          switch (mode) {
            case ExploreMode.outward:
              if (home != null) score += min(p.manhattanDistance(home), 60) * 0.3;
            case ExploreMode.coast:
              if (_atShore(state, unit, p)) score += 12;
            case ExploreMode.rivals:
              if (ideal != null) {
                score = gain * 2.0 - p.manhattanDistance(ideal) * 1.0 - d * 0.2;
                if (scary.any((s) => s.manhattanDistance(p) <= shyRadius)) score -= 60;
              } else if (home != null) {
                score += min(p.manhattanDistance(home), 60) * 0.3;
              }
          }
          if (score > bestScore ||
              (score == bestScore && best != null && (p.x < best.x || (p.x == best.x && p.y < best.y)))) {
            bestScore = score;
            best = p;
          }
        }
      }
    }
    return best;
  }

  /// The place the unit's player started: its first city (the starts lie on a
  /// circle round the middle of the map).
  static Position? _homeOf(GameState state, Unit unit) {
    for (final b in state.buildings) {
      if (b.ownerID == unit.ownerID && b.type == BuildingType.cityCenter) return b.position;
    }
    return null;
  }

  /// The next point to look at along the circle through [home] round the
  /// middle of the map: [way] says which way round. A point already seen is
  /// passed over; null after [maxCircleLaps] laps.
  static Position? _circlePoint(
      Position home, double radius, int way, int start, bool Function(Position) seen, ExploreMemory memory, String unitId) {
    final angle = atan2(home.y.toDouble(), home.x.toDouble());
    final step = circleStep / radius;
    for (var k = start; k < start + 400; k++) {
      final lap = k * step / (2 * pi);
      if (lap >= maxCircleLaps) {
        memory.laps[unitId] = k;
        return null;
      }
      final r = radius * const [1.0, 1.4][lap < 1 ? 0 : 1];
      final a = angle + way * k * step;
      final p = Position(x: (r * cos(a)).round(), y: (r * sin(a)).round());
      if (!seen(p)) {
        memory.laps[unitId] = k;
        return p;
      }
    }
    memory.laps[unitId] = start + 400;
    return null;
  }

  /// Whether [p] is water next to land (or land next to water for a land
  /// unit): where a boat following the coast would be.
  static bool _atShore(GameState state, Unit unit, Position p) {
    final water = unit.isNaval;
    for (final (dx, dy) in const [(2, 0), (-2, 0), (0, 2), (0, -2)]) {
      final t = state.map.getTile(Position(x: p.x + dx, y: p.y + dy));
      if ((t.type == TileType.water) != water) return true;
    }
    return false;
  }
}
