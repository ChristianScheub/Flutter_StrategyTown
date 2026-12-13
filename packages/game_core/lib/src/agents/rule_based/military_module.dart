import '../../models/list_changes.dart';
import '../../models/game/game_state.dart';
import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/combat/combat_system.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/combat_rules.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'front_builder.dart';
import 'map_scan.dart';
import 'tactics.dart';

/// Army, commanders (barracks) and architects (towers): defend, attack or
/// hold depending on the phase.
class MilitaryModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  MilitaryModule(this.s, this.mem, this.plan);

  void run() {
    FrontBuilder(s, plan, skip: mem.homeBusy).run();
    final view = _view();
    // Commanders defend too when the city is under threat.
    final ids = [
      ...view.army,
      ...view.navy,
      if (plan.phase == AiPhase.defend) ...view.unitsOf(UnitType.commander),
    ].map((u) => u.id).where((id) => !mem.drafted.contains(id)).toList();
    if (plan.advanced && AiExperiment.on('library')) _guardLibrary(view, ids);
    if (plan.advanced && AiExperiment.on('garrison')) _garrison(view, ids);
    if (plan.advanced && AiExperiment.trial(s.playerId, 'holdTaken')) _holdTaken(view, ids);
    if (plan.advanced && AiExperiment.on('allocate') && (plan.phase == AiPhase.defend || plan.phase == AiPhase.attack)) {
      _allocate(view, ids);
      _holdAfter(ids);
      return;
    }
    switch (plan.phase) {
      case AiPhase.defend:
        for (final id in ids) {
          _defend(id);
        }
      case AiPhase.attack:
      case AiPhase.found: // no city left: use the army to win one back
        for (final id in ids) {
          _attack(id);
        }
      default:
        for (final id in ids) {
          _hold(id);
        }
    }
    _holdAfter(ids);
  }

  /// On trial: the cities taken this turn get a fighter that can still move.
  void _holdAfter(List<String> ids) {
    if (plan.advanced && AiExperiment.trial(s.playerId, 'holdTaken')) _holdTaken(_view(), ids);
  }

  /// Improved logic: the library holds every technology (losing it loses all
  /// research), so at war a few land fighters stay on and next to it. They
  /// strike whatever comes into reach but never leave it. They are taken out
  /// of [ids].
  void _guardLibrary(AiView view, List<String> ids) {
    if (view.opponents.isEmpty) return;
    final library = view.myBuildings.where((b) => b.type == BuildingType.library).firstOrNull;
    if (library == null) return;
    final home = library.position;
    // Guards only once an enemy fighter is seen near the library; until then
    // they march with the army.
    if (AiExperiment.on('guardNear') &&
        !view.visibleEnemyUnits.any((e) => e.isCombatUnit && e.position.manhattanDistance(home) <= guardNearRadius)) {
      return;
    }
    final byId = {for (final u in view.myUnits) u.id: u};
    final candidates = [
      for (final id in ids)
        if (byId[id] case final u? when !u.isNaval && !u.isAir && u.type != UnitType.commander) u,
    ]..sort((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
    final guards = candidates.take(libraryGuards).toList();
    if (guards.isEmpty) return;
    for (final g in guards) {
      ids.remove(g.id);
      var unit = _unit(g.id);
      if (unit == null || !unit.canAct) continue;
      if (unit.position.manhattanDistance(home) > 1) {
        // Walk back; onto the library tile if free (a unit on it blocks a capture).
        final occupied = s.state.units.any((u) => u.position == home);
        final path = occupied ? null : PathFinder.path(s.state, unit, home);
        var moved = false;
        if (path != null && path.isNotEmpty && unit.actionsLeft > 0) {
          moved = s.move(unit.id, path[(path.length < unit.actionsLeft ? path.length : unit.actionsLeft) - 1]);
        }
        if (!moved) {
          final step = MapScan(s.state).stepToward(unit, home, reserve: 0);
          if (step != null && step != unit.position) s.move(unit.id, step);
        }
        unit = _unit(g.id);
        if (unit == null || !unit.canAct) continue;
      }
      // Strike from where it stands.
      final t = _tac;
      Unit? best;
      var bestValue = 0.0;
      for (final e in AiView(s.state, s.playerId).enemyUnits) {
        if (!CombatRules.canAttack(s.state, unit, e.position)) continue;
        final value = t == null ? 1.0 : t.attackValue(unit, e);
        if (value > bestValue) {
          bestValue = value;
          best = e;
        }
      }
      if (best != null) s.attack(unit.id, best.position);
    }
  }

  /// Next logic: a city with no unit on it is taken by the first enemy
  /// fighter that reaches its edge, whatever its health. So each city with an
  /// enemy that can capture within [garrisonRadius] gets one land fighter on
  /// its tile, the nearest that can get there this turn (one already on it
  /// stays). From there it strikes what is in reach but does not leave. The
  /// garrisons are taken out of [ids].
  void _garrison(AiView view, List<String> ids) {
    final raiders = [
      for (final e in view.visibleEnemyUnits)
        if (e.canCapture && !e.isAir && !e.isNaval) e,
    ];
    if (raiders.isEmpty) return;
    final byId = {for (final u in view.myUnits) u.id: u};
    final standing = {for (final u in s.state.units) u.position: u};
    for (final city in view.myCities) {
      final home = city.position;
      if (!raiders.any((e) => e.position.manhattanDistance(home) <= garrisonRadius)) continue;
      final on = standing[home];
      String? guard;
      if (on != null) {
        if (on.ownerID != s.playerId || !ids.contains(on.id)) continue; // held by a unit of its own
        guard = on.id;
      } else {
        // The nearest free land fighter that reaches the tile this turn.
        final candidates = [
          for (final id in ids)
            if (byId[id] case final u?
                when u.isCombatUnit && u.canAct && !u.isNaval && !u.isAir && !u.isSiege &&
                    u.type != UnitType.commander && u.position.manhattanDistance(home) <= 2 * u.actionsLeft)
              u,
        ]..sort((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
        Unit? onWay;
        List<Position>? onWayPath;
        for (final u in candidates) {
          final path = PathFinder.path(s.state, u, home);
          if (path == null || path.isEmpty) continue;
          if (path.length > u.actionsLeft) {
            if (onWay == null && path.length <= 2 * u.actionsLeft) {
              onWay = u;
              onWayPath = path;
            }
            continue;
          }
          if (s.move(u.id, home)) {
            guard = u.id;
            standing[home] = _unit(u.id)!;
            break;
          }
        }
        // None gets there this turn: the nearest sets out and is there next.
        if (guard == null && onWay != null && onWay.actionsLeft > 0) {
          final step = onWayPath![onWay.actionsLeft - 1];
          if (!standing.containsKey(step) && s.move(onWay.id, step)) {
            ids.remove(onWay.id);
            standing[step] = _unit(onWay.id)!;
            _strikeFromPlace(onWay.id);
          }
          continue;
        }
      }
      if (guard == null) continue;
      ids.remove(guard);
      _strikeFromPlace(guard);
    }
  }

  /// On trial: a city just taken stands empty once the army marches on (and
  /// most were taken by a blow from the tile next to it, with nobody on it),
  /// and the first enemy fighter that walks in has it back. For
  /// [holdRounds] rounds after a city became mine, while an enemy fighter is
  /// within [holdRadius], one land fighter stands on it: the one already on
  /// it, else the nearest that gets there this turn. It strikes from there
  /// but does not leave. The holders are taken out of [ids].
  void _holdTaken(AiView view, List<String> ids) {
    final turn = s.state.turn;
    final now = {for (final c in view.myCities) c.id};
    final before = mem.cityIds;
    if (before != null) {
      for (final id in now) {
        if (!before.contains(id)) mem.cityGained[id] = turn;
      }
    }
    mem.cityIds = now;
    mem.cityGained.removeWhere((id, t) => !now.contains(id) || turn - t > holdRounds);
    if (mem.cityGained.isEmpty) return;
    final foes = [
      for (final e in view.visibleEnemyUnits)
        if (e.isCombatUnit && !e.isAir && !e.isNaval) e.position,
    ];
    if (foes.isEmpty) return;
    final byId = {for (final u in view.myUnits) u.id: u};
    final standing = {for (final u in s.state.units) u.position: u};
    for (final city in view.myCities) {
      if (!mem.cityGained.containsKey(city.id)) continue;
      final home = city.position;
      if (!foes.any((p) => p.manhattanDistance(home) <= holdRadius)) continue;
      final on = standing[home];
      String? guard;
      if (on != null) {
        if (on.ownerID != s.playerId || !ids.contains(on.id) || !on.isCombatUnit || on.isSiege) continue;
        guard = on.id;
      } else {
        final candidates = [
          for (final id in ids)
            if (byId[id] case final u?
                when u.isCombatUnit && u.canAct && !u.isNaval && !u.isAir && !u.isSiege &&
                    u.type != UnitType.commander && u.position.manhattanDistance(home) <= u.actionsLeft)
              u,
        ]..sort((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
        for (final u in candidates) {
          if (s.move(u.id, home)) {
            guard = u.id;
            standing[home] = _unit(u.id)!;
            break;
          }
        }
      }
      if (guard == null) continue;
      ids.remove(guard);
      _strikeFromPlace(guard);
    }
  }

  /// How long (rounds) a city just taken is held by a fighter on it (on trial).
  static const holdRounds = 30;

  /// How close (tiles) an enemy fighter must be before a city just taken is
  /// held (on trial).
  static const holdRadius = 8;

  /// Units that walked into a building they took this turn: they stay on it.
  final Set<String> _walkedIn = {};

  /// [id] hits the most valuable enemy in reach without moving.
  void _strikeFromPlace(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final t = _tac;
    Unit? best;
    var bestValue = 0.0;
    for (final e in AiView(s.state, s.playerId).enemyUnits) {
      if (!CombatRules.canAttack(s.state, unit, e.position)) continue;
      final value = t == null ? 1.0 : t.attackValue(unit, e);
      if (value > bestValue) {
        bestValue = value;
        best = e;
      }
    }
    if (best != null) s.attack(unit.id, best.position);
  }

  /// How close (tiles) an enemy that can capture must be before a city gets
  /// a garrison (next logic).
  static const garrisonRadius = 4;

  /// How many fighters guard the library at war ('guard3' off: one, on the
  /// library itself; 'libraryGuard' off: none).
  /// How close (tiles) an enemy fighter must come to the library before the
  /// guards of the improved logic take post.
  static const guardNearRadius = 10;

  static int get libraryGuards => !AiExperiment.on('libraryGuard') ? 0 : AiExperiment.on('guard3') ? 3 : 1;

  /// Defenders against the threat at home and the rest for the campaign
  /// (improved logic). Only as many units as the local threat needs defend,
  /// nearest first: a big army is not pinned down at home by a few raiders,
  /// and an attack does not leave the cities bare.
  /// Improved logic of [_allocate]: the threats are taken as groups (attackers
  /// within [clusterRadius] of each other). The strongest group gets its
  /// defenders first, nearest units first, until they are 1.6 times its
  /// strength, then the next group, so the bulk is not drawn off to a lone
  /// raider while a city or the library is overrun. Units left over go on the
  /// campaign, or without one to the strongest group.
  void _allocateGroups(AiView view, List<String> ids) {
    final threats = view.threatsNear(radius: 7);
    final byId = {for (final u in view.myUnits) u.id: u};
    final free = [for (final id in ids) if (byId[id] != null) byId[id]!];
    final goals = <String, Position>{};
    final groups = <(Position, double)>[];
    final left = [...threats];
    while (left.isNotEmpty) {
      // The centre: the threat with the most strength around it.
      Unit? centre;
      var best = -1.0;
      for (final t in left) {
        var power = 0.0;
        for (final e in left) {
          if (e.position.manhattanDistance(t.position) <= clusterRadius) power += AiView.strengthOf(e);
        }
        if (power > best) {
          best = power;
          centre = t;
        }
      }
      final c = centre!.position;
      left.removeWhere((e) => e.position.manhattanDistance(c) <= clusterRadius);
      groups.add((c, best));
    }
    for (final (centre, power) in groups) {
      final need = 1.6 * power;
      free.sort((a, b) => a.position.manhattanDistance(centre).compareTo(b.position.manhattanDistance(centre)));
      var have = 0.0;
      while (free.isNotEmpty && have < need) {
        final u = free.removeAt(0);
        goals[u.id] = centre;
        have += AiView.strengthOf(u);
      }
    }
    final campaign = plan.phase == AiPhase.attack || plan.attackReady;
    final main = groups.isEmpty ? null : groups.first.$1;
    for (final id in goals.keys) {
      _defend(id, goalAt: goals[id]);
    }
    for (final u in free) {
      if (u.type == UnitType.commander) {
        _defend(u.id);
      } else {
        campaign ? _attack(u.id) : _defend(u.id, goalAt: main);
      }
    }
    _evadeAll(ids);
  }

  static const clusterRadius = 4;

  /// The free walkable tile nearest to [centre] (up to 4 tiles away), or
  /// [centre] itself if there is none.
  Position _rallyBy(Position centre) => _rally[centre] ??= _findRally(centre);
  final _rally = <Position, Position>{};

  Position _findRally(Position centre) {
    final scan = MapScan(s.state);
    final taken = {for (final u in s.state.units) u.position};
    for (var d = 1; d <= 4; d++) {
      for (final p in scan.ring(centre, d)) {
        if (!taken.contains(p) && scan.tile(p).isWalkable) return p;
      }
    }
    return centre;
  }

  void _allocate(AiView view, List<String> ids) {
    if (plan.advanced && AiExperiment.on('concentrate')) {
      _allocateGroups(view, ids);
      return;
    }
    final threats = view.threatsNear(radius: 7);
    final byId = {for (final u in view.myUnits) u.id: u};
    final units = [for (final id in ids) if (byId[id] != null) byId[id]!];
    final defenders = <String>{};
    if (threats.isNotEmpty) {
      final need = 1.6 * threats.fold(0.0, (a, u) => a + AiView.strengthOf(u));
      int distToThreat(Unit u) =>
          threats.fold(1 << 30, (best, t) => t.position.manhattanDistance(u.position) < best ? t.position.manhattanDistance(u.position) : best);
      final sorted = [...units]..sort((a, b) => distToThreat(a).compareTo(distToThreat(b)));
      var have = 0.0;
      for (final u in sorted) {
        if (have >= need && u.type != UnitType.commander) continue;
        defenders.add(u.id);
        have += AiView.strengthOf(u);
      }
    }
    final campaign = plan.phase == AiPhase.attack || plan.attackReady;
    for (final u in units) {
      if (defenders.contains(u.id)) _defend(u.id);
    }
    for (final u in units) {
      if (defenders.contains(u.id) || u.type == UnitType.commander) continue;
      // Without a campaign the rest defends as well: whoever can strike first should.
      campaign ? _attack(u.id) : _defend(u.id);
    }
    _evadeAll(ids);
  }

  /// Improved logic: when no enemy moves before my next turn, a unit that
  /// could not strike closes in on the nearest enemy fighter (out of tower
  /// reach), so that it strikes first next turn. True if it moved.
  bool _charge(Unit unit, AiView v) {
    final t = _tac;
    if (t == null || !AiExperiment.on('charge') || !t.enemiesWait) return false;
    Unit? nearest;
    var best = 11;
    for (final e in t.enemies) {
      if (!CombatSystem.canHit(unit, e)) continue;
      final d = e.position.manhattanDistance(unit.position);
      if (d < best) {
        best = d;
        nearest = e;
      }
    }
    if (nearest == null) return false;
    final range = unit.combatCapability?.attackRange ?? 1;
    final step = MapScan(s.state, danger: v.inDanger).stepToAttack(unit, nearest.position, range);
    return step != null && step != unit.position && s.move(unit.id, step);
  }

  /// Units that did not strike and stand where the enemy could crush them
  /// next turn step out of its reach (see [Tactics.evade]).
  void _evadeAll(List<String> ids) {
    if (!AiExperiment.on('evade')) return;
    final view = AiView(s.state, s.playerId);
    for (final id in ids) {
      final unit = _unit(id);
      if (unit == null || !unit.canAct || unit.isNaval || _walkedIn.contains(id)) continue;
      final t = _tac;
      if (t == null) return;
      final step = t.evade(unit, view.nearestCity(unit.position)?.position);
      if (step != null) s.move(unit.id, step);
    }
  }

  Tactics? _tactics;
  int _tacticsUnits = -1;

  /// The battlefield arithmetic of the improved logic, rebuilt when units
  /// died or appeared since it was made (null for the other levels).
  Tactics? get _tac {
    if (!plan.advanced) return null;
    if (_tactics == null || _tacticsUnits != s.state.units.length) {
      _tactics = Tactics(s.state, s.playerId);
      _tacticsUnits = s.state.units.length;
    }
    return _tactics;
  }

  /// The improved logic does not walk single units into the reach of a
  /// stronger enemy group (see [Tactics.safeAdvance]).
  Position? _guard(Unit unit, Position? step, Position goal) {
    final t = _tac;
    if (t == null || step == null || !AiExperiment.on('guard')) return step;
    return t.safeAdvance(unit, step, goal);
  }

  /// A view is worked out from the state alone, so the last one is used
  /// again as long as no command has changed the state since.
  AiView? _lastView;

  AiView _view() {
    final last = _lastView;
    if (last != null && identical(last.state, s.state)) return last;
    return _lastView = AiView(s.state, s.playerId);
  }

  Unit? _unit(String id) => GameState.unitById(s.state.units, id);

  void _stayNearCity(Unit unit, AiView v) {
    final city = v.nearestCity(unit.position);
    if (city == null) return;
    if (unit.position.manhattanDistance(city.position) > 3) {
      final step = MapScan(s.state).stepToward(unit, city.position);
      if (step != null) s.move(unit.id, step);
    }
  }

  // ---- army behaviour --------------------------------------------------------

  void _defend(String id, {Position? goalAt}) {
    var unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = _view();
    if (_retreatIfWeak(unit, v)) return;
    final threats = _hittable(v.threatsNear(), unit);
    if (_engage(unit, threats, const [])) return;
    // Improved logic: a strike costs nothing in return, so whoever is in
    // reach is hit, near my cities or not (and an enemy building taken).
    if (plan.advanced &&
        AiExperiment.on('strikeAll') &&
        _engage(unit, v.enemyUnits, [for (final b in v.enemyBuildings) if (b is! Wall) b])) {
      return;
    }
    // Standing opposite a weaker army: shoot at whatever is in reach.
    final (others, othersStrength) = _fightersInSight(v);
    if (others.isNotEmpty &&
        v.armyStrength > 1.3 * othersStrength &&
        _engage(unit, others, const [])) {
      return;
    }
    if (_charge(unit, v)) return;
    if (threats.isNotEmpty) {
      // Improved logic: the group of attackers it was sent against (see [_allocateGroups]).
      final goal = goalAt ?? threats.first.position;
      var raw = MapScan(s.state).stepToward(unit, goal, reserve: 0);
      // Next logic: no way leads onto the enemy's own tile, and the fallback
      // (any nearer tile) gets stuck behind a mountain range; then the unit
      // heads for a free tile next to it instead of staying where it is.
      if (raw == null && goalAt != null && plan.advanced && AiExperiment.on('rally')) {
        final rally = _rallyBy(goal);
        if (rally != goal) raw = MapScan(s.state).stepToward(unit, rally, reserve: 0);
      }
      final step = _guard(unit, raw, goal);
      if (step != null && step != unit.position) s.move(unit.id, step);
    }
  }

  /// The threats [unit] can hit; the same for every unit that can (or cannot)
  /// hit aircraft, so kept per list of threats for both kinds.
  List<Unit> _hittable(List<Unit> threats, Unit unit) {
    final air = unit.spec.hitsAir;
    final last = air ? _hittableAir : _hittableGround;
    if (last != null && identical(last.$1, threats)) return last.$2;
    // Mostly every threat can be hit: then the threats themselves (read only).
    var all = true;
    for (var i = 0; i < threats.length; i++) {
      if (!CombatSystem.canHit(unit, threats[i])) {
        all = false;
        break;
      }
    }
    final out = all ? threats : <Unit>[];
    if (!all) {
      for (var i = 0; i < threats.length; i++) {
        if (CombatSystem.canHit(unit, threats[i])) out.add(threats[i]);
      }
    }
    if (air) {
      _hittableAir = (threats, out);
    } else {
      _hittableGround = (threats, out);
    }
    return out;
  }

  (List<Unit>, List<Unit>)? _hittableAir, _hittableGround;

  /// The enemy fighters in sight and their strength, kept per list of
  /// enemies in sight.
  (List<Unit>, double) _fightersInSight(AiView v) {
    final seen = v.visibleEnemyUnits;
    final last = _fighters;
    if (last != null && identical(last.$1, seen)) return (last.$2, last.$3);
    final others = <Unit>[];
    var strength = 0.0;
    for (var i = 0; i < seen.length; i++) {
      final u = seen[i];
      if (!u.isCombatUnit) continue;
      others.add(u);
      strength = strength + AiView.strengthOf(u);
    }
    _fighters = (seen, others, strength);
    return (others, strength);
  }

  (List<Unit>, List<Unit>, double)? _fighters;

  /// Map queries for an advance: with a small army the tiles within reach of
  /// enemy towers are off limits.
  MapScan _advanceScan(AiView v) => plan.avoidTowers
      ? MapScan(s.state, danger: v.inDanger)
      : MapScan(s.state);

  /// Moves [unit] to the nearest tile outside the reach of enemy towers if it
  /// stands inside it. Returns true if it moved.
  bool _leaveTowerRange(Unit unit, AiView v) {
    if (!v.inTowerRange(unit.position)) return false;
    final reach = PathFinder.reachable(s.state, unit, unit.actionsLeft);
    Position? best;
    var bestD = 1 << 30;
    reach.forEach((p, cost) {
      if (cost == 0 || v.inTowerRange(p)) return;
      final d = p.manhattanDistance(unit.position);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    });
    if (best == null) return false;
    return s.move(unit.id, best!);
  }

  void _attack(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = _view();
    if (_retreatIfWeak(unit, v)) return;
    final scan = _advanceScan(v);
    // Next logic: a tower within reach is taken at once (it fires for me
    // then) rather than fled from.
    // (Standing in its reach is no reason to hold back here: it is taken now.)
    if (_towerCapture && !unit.isSiege && _engage(unit, const [], _towersInReach(unit, v))) return;
    // Already inside tower reach with too small an army: pull back first.
    if (plan.avoidTowers && _leaveTowerRange(unit, v)) return;
    final owner = plan.targetOwner;
    final campaign = plan.campaignTarget;
    final target = owner == null
        ? null
        : _fronts(v)[unit.id] ??
            ((campaign != null && _anyAt(v.enemyBuildings, campaign, owner))
                ? campaign
                : v.attackTargetOf(owner, unit.position));
    // With a wall in the way the whole army works on one breach instead of
    // chipping at random walls.
    final breach = plan.breachId == null
        ? null
        : v.enemyBuildings.where((b) => b.id == plan.breachId).firstOrNull;
    final buildings = breach == null
        ? v.enemyBuildings
        : [...v.enemyBuildings.where((b) => b is! Wall), breach];
    if (_engage(unit, v.enemyUnits, buildings, scan: scan)) return;
    final goal = breach?.position ?? target;
    if (goal != null) {
      // A building is taken by walking in (or by melee), so head for the
      // building itself; only units are fought from a distance.
      final onlyBuilding = !_anyUnitAt(v.enemyUnits, goal);
      final range = (onlyBuilding && breach == null)
          ? 0
          : (unit.combatCapability?.attackRange ?? 1);
      final step = _guard(unit, scan.stepToAttack(unit, goal, range), goal);
      // Next logic: the army gathers at the edge of the towers' reach and goes
      // in together; one by one, each tower shot a unit before any reached it.
      if (step != null && _staging && v.inTowerRange(step) && !v.inTowerRange(unit.position) && !_assaultReady(v, goal)) {
        return;
      }
      if (step != null && step != unit.position) s.move(unit.id, step);
    }
  }

  /// On trial ('multiFront'): the whole army marched on one city at a time,
  /// and a rival with dozens of cities founded new ones faster than it lost
  /// them. The fighters nearest to the campaign city go there until they
  /// are [frontMargin] times what can defend it (and at least half the
  /// army); each of the others goes for the city of the same rival nearest
  /// to it, within [frontReach] tiles, while that city's own defenders are
  /// outnumbered the same way. Unit id -> its city; worked out once a turn.
  Map<String, Position> _fronts(AiView v) {
    final done = _frontMap;
    if (done != null) return done;
    final out = _frontMap = <String, Position>{};
    final owner = plan.targetOwner, campaign = plan.campaignTarget;
    if (owner == null || campaign == null || !AiExperiment.trial(s.playerId, 'multiFront')) return out;
    final cities = [for (final c in v.citiesOf(owner)) if (c.position != campaign) c.position];
    if (cities.isEmpty) return out;
    final land = [
      for (final u in v.army)
        if (!u.isAir && !u.isNaval && !mem.drafted.contains(u.id)) u,
    ]..sort((a, b) => a.position.manhattanDistance(campaign).compareTo(b.position.manhattanDistance(campaign)));
    if (land.length < frontMinArmy) return out;
    final need = frontMargin * AiPlan.localDefence(v, campaign);
    var have = 0.0, i = 0;
    while (i < land.length && (have < need || i < land.length ~/ 2)) {
      have += AiView.strengthOf(land[i]);
      i++;
    }
    final defence = <Position, double>{};
    final sent = <Position, double>{};
    for (; i < land.length; i++) {
      final u = land[i];
      Position? best;
      var bestD = frontReach + 1;
      for (final c in cities) {
        final d = c.manhattanDistance(u.position);
        if (d >= bestD) continue;
        final guard = defence[c] ??= AiPlan.localDefence(v, c, radius: 6);
        if ((sent[c] ?? 0) >= frontMargin * guard + frontExtra) continue;
        bestD = d;
        best = c;
      }
      if (best == null) continue;
      out[u.id] = best;
      sent[best] = (sent[best] ?? 0) + AiView.strengthOf(u);
    }
    return out;
  }

  Map<String, Position>? _frontMap;

  /// A second front only from this many land fighters on (on trial).
  static const frontMinArmy = 40;

  /// How much more strength than the local defence a front gets (on trial).
  static const double frontMargin = 2.0;

  /// Strength a front gets beyond [frontMargin] times the defence (a few
  /// fighters even for a bare city).
  static const double frontExtra = 400;

  /// How far (tiles) a fighter goes for a city of its own (on trial).
  static const frontReach = 20;

  /// Whether a building of [owner] stands on [p] (a plain loop over the
  /// coordinates: comparing positions as values cost more than the loop).
  static bool _anyAt(List<Building> buildings, Position p, String owner) {
    final x = p.x, y = p.y;
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      if (b.position.x == x && b.position.y == y && b.ownerID == owner) return true;
    }
    return false;
  }

  /// Whether one of [units] stands on [p]. The tiles of a list are collected
  /// once (the views of a turn share their lists of enemies).
  static bool _anyUnitAt(List<Unit> units, Position p) {
    final tiles = _tilesOf[units] ??= {
      for (final u in units) (u.position.x + 16384) * 32768 + (u.position.y + 16384),
    };
    return tiles.contains((p.x + 16384) * 32768 + (p.y + 16384));
  }

  static final Expando<Set<int>> _tilesOf = Expando();

  List<Building> _towersInReach(Unit unit, AiView v) {
    final reach = unit.actionsLeft - 1 + (unit.combatCapability?.attackRange ?? 1);
    return [
      for (final b in v.knownEnemyTowers)
        if (_shoots(b) && b.position.manhattanDistance(unit.position) <= reach) b,
    ];
  }

  bool get _towerCapture => plan.advanced && AiExperiment.on('towerCapture');
  bool get _staging => plan.advanced && AiExperiment.on('staging');

  static bool _shoots(Building b) =>
      b.type == BuildingType.defensiveTower || b.type == BuildingType.flakTower || b.type == BuildingType.fortress;

  /// From this level on a siege unit leaves a tower alone: its hits hardly
  /// count against the tower's health (next logic).
  static const siegeUselessLevel = 15;

  /// The assault on [goal] goes in once this many fighters per shot of the
  /// towers covering it stand at the edge (next logic).
  static const assaultPerShot = 3;

  final Map<Position, bool> _ready = {};

  /// Enough of the army stands at the edge of the towers around [goal] (or
  /// nearly all of it): the assault may go in. Asked once per goal and turn.
  bool _assaultReady(AiView v, Position goal) => _ready[goal] ??= () {
        var shots = 0;
        for (final t in v.knownEnemyTowers) {
          if (t.position.manhattanDistance(goal) <= towerReachForStaging) shots += 1 + (t.level - 1) ~/ 7;
        }
        final near = v.army.where((u) => u.position.manhattanDistance(goal) <= towerReachForStaging + 4).length;
        return near >= assaultPerShot * shots || near >= 0.8 * v.army.length;
      }();

  /// Towers within this distance of the goal cover it (reach 5 plus research).
  static const towerReachForStaging = 7;

  void _hold(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = _view();
    // Only fight enemy units that wandered into my territory.
    if (plan.avoidTowers && _leaveTowerRange(unit, v)) return;
    final intruders = v.threatsNear(radius: 6);
    if (_engage(unit, intruders, const [])) return;
    if (plan.advanced && AiExperiment.on('strikeAll') && _engage(unit, v.enemyUnits, const [])) return;
    _stayNearCity(unit, v);
  }

  bool _retreatIfWeak(Unit unit, AiView v) {
    final cap = unit.combatCapability;
    if (cap == null || cap.currentHealth > cap.maxHealth * 0.35) return false;
    final city = v.nearestCity(unit.position);
    if (city == null) return false;
    final step = MapScan(s.state).stepToward(unit, city.position);
    if (step != null) s.move(unit.id, step);
    return true;
  }

  /// Attack the best target this unit can reach this turn. Returns true if it
  /// attacked.
  bool _engage(Unit unit, List<Unit> enemyUnits, List<Building> enemyBuildings,
      {MapScan? scan}) {
    final cap = unit.combatCapability;
    if (cap == null) return false;
    scan ??= MapScan(s.state);
    final reach = unit.actionsLeft - 1 + cap.attackRange;

    Position? bestTarget;
    var bestScore = -1e9;
    var onBuilding = false;
    final tac = _tac;
    final hitsAir = unit.spec.hitsAir;
    final ux = unit.position.x, uy = unit.position.y;
    // The best score wins; of equal ones the first in the list (the place is
    // compared, so the cells of a long list can be looked at in any order).
    var bestAt = -1;
    void consider(int i) {
      final e = enemyUnits[i];
      final d = (ux - e.position.x).abs() + (uy - e.position.y).abs();
      if (d > reach) return;
      if (!hitsAir && e.isAir) return; // e.g. aircraft (see CombatSystem.canHit)
      var score = tac != null
          ? tac.attackValue(unit, e)
          : 10.0 - (e.combatCapability?.currentHealth ?? 0) / 10;
      if (tac == null && e.combatCapability == null) score += 5;
      score -= d * 0.1;
      if (score > bestScore || (score == bestScore && i < bestAt)) {
        bestScore = score;
        bestAt = i;
        bestTarget = e.position;
        onBuilding = false;
      }
    }

    // A long list is looked at only near the unit (by grid cell). Enemies
    // out of reach are passed over before [consider] is called (most are).
    if (enemyUnits.length < 48) {
      for (var i = 0; i < enemyUnits.length; i++) {
        final p = enemyUnits[i].position;
        if ((ux - p.x).abs() + (uy - p.y).abs() > reach) continue;
        consider(i);
      }
    } else {
      final found = _gridOf(enemyUnits).cellsNear(ux, uy, reach);
      final cells = _UnitGrid._found;
      for (var c = 0; c < found; c++) {
        final list = cells[c];
        for (var k = 0; k < list.length; k++) {
          final i = list[k];
          final p = enemyUnits[i].position;
          if ((ux - p.x).abs() + (uy - p.y).abs() > reach) continue;
          consider(i);
        }
      }
    }
    final ranged = cap.attackRange > 1;
    for (var j = 0; j < enemyBuildings.length; j++) {
      final b = enemyBuildings[j];
      if (ranged && !unit.isSiege && b is! Wall) continue; // archers cannot capture
      final d = unit.position.manhattanDistance(b.position);
      if (d > reach) continue;
      var score = b.type == BuildingType.cityCenter ? 8.0 : (b is Wall ? 1.0 : 4.0);
      // Next logic: a tower is taken by any fighter that reaches it, however
      // high its level, and then fires for me; a ram only scratches a high one.
      if (_towerCapture && _shoots(b)) {
        if (unit.isSiege) {
          if (b.level >= siegeUselessLevel) continue;
        } else {
          score = 9.0;
        }
      }
      score -= d * 0.1;
      if (score > bestScore) {
        bestScore = score;
        bestTarget = b.position;
        onBuilding = b is! Wall;
      }
    }
    final target = bestTarget;
    if (target == null) return false;
    // On trial: a building is taken by walking in where the way is free, so
    // the fighter stands on it afterwards (a blow from next to it takes it
    // too, but leaves it empty for the next enemy that walks in).
    if (onBuilding && !unit.isSiege && cap.attackRange <= 1 && unit.canCapture &&
        AiExperiment.trial(s.playerId, 'walkIn') &&
        PathFinder.reachable(s.state, unit, unit.actionsLeft).containsKey(target) &&
        s.move(unit.id, target)) {
      _walkedIn.add(unit.id);
      return true;
    }

    final stand = tac != null && cap.attackRange > 1 && AiExperiment.on('kite')
        ? tac.standFor(unit, target, cap.attackRange, danger: scan.danger)
        : scan.tileToAttackFrom(unit, target, cap.attackRange);
    if (stand == null) return false;
    if (stand != unit.position && !s.move(unit.id, stand)) return false;
    return s.attack(unit.id, target);
  }

  /// Grids of the last lists of enemies looked at (the views of one turn
  /// share their lists while those enemies stay the same).
  final List<_GridSlot> _gridSlots = [_GridSlot(), _GridSlot(), _GridSlot(), _GridSlot()];
  var _gridNext = 0;

  _UnitGrid _gridOf(List<Unit> units) {
    final slots = _gridSlots;
    for (var i = 0; i < slots.length; i++) {
      final g = slots[i];
      if (identical(g.units, units)) return g.grid!;
    }
    // A hit replaces an enemy by one on the same tile: the grid holds places
    // and tiles only, so the last grid still holds for the new list.
    // (Up to four lists kept, the oldest one replaced first.)
    final last = slots[(_gridNext + 3) % 4];
    final lastUnits = last.units;
    final grid = lastUnits != null && _sameTiles(lastUnits, units) ? last.grid! : _UnitGrid(units);
    final slot = slots[_gridNext];
    slot.units = units;
    slot.grid = grid;
    _gridNext = (_gridNext + 1) % 4;
    return grid;
  }
}

/// A list of units and its grid (see [MilitaryModule._gridOf]).
final class _GridSlot {
  List<Unit>? units;
  _UnitGrid? grid;
}

/// Whether [now] holds units on the tiles of [before], place by place.
bool _sameTiles(List<Unit> before, List<Unit> now) {
  if (before.length != now.length) return false;
  final hint = ListChanges.between(before, now);
  for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
    final i = hint == null ? k : hint[k];
    final a = before[i], b = now[i];
    if (identical(a, b)) continue;
    if (a.position.x != b.position.x || a.position.y != b.position.y) return false;
  }
  return true;
}

/// The places of a list of units by grid cell.
class _UnitGrid {
  static const _size = 8;
  final Map<int, List<int>> _cells = {};

  _UnitGrid(List<Unit> units) {
    for (var i = 0; i < units.length; i++) {
      final p = units[i].position;
      (_cells[_cell(_of(p.x), _of(p.y))] ??= []).add(i);
    }
  }

  static int _of(int v) => v >= 0 ? v ~/ _size : -((-v - 1) ~/ _size) - 1;
  static int _cell(int cx, int cy) => (cx + 16384) * 32768 + (cy + 16384);

  /// The cells of the square around ([x], [y]) that holds every tile within
  /// [radius] steps, leaving out those wholly beyond reach: written to the
  /// first entries of [_found] (used again from call to call); returns how
  /// many.
  int cellsNear(int x, int y, int radius) {
    final out = _found;
    var n = 0;
    if (radius < 0) return 0;
    final x1 = _of(x + radius), y0 = _of(y - radius), y1 = _of(y + radius);
    for (var cx = _of(x - radius); cx <= x1; cx++) {
      final left = cx * _size, right = left + _size - 1;
      final nearX = x < left ? left - x : (x > right ? x - right : 0);
      for (var cy = y0; cy <= y1; cy++) {
        final top = cy * _size, bottom = top + _size - 1;
        final nearY = y < top ? top - y : (y > bottom ? y - bottom : 0);
        if (nearX + nearY > radius) continue;
        final list = _cells[_cell(cx, cy)];
        if (list == null) continue;
        if (n < out.length) {
          out[n] = list;
        } else {
          out.add(list);
        }
        n++;
      }
    }
    return n;
  }

  static final List<List<int>> _found = [];
}
