import 'dart:typed_data';

import '../../rules/movement_rules.dart';
import '../../rules/naval_rules.dart';
import '../../models/list_changes.dart';
import '../../models/game/game_state.dart';
import '../../models/buildings/building.dart';
import '../../models/map/tile_map.dart';
import '../../models/buildings/wall.dart';
import '../../models/combat/combat_system.dart';
import '../../models/map/position.dart';
import '../../models/research/player_research.dart';
import '../../models/units/unit.dart';
import '../../rules/combat_rules.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_levels.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart' show Posture;
import 'ai_view.dart';
import 'counter_picker.dart';
import 'carrier_module.dart';
import 'fleet_module.dart';
import 'cell_index.dart';
import 'event_response.dart';
import 'front_builder.dart';
import 'land_parts.dart';
import '../../rules/map_scan.dart';
import 'tactics.dart';
import 'unit_places.dart';
import '../../models/same_sort.dart';
import 'land_field.dart';

/// Army, commanders (barracks) and architects (towers): defend, attack or
/// hold depending on the phase.
class MilitaryModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  MilitaryModule(this.s, this.mem, this.plan);

  /// Whether the army is worth sending against a tower, worked out once per
  /// tower and turn (the army moves and strikes while it is asked).
  final Map<String, bool> _breakable = {};


  bool _canBreak(Building tower) => _breakable[tower.id] ??= _view().canBreak(tower);

  /// The same for [takenAnyway].
  final Map<String, bool> _anyway = {};

  /// A city centre does not shoot: with no tower covering it, the units that
  /// reach it lose nothing, so a player that plays to win hits it however many
  /// rounds the breach takes (the army only needs to do more than the repair).
  /// Public so that a test can ask.
  bool takenAnyway(Building b) => _anyway[b.id] ??= _takenAnyway(b);

  bool _takenAnyway(Building b) {
    if (b.type != BuildingType.cityCenter || !plan.profile.has(AiLevels.playsToWin) || !AiExperiment.on('openCity')) return false;
    final v = _view();
    return !v.inTowerRange(b.position) && v.roundsToBreach(b) != null;
  }

  void run() {
    _breakable.clear();
    _anyway.clear();
    _gathered.clear();
    _stack.clear();
    _lookoutsStrike();
    FrontBuilder(s, plan, skip: mem.homeBusy).run();
    final view = _view();
    // Commanders defend too when the city is under threat.
    final ids = [
      for (final u in view.army)
        if (u.type != UnitType.gasArtillery || (plan.profile.arsenal.usesGas && view.opponents.isNotEmpty)) u,
      // Carriers are not sent into the fight (see [CarrierModule]).
      for (final u in view.navy)
        if ((u.type != UnitType.missileSubmarine || FleetModule.canUseMissileSubmarine(view, plan)) &&
            !(u.spec.hangar > 0 && CarrierModule.commands(plan)))
          u,
      if (plan.phase == AiPhase.defend) ...view.unitsOf(UnitType.commander),
    ].map((u) => u.id).where((id) => !mem.drafted.contains(id)).toList();
    // Paratroopers belong to the airlift (they wait at the airfield for the
    // plane, and after a drop fight for its target), not to the army: with it
    // they walked into the towers of the city the plane could not reach.
    // "AI defends" drops nobody: there they are soldiers like the others.
    if (!plan.defendOnly) {
      final paras = {for (final u in view.unitsOf(UnitType.paratrooper)) u.id};
      ids.removeWhere(paras.contains);
    }
    // "AI defends": a loaded boat is on its way home (see [FleetModule]).
    if (plan.defendOnly) ids.removeWhere((id) => NavalRules.cargoOf(s.state, id).isNotEmpty);
    if (plan.wantsResearch && AiExperiment.on('library')) _guardLibrary(view, ids);
    if (AiExperiment.on('garrison')) _garrison(view, ids);
    if (plan.gathers && AiExperiment.on('allocate') && (plan.phase == AiPhase.defend || plan.phase == AiPhase.attack)) {
      _allocate(view, ids);
      return;
    }
    switch (plan.phase) {
      case AiPhase.defend:
        _command([for (final id in ids) (id, false, null)]);
      case AiPhase.attack:
      case AiPhase.found: // no city left: use the army to win one back
        _command([for (final id in ids) (id, true, null)]);
      default:
        for (final id in ids) {
          _hold(id);
        }
    }
  }

  /// With fog of war the army leaves the lookouts be. An enemy beside one is struck from its post, which it does not leave.
  void _lookoutsStrike() {
    if (!AiExperiment.onFor('lookoutStrike', s.playerId)) return;
    for (final id in mem.pickets.values) {
      final unit = _unit(id);
      if (unit == null || (unit.type == UnitType.gasArtillery && !plan.profile.arsenal.usesGas)) continue;
      final best = _bestStrike(unit);
      if (best != null) s.attack(id, best.position);
    }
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
    ]..sortSame((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
    final guards = candidates.take(libraryGuards).toList();
    if (guards.isEmpty) return;
    for (final g in guards) {
      ids.remove(g.id);
      var unit = _unit(g.id);
      if (unit == null || !unit.canMove) continue;
      if (unit.position.manhattanDistance(home) > 1) {
        // Walk back; onto the library tile if free (a unit on it blocks a capture).
        final occupied = CombatRules.unitPlacesAt(s.state.units, home.x, home.y)?.isNotEmpty ?? false;
        final path = occupied ? null : PathFinder.path(s.state, unit, home);
        var moved = false;
        final end = path == null ? null : MovementRules.legEnd(s.state, unit, path);
        if (end != null) moved = s.move(unit.id, end);
        if (!moved) {
          final step = MapScan(s.state).stepToward(unit, home, reserve: 0);
          if (step != null && step != unit.position) s.move(unit.id, step);
        }
        unit = _unit(g.id);
        if (unit == null || !unit.canAct) continue;
      }
      // Strike from where it stands.
      final best = _bestStrike(unit);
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
    // Who stands where as the units are now (before the towers are garrisoned), the last of a tile; looked up per city
    // that needs it, with the moves made here laid over it (a map of every unit cost more than the few questions).
    final units = s.state.units;
    final moved = <Position, Unit>{};
    Unit? standingOn(Position p) {
      final over = moved[p];
      if (over != null) return over;
      final places = CombatRules.unitPlacesAt(units, p.x, p.y);
      if (places == null) return null;
      var last = -1;
      for (final i in places) {
        if (i > last) last = i;
      }
      return last < 0 ? null : units[last];
    }

    if (AiExperiment.on('towerGarrison')) _garrisonTowers(view, ids, raiders, byId);
    for (final city in view.myCities) {
      final home = city.position;
      if (!raiders.any((e) => e.position.manhattanDistance(home) <= garrisonRadius)) continue;
      final on = standingOn(home);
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
                    u.type != UnitType.commander && u.position.manhattanDistance(home) <= 2 * MovementRules.maxReach(s.state, u))
              u,
        ]..sortSame((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
        Unit? onWay;
        List<Position>? onWayPath;
        for (final u in candidates) {
          final path = PathFinder.path(s.state, u, home);
          if (path == null || path.isEmpty) continue;
          if (!MovementRules.fitsNow(s.state, u, path)) {
            // There next turn: the way costs no more than two turns' worth.
            if (onWay == null && MovementRules.routeCost(s.state, u, path) <= 2 * MovementRules.maxReach(s.state, u)) {
              onWay = u;
              onWayPath = path;
            }
            continue;
          }
          if (s.move(u.id, home)) {
            guard = u.id;
            moved[home] = _unit(u.id)!;
            break;
          }
        }
        // None gets there this turn: the nearest sets out and is there next.
        if (guard == null && onWay != null) {
          final step = MovementRules.legEnd(s.state, onWay, onWayPath!);
          if (step != null && standingOn(step) == null && s.move(onWay.id, step)) {
            ids.remove(onWay.id);
            moved[step] = _unit(onWay.id)!;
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

  /// Towers fall by damage and are taken over from a breach by a melee unit,
  /// but never while one of my units stands on the tile: they are hit first.
  /// A tower (or fortress) of mine that an enemy fighter that can capture
  /// stands close to gets up to [towerGarrison] land fighters on its tile
  /// (the tower's defence bonus counts for up to fifty of them), the nearest
  /// that get there this turn; they strike from there. Taken out of [ids].
  void _garrisonTowers(AiView view, List<String> ids, List<Unit> raiders, Map<String, Unit> byId) {
    for (final tower in view.myBuildings) {
      if (tower.type != BuildingType.defensiveTower && tower.type != BuildingType.fortress) continue;
      final home = tower.position;
      if (!raiders.any((e) => e.position.manhattanDistance(home) <= towerGarrisonRadius)) continue;
      final onTile = s.state.units.where((u) => u.position == home && u.ownerID == s.playerId).length;
      final stay = [
        for (final u in s.state.units)
          if (u.position == home && u.ownerID == s.playerId && ids.contains(u.id)) u.id,
      ];
      for (final id in stay) {
        ids.remove(id);
        _strikeFromPlace(id);
      }
      var have = onTile;
      if (have >= towerGarrison) continue;
      final candidates = [
        for (final id in ids)
          if (byId[id] case final u?
              when u.isCombatUnit && u.canAct && !u.isNaval && !u.isAir && !u.isSiege &&
                  u.type != UnitType.commander && u.position.manhattanDistance(home) <= MovementRules.maxReach(s.state, u))
            u,
      ]..sortSame((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
      for (final u in candidates) {
        if (have >= towerGarrison) break;
        final path = PathFinder.path(s.state, u, home);
        if (path == null || path.isEmpty || !MovementRules.fitsNow(s.state, u, path)) continue;
        if (s.move(u.id, home)) {
          have++;
          ids.remove(u.id);
          _strikeFromPlace(u.id);
        }
      }
    }
  }

  /// How many fighters a threatened tower is garrisoned with, and how close
  /// (tiles) an enemy that can capture must be.
  static const towerGarrison = 4;
  static const towerGarrisonRadius = 6;

  /// [id] hits the most valuable enemy in reach without moving.
  void _strikeFromPlace(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final best = _bestStrike(unit);
    if (best != null) s.attack(unit.id, best.position);
  }

  /// The enemy unit [unit] hits best from where it stands (the first of the
  /// highest value), or null when none is in reach. Whether a tile can be
  /// attacked depends on the tile alone, so it is asked once per tile and not
  /// once per unit: a stack of a hundred units on one tile cost a hundred
  /// questions of a hundred units each.
  Unit? _bestStrike(Unit unit) {
    final cap = unit.combatCapability;
    if (cap == null || !unit.canAct) return null;
    final t = _focus;
    final state = s.state;
    final from = unit.position;
    Unit? best;
    var bestValue = 0.0;
    var lastKey = -1, lastOk = false;
    Map<int, bool>? known;
    final enemies = AiView(state, s.playerId).enemyUnits;
    for (var i = 0; i < enemies.length; i++) {
      final e = enemies[i];
      final p = e.position;
      if (!cap.canAttackAt(from, p)) continue;
      final key = (p.x + 16384) * 32768 + (p.y + 16384);
      final bool ok;
      if (key == lastKey) {
        ok = lastOk;
      } else {
        final seen = known ??= <int, bool>{};
        ok = seen[key] ??= CombatRules.canAttack(state, unit, p) && !_offLimits(state, p);
        lastKey = key;
        lastOk = ok;
      }
      if (!ok) continue;
      final value = t == null ? 1.0 : t.attackValue(unit, e);
      if (value > bestValue) {
        bestValue = value;
        best = e;
      }
    }
    return best;
  }

  /// "AI defends": whatever stands in an enemy building outside my land is left alone (see [CombatSession]).
  bool _offLimits(GameState state, Position p) =>
      !plan.mayTarget(state, s.playerId, p) && CombatRules.hostileBuildingAt(state, s.playerId, p) != null;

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
    final threats = plan.defendOnly ? view.homeThreats(7) : view.threatsNear(radius: 7);
    final byId = {for (final u in view.myUnits) u.id: u};
    final free = [for (final id in ids) if (byId[id] != null) byId[id]!];
    final goals = <String, Position>{};
    final groups = <(Position, double)>[];
    // The threats as numbers (where they stand, how strong), each strength
    // worked out once: the centre search asks every pair.
    var n = threats.length;
    final px = Int32List(n), py = Int32List(n);
    final strength = Float64List(n);
    final at = [...threats];
    for (var i = 0; i < n; i++) {
      final e = at[i];
      px[i] = e.position.x;
      py[i] = e.position.y;
      strength[i] = AiView.powerOf(view.state, e);
    }
    while (n > 0) {
      // The centre: the threat with the most strength around it.
      var centre = -1;
      var best = -1.0;
      for (var t = 0; t < n; t++) {
        var power = 0.0;
        final tx = px[t], ty = py[t];
        for (var e = 0; e < n; e++) {
          if ((px[e] - tx).abs() + (py[e] - ty).abs() <= clusterRadius) power += strength[e];
        }
        if (power > best) {
          best = power;
          centre = t;
        }
      }
      final c = at[centre].position;
      var kept = 0;
      for (var e = 0; e < n; e++) {
        if ((px[e] - c.x).abs() + (py[e] - c.y).abs() <= clusterRadius) continue;
        at[kept] = at[e];
        px[kept] = px[e];
        py[kept] = py[e];
        strength[kept++] = strength[e];
      }
      n = kept;
      groups.add((c, best));
    }
    for (final (centre, power) in groups) {
      final need = 1.6 * power;
      free.sortSame((a, b) => a.position.manhattanDistance(centre).compareTo(b.position.manhattanDistance(centre)));
      var have = 0.0;
      while (free.isNotEmpty && have < need) {
        final u = free.removeAt(0);
        goals[u.id] = centre;
        have += AiView.powerOf(view.state, u);
      }
    }
    final campaign = plan.phase == AiPhase.attack || plan.attackReady;
    final main = groups.isEmpty ? null : groups.first.$1;
    _command([
      for (final id in goals.keys) (id, false, goals[id]),
      for (final u in free)
        if (u.type == UnitType.commander) (u.id, false, null) else (u.id, campaign, campaign ? null : main),
    ]);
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

  /// The ids of the [units] that defend against [threats]: the units nearest to a threat first, until their strength is 1.6 times the
  /// threat's (the commander always defends). The arsenal concept (stage 1, 6.5): from `basic` ([weight] above 0) the threat is weighed by
  /// how well my unit types meet it and a defender by how well it meets the threat (`CounterPicker.matchupPower`); at `ArsenalSkill.none`
  /// ([weight] 0) the plain strengths, as before. Public so that a test can ask for the defenders of a state.
  static Set<String> defendersAgainst(AiView view, List<Unit> threats, List<Unit> units, {required double weight}) {
    final defenders = <String>{};
    if (threats.isEmpty) return defenders;
    final need = 1.6 *
        (weight == 0
            ? threats.fold(0.0, (a, u) => a + AiView.powerOf(view.state, u))
            : CounterPicker.matchupPower(view, threats, units, weight: weight));
    int distToThreat(Unit u) {
      var best = 1 << 30;
      for (var i = 0; i < threats.length; i++) {
        final d = threats[i].position.manhattanDistance(u.position);
        if (d < best) best = d;
      }
      return best;
    }

    // Each unit's distance is worked out once, not at every comparison of the
    // sort (the sort makes the same comparisons, so the same order).
    final keyed = [for (final u in units) (distToThreat(u), u)];
    keyed.sortSame((a, b) => a.$1.compareTo(b.$1));
    final sorted = [for (final k in keyed) k.$2];
    // The mix of the threat is read once, not for every defender (`matchupPowerOf` is `AiView.powerOf` at weight 0).
    final powerOf = CounterPicker.matchupPowerOf(view, threats, weight: weight);
    var have = 0.0;
    for (final u in sorted) {
      if (have >= need && u.type != UnitType.commander) continue;
      defenders.add(u.id);
      have += powerOf(u);
    }
    return defenders;
  }

  void _allocate(AiView view, List<String> ids) {
    if (plan.allFronts && AiExperiment.on('concentrate')) {
      _allocateGroups(view, ids);
      return;
    }
    final threats = plan.defendOnly ? view.homeThreats(7) : view.threatsNear(radius: 7);
    final byId = {for (final u in view.myUnits) u.id: u};
    final units = [for (final id in ids) if (byId[id] != null) byId[id]!];
    final defenders = defendersAgainst(view, threats, units, weight: plan.profile.arsenal.counterWeight);
    final campaign = plan.phase == AiPhase.attack || plan.attackReady;
    _command([
      for (final u in units)
        if (defenders.contains(u.id)) (u.id, false, null),
      // Without a campaign the rest defends as well: whoever can strike first should.
      for (final u in units)
        if (!defenders.contains(u.id) && u.type != UnitType.commander) (u.id, campaign, null),
    ]);
    _evadeAll(ids);
  }

  /// Improved logic: when no enemy moves before my next turn, a unit that
  /// could not strike closes in on the nearest enemy fighter (out of tower
  /// reach), so that it strikes first next turn. True if it moved.
  bool _charge(Unit unit, AiView v) {
    final t = _focus;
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
      if (unit == null || !unit.canAct || unit.isNaval) continue;
      if (!plan.fullTactics) return;
      final step = _tac.evade(unit, view.nearestCity(unit.position)?.position);
      if (step != null) s.move(unit.id, step);
    }
  }

  Tactics? _tactics;
  int _tacticsUnits = -1;

  /// The battlefield arithmetic, rebuilt when units died or appeared since it
  /// was made. Every level uses it to keep single units out of a stronger
  /// group's reach; how much more depends on its tactics (see [_focus]).
  Tactics get _tac {
    var t = _tactics;
    if (t == null || _tacticsUnits != s.state.units.length) {
      t = _tactics = Tactics(s.state, s.playerId, turnOrder: plan.fullTactics);
      _tacticsUnits = s.state.units.length;
    }
    return t;
  }

  /// The arithmetic for focused fire and closing in (standard tactics and up);
  /// null when the units simply hit the nearest enemy.
  Tactics? get _focus => plan.focusedFire ? _tac : null;

  /// The improved logic does not walk single units into the reach of a
  /// stronger enemy group (see [Tactics.safeAdvance]).
  Position? _guard(Unit unit, Position? step, Position goal) {
    if (step == null || !AiExperiment.on('guard')) return step;
    return _tac.safeAdvance(unit, step, goal);
  }

  /// A view is worked out from the state alone, so the last one is used
  /// again as long as no command has changed the state since.
  AiView? _lastView;

  AiView _view() {
    final last = _lastView;
    if (last != null && identical(last.state, s.state)) return last;
    return _lastView = AiView(s.state, s.playerId);
  }

  Unit? _unit(String id) => UnitPlaces.find(s.state.units, id);

  void _stayNearCity(Unit unit, AiView v) {
    final city = v.nearestCity(unit.position);
    if (city == null) return;
    // A city centre garrisons up to 50 units with +2 defence a level: at the
    // front, the idle soldiers stand on its tile (units there are hit first).
    // At war the garrison stands even while the posture is calm (under fog the
    // enemy is seen only when it is at the gates) and a little further from
    // the enemy. Measured against the network under fog (500 rounds, 16
    // games): cities held 47.6 % against 41.1 %, players out 5 against 8.
    final front = v.opponents.isNotEmpty
        ? v.citySafety(city) < 30
        : plan.posture != Posture.calm && v.citySafety(city) < 20;
    if (front && CombatRules.isMeleeCapturer(unit) && !unit.isSiege) {
      if (unit.position == city.position) return;
      var there = 0;
      for (final u in s.state.units) {
        if (u.ownerID == s.playerId && u.isCombatUnit && u.position == city.position) there++;
      }
      if (there < 40 && unit.position.manhattanDistance(city.position) <= 6) {
        final step = MapScan(s.state).stepToward(unit, city.position);
        if (step != null) s.move(unit.id, step);
        return;
      }
    }
    if (unit.position.manhattanDistance(city.position) > 3) {
      final step = MapScan(s.state).stepToward(unit, city.position);
      if (step != null) s.move(unit.id, step);
    }
  }

  // ---- army behaviour --------------------------------------------------------

  // ---- stacks -----------------------------------------------------------------

  /// Armies march in stacks: units of one kind on one tile. What the first of
  /// a stack did with the same order (march there, or stay) the others do
  /// too, without deciding again ('stackMarch'). Where each went, by what its
  /// decision is made of; its own tile: it stayed.
  final _stack = <(int, int, int, int, int, int, bool, Position?), Position>{};

  /// Set by a strike: what was decided before no longer holds.
  bool _struck = false;

  /// Carries out the orders (unit, whether it attacks or else defends, the goal of its defence) one after the other.
  /// Units of a stack that follow one another and march off are moved together ([AgentSession.moveAlike]).
  void _command(List<(String, bool, Position?)> orders) {
    for (var i = 0; i < orders.length; i++) {
      final (id, attack, goal) = orders[i];
      final unit = _unit(id);
      if (unit == null) continue;
      if (!unit.canAct) {
        if (unit.canMove) _walkOn(unit, attack ? plan.campaignTarget : goal);
        continue;
      }
      final key = _stackKey(unit, attack, goal);
      if (key == null) {
        attack ? _attackAlone(id) : _defendAlone(id, goal);
        continue;
      }
      final from = unit.position;
      final to = _stack[key];
      if (to == from) continue;
      if (to != null) {
        final mates = [id];
        for (var j = i + 1; j < orders.length; j++) {
          final (other, otherAttack, otherGoal) = orders[j];
          final mate = _unit(other);
          if (mate == null || mate.position != from || !mate.canAct || _stackKey(mate, otherAttack, otherGoal) != key) break;
          mates.add(other);
        }
        final moved = s.moveAlike(mates, to);
        if (moved > 0) {
          i += moved - 1;
          continue;
        }
      }
      _struck = false;
      attack ? _attackAlone(id) : _defendAlone(id, goal);
      final after = _unit(id);
      if (!_struck && after != null) _stack[key] = after.position;
    }
  }

  static const _walkOnClear = 12;

  /// The last half point of [unit] takes it on towards [goal] (own land only reaches that far).
  void _walkOn(Unit unit, Position? goal) {
    if (goal == null || unit.isNaval || unit.isAir) return;
    final cap = unit.combatCapability;
    if (cap == null || cap.currentHealth <= cap.maxHealth * retreatBelow) return;
    final v = _view();
    // Only a march far from any fight: near the enemy where to stand is decided with whole actions.
    bool near(Position p) => p.manhattanDistance(unit.position) <= _walkOnClear;
    if (v.visibleEnemyUnits.any((e) => near(e.position)) || v.knownEnemyTowers.any((t) => near(t.position))) return;
    final step = _advanceScan(v).stepToward(unit, goal);
    if (step != null && step != unit.position) s.move(unit.id, step);
  }

  /// What the decision of [unit] for an order is made of, or null when it is to decide for itself: a weak unit
  /// retreats, so it is not copied.
  (int, int, int, int, int, int, bool, Position?)? _stackKey(Unit unit, bool attack, Position? goal) {
    final cap = unit.combatCapability;
    if (cap == null ||
        cap.currentHealth <= cap.maxHealth * retreatBelow ||
        !AiExperiment.on('stackMarch') ||
        AiExperiment.eachUnit.contains(s.playerId)) {
      return null;
    }
    final from = unit.position;
    return (from.x, from.y, unit.type.index, unit.moveHalves, MovementRules.reachBudget(s.state, unit), cap.attackRange,
        attack, goal);
  }

  void _defendAlone(String id, Position? goalAt) {
    var unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = _view();
    if (_retreatIfWeak(unit, v)) return;
    final threats = _hittable(plan.defendOnly ? v.homeThreats(7) : v.threatsNear(), unit);
    if (_engage(unit, threats, const [])) return;
    if (plan.defendOnly) {
      _holdGround(unit, v, threats.isEmpty ? null : goalAt ?? threats.first.position);
      return;
    } else {
      // Improved logic: a strike costs nothing in return, so whoever is in
      // reach is hit, near my cities or not (and an enemy building taken).
      if (plan.focusedFire &&
          AiExperiment.on('strikeAll') &&
          _engage(unit, v.enemyUnits, _strikeBuildings(v))) {
        return;
      }
      if (_strikeBeside(unit, v)) return;
      // Standing opposite a weaker army: shoot at whatever is in reach.
      final (others, othersStrength) = _fightersInSight(v);
      if (others.isNotEmpty &&
          v.armyPower > 1.3 * othersStrength &&
          _engage(unit, others, const [])) {
        return;
      }
      if (_charge(unit, v)) return;
    }
    if (threats.isNotEmpty) {
      // Improved logic: the group of attackers it was sent against (see [_allocateGroups]).
      final goal = goalAt ?? threats.first.position;
      var raw = MapScan(s.state).stepToward(unit, goal, reserve: 0);
      // Next logic: no way leads onto the enemy's own tile, and the fallback
      // (any nearer tile) gets stuck behind a mountain range; then the unit
      // heads for a free tile next to it instead of staying where it is.
      if (raw == null && goalAt != null && AiExperiment.on('rally')) {
        final rally = _rallyBy(goal);
        if (rally != goal) raw = MapScan(s.state).stepToward(unit, rally, reserve: 0);
      }
      final step = _guard(unit, raw, goal);
      if (step != null && step != unit.position) s.move(unit.id, step);
    }
  }

  /// "AI defends", after the intruders in reach: take an enemy building that stands on my land, else hit back from where it
  /// stands, else walk to [goal] or home. A unit away from home leaves first and strikes only when it cannot move, so that it
  /// does not stay to fight out there.
  void _holdGround(Unit unit, AiView v, Position? goal) {
    final intruding = [
      for (final b in v.enemyBuildings)
        if (b is! Wall && plan.mayTarget(s.state, s.playerId, b.position)) b,
    ];
    if (intruding.isNotEmpty && _engage(unit, const [], intruding)) return;
    bool strike(Unit u) {
      final best = _bestStrike(u);
      if (best == null) return false;
      // A strike: its stack does not copy this one.
      _struck = true;
      _stack.clear();
      return s.attack(u.id, best.position);
    }

    final atHome = plan.mayTarget(s.state, s.playerId, unit.position) ||
        v.myBuildings.any((b) => b.position.manhattanDistance(unit.position) <= _homeRadius);
    if (atHome && strike(unit)) return;
    final from = unit.position;
    if (goal == null) {
      _stayNearCity(unit, v);
    } else {
      var raw = MapScan(s.state).stepToward(unit, goal, reserve: 0);
      if (raw == null && AiExperiment.on('rally')) {
        final rally = _rallyBy(goal);
        if (rally != goal) raw = MapScan(s.state).stepToward(unit, rally, reserve: 0);
      }
      final step = _guard(unit, raw, goal);
      if (step != null && step != from) s.move(unit.id, step);
    }
    final after = _unit(unit.id);
    if (!atHome && after != null && after.position == from) strike(after);
  }

  /// How far from my buildings "AI defends" still counts as home.
  static const _homeRadius = 7;

  /// The enemy buildings that are not walls, as a list of their own, kept per
  /// list of enemy buildings (every unit asks for it).
  List<Building> _strikeBuildings(AiView v) {
    final all = v.enemyBuildings;
    if (!identical(all, _strikeFrom)) {
      _strikeFrom = all;
      _strikeList = [for (final b in all) if (b is! Wall) b];
    }
    return _strikeList;
  }

  List<Building>? _strikeFrom;
  List<Building> _strikeList = const [];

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
    if (last != null) {
      if (identical(last.$1, seen)) return (last.$2, last.$3);
      // The same units (a command of mine moved nobody in sight) under the
      // same research: the same fighters and strength.
      final before = last.$1;
      if (identical(last.$4, v.state.research) && before.length == seen.length) {
        var same = true;
        for (var i = 0, n = seen.length; i < n; i++) {
          if (!identical(before[i], seen[i])) {
            same = false;
            break;
          }
        }
        if (same) {
          _fighters = (seen, last.$2, last.$3, last.$4);
          return (last.$2, last.$3);
        }
      }
    }
    final others = <Unit>[];
    var strength = 0.0;
    for (var i = 0; i < seen.length; i++) {
      final u = seen[i];
      if (!u.isCombatUnit) continue;
      others.add(u);
      strength = strength + AiView.powerOf(v.state, u);
    }
    _fighters = (seen, others, strength, v.state.research);
    return (others, strength);
  }

  (List<Unit>, List<Unit>, double, Map<String, PlayerResearch>)? _fighters;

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
      if (p == unit.position || v.inTowerRange(p)) return;
      final d = p.manhattanDistance(unit.position);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    });
    if (best == null) return false;
    return s.move(unit.id, best!);
  }

  void _attackAlone(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = _view();
    // A siege unit within reach of a tower its army can break fires on, hurt or
    // not: its attack does not shrink with its health.
    if (!(_breachFirst && _firesOnTower(unit, v)) && _retreatIfWeak(unit, v)) return;
    final scan = _advanceScan(v);
    // Next logic: a tower in breach (below a quarter of its health) within
    // reach is taken at once by a melee unit (it fires for me then) rather
    // than fled from; towers do not fall by touch any more.
    if (_towerCapture && CombatRules.isMeleeCapturer(unit) && _engage(unit, const [], _towersInBreach(unit, v))) return;
    // Already inside tower reach with too small an army: pull back first.
    if (plan.avoidTowers && _leaveTowerRange(unit, v)) return;
    final owner = plan.targetOwner;
    final campaign = plan.campaignTarget;
    final target = owner == null
        ? null
        : (campaign != null && _campaignStands(v.enemyBuildings, campaign, owner))
            ? campaign
            : v.attackTargetOf(owner, unit.position);
    // With a wall in the way the whole army works on one breach instead of
    // chipping at random walls.
    final (breach, buildings) = _breachTargets(v);
    if (_engage(unit, v.enemyUnits, buildings, scan: scan)) return;
    if (_strikeBeside(unit, v)) return;
    // No city of the rival can be reached by land; walking toward
    // one only leads to the shore, back and forth, for hundreds of rounds.
    if (plan.landShut) {
      _stayNearCity(unit, v);
      return;
    }
    // Towers fall by damage: siege and ranged units work on the towers they
    // can break, melee units take the ones in breach and otherwise wait
    // outside the reach of the towers the siege is opening.
    // City centres fall by damage as well (nobody walks in): the same goal
    // logic for them whatever the level.
    if (_breachFirst || v.enemyCities.isNotEmpty) {
      final tower = _towerGoal(unit, v);
      if (tower != null) {
        final breached = CombatRules.inBreach(tower);
        final range = CombatRules.isMeleeCapturer(unit) ? 1 : (unit.combatCapability?.attackRange ?? 1);
        final step = _guard(unit, scan.stepToAttack(unit, tower.position, range), tower.position);
        if (step != null) {
          if (!breached && v.inTowerRange(step) && !v.inTowerRange(unit.position) && !_siegeGathered(v, tower)) {
            return;
          }
          if (step != unit.position) s.move(unit.id, step);
          return;
        }
      }
    }
    final goal = breach?.position ?? target;
    if (goal != null) {
      // A building is taken by walking in (or by melee), so head for the
      // building itself; only units are fought from a distance.
      final onlyBuilding = !_anyUnitAt(v.enemyUnits, goal);
      final range = (onlyBuilding && breach == null)
          ? 0
          : (unit.combatCapability?.attackRange ?? 1);
      final step = _guard(
          unit,
          scan.stepToAttack(unit, goal, range,
              noRoute: (plain) => landStep(unit, goal, plain)),
          goal);
      if (step != null && _breachFirst && _waitsForSiege(unit) && v.inTowerRange(step) && !v.inTowerRange(unit.position) && _holdForSiege(v, step)) {
        return;
      }
      // Next logic: the army gathers at the edge of the towers' reach and goes
      // in together; one by one, each tower shot a unit before any reached it.
      if (step != null && _staging && v.inTowerRange(step) && !v.inTowerRange(unit.position) && !_assaultReady(v, goal)) {
        return;
      }
      if (step != null && step != unit.position) s.move(unit.id, step);
    }
  }

  /// The wall the army breaks through (null: none in sight) and the buildings an attack looks at then: the enemy's without
  /// the other walls. Every unit asks, so both are kept per list of enemy buildings and breach.
  (Building?, List<Building>) _breachTargets(AiView v) {
    final id = plan.breachId;
    if (id == null) return (null, v.enemyBuildings);
    final all = v.enemyBuildings;
    if (!identical(all, _targetsFrom) || id != _targetsBreach) {
      final breach = all.where((b) => b.id == id).firstOrNull;
      _targets = (breach, breach == null ? all : [...all.where((b) => b is! Wall), breach]);
      _targetsFrom = all;
      _targetsBreach = id;
    }
    return _targets;
  }

  List<Building>? _targetsFrom;
  String? _targetsBreach;
  (Building?, List<Building>) _targets = (null, const []);

  /// The hunt over the water (on trial, see HuntModule): [id], put ashore by
  /// the rival's city, fights what is in reach or makes for [goal].
  void strike(String id, Position goal) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = _view();
    if (unit.type == UnitType.gasArtillery && (!plan.profile.arsenal.usesGas || v.opponents.isEmpty)) return;
    final scan = MapScan(s.state);
    if (_engage(unit, v.enemyUnits, v.enemyBuildings, scan: scan)) return;
    final range = _anyUnitAt(v.enemyUnits, goal) ? (unit.combatCapability?.attackRange ?? 1) : 0;
    final step = scan.stepToAttack(unit, goal, range);
    if (step != null && step != unit.position) s.move(unit.id, step);
  }

  /// [_anyAt] for the campaign target, which every unit asks: kept for the last list, place and owner.
  bool _campaignStands(List<Building> buildings, Position p, String owner) {
    final last = _campaign;
    if (last != null && identical(last.$1, buildings) && last.$2 == p && last.$3 == owner) return last.$4;
    final stands = _anyAt(buildings, p, owner);
    _campaign = (buildings, p, owner, stands);
    return stands;
  }

  (List<Building>, Position, String, bool)? _campaign;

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

  /// Whether one of my melee units that can take [tower] over is within a
  /// few moves of it.
  bool _meleeNear(Building tower) {
    for (final u in s.state.units) {
      if (u.ownerID == s.playerId && CombatRules.isMeleeCapturer(u) && u.position.manhattanDistance(tower.position) <= 3 * MovementRules.fullReach(s.state, u)) {
        return true;
      }
    }
    return false;
  }

  /// Whether [unit], a siege or ranged unit, can hit a tower of the enemy
  /// this turn that the army is out to break.
  bool _firesOnTower(Unit unit, AiView v) {
    if (CombatRules.isMeleeCapturer(unit)) return false;
    final range = unit.combatCapability?.attackRange ?? 1;
    for (final t in v.enemyTowers) {
      if (_inStrikeReach(unit, t.position, range) && v.knowsTower(t) && !CombatRules.inBreach(t) && _canBreak(t)) {
        return true;
      }
    }
    return false;
  }

  final Map<String, bool> _gathered = {};

  bool _siegeGathered(AiView v, Building tower) => _gathered[tower.id] ??= v.siegeGathered(tower);

  bool get _breachFirst => plan.allFronts && AiExperiment.on('breachSiege');

  /// Melee units that wait for the siege to open a tower (siege, ranged units,
  /// ships and aircraft work on it).
  bool _waitsForSiege(Unit unit) => CombatRules.isMeleeCapturer(unit) && !unit.isSiege;

  /// Whether [step] lies in the reach of a tower that my siege units are
  /// about to open (the tower can be broken, and by the siege units alone):
  /// a melee unit does not walk in before it is in breach.
  bool _holdForSiege(AiView v, Position step) {
    for (final t in v.enemyTowers) {
      if (t.position.manhattanDistance(step) > v.towerRangeOf(t)) continue;
      if (!v.knowsTower(t) || CombatRules.inBreach(t)) continue;
      if (_canBreak(t) && v.siegeOpens(t)) return true;
    }
    return false;
  }

  /// The tower [unit] works on this turn, or null: a siege or ranged unit
  /// goes for the nearest tower its army can break (not one in breach when
  /// melee units are near to take it), a melee unit for the nearest one in
  /// breach.
  Building? _towerGoal(Unit unit, AiView v) {
    final melee = CombatRules.isMeleeCapturer(unit);
    Building? best;
    var bestD = 1 << 30;
    void look(List<Building> list, {bool towers = false}) {
      for (var i = 0; i < list.length; i++) {
        final t = list[i];
        final d = t.position.manhattanDistance(unit.position);
        if (d > towerGoalRadius || d >= bestD) continue;
        if (towers && !v.knowsTower(t)) continue;
        if (CombatRules.inBreach(t)) {
          if (!melee) continue;
        } else if (melee || !_canBreak(t)) {
          continue;
        }
        best = t;
        bestD = d;
      }
    }

    if (_breachFirst) look(v.enemyTowers, towers: true);
    look(v.enemyCities);
    return best;
  }

  /// How far (tiles) a unit looks for a tower to work on.
  static const towerGoalRadius = 18;

  /// The enemy towers and fortresses within [unit]'s reach that are in
  /// breach: the ones a melee unit can take over now.
  List<Building> _towersInBreach(Unit unit, AiView v) {
    final range = unit.combatCapability?.attackRange ?? 1;
    // The ones in breach are the same for every unit: listed once per list of
    // enemy buildings (a few of the many walls and houses), in its order.
    final all = v.enemyBuildings;
    if (!identical(all, _breachFrom)) {
      _breachFrom = all;
      _breachList = [
        for (final b in all)
          if (b.type != BuildingType.flakTower && CombatRules.fallsByDamage(b) && CombatRules.inBreach(b)) b,
      ];
    }
    final inBreach = _breachList;
    if (inBreach.isEmpty) return const <Building>[];
    return [
      for (final b in inBreach)
        if (_inStrikeReach(unit, b.position, range)) b,
    ];
  }

  /// Whether [unit] gets at [target] with [range] this turn, one point held back to strike: the tiles of other than own land first,
  /// farther only where the way over its own land really leads within range.
  bool _inStrikeReach(Unit unit, Position target, int range) {
    final d = unit.position.manhattanDistance(target);
    if (d <= MovementRules.reachBudget(s.state, unit, reserve: 1) + range) return true;
    return d <= MovementRules.maxReach(s.state, unit, reserve: 1) + range && _overOwnLand(unit, target, range);
  }

  bool _overOwnLand(Unit unit, Position target, int range) {
    for (final p in PathFinder.reachable(s.state, unit, unit.actionsLeft - 1).keys) {
      if (p.manhattanDistance(target) <= range) return true;
    }
    return false;
  }

  List<Building>? _breachFrom;
  List<Building> _breachList = const [];

  bool get _towerCapture => AiExperiment.on('towerCapture');
  bool get _staging => plan.gathers && AiExperiment.on('staging');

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
    final intruders = plan.defendOnly ? v.homeThreats(6) : v.threatsNear(radius: 6);
    if (_engage(unit, intruders, const [])) return;
    if (plan.defendOnly) {
      _holdGround(unit, v, null);
      return;
    } else if (plan.focusedFire && AiExperiment.on('strikeAll') && _engage(unit, v.enemyUnits, const [])) {
      return;
    }
    if (_strikeBeside(unit, v)) return;
    _stayNearCity(unit, v);
  }

  /// Basic tactics: an enemy that stands beside [unit] is struck wherever that is, not only near my buildings. First whom
  /// it hits from its tile: a better target further back may have no free tile to strike it from. From standard tactics on
  /// every enemy in reach is struck anyway.
  bool _strikeBeside(Unit unit, AiView v) {
    if (plan.focusedFire || !AiExperiment.onFor('strikeBeside', s.playerId)) return false;
    final cap = unit.combatCapability;
    if (cap == null) return false;
    final beside = <Unit>[], atHand = <Unit>[];
    for (final e in v.enemyUnits) {
      final d = e.position.manhattanDistance(unit.position);
      if (d > besideTiles) continue;
      beside.add(e);
      if (d <= cap.attackRange) atHand.add(e);
    }
    if (beside.isEmpty) return false;
    final city = v.nearestCity(unit.position);
    if (city != null && cap.currentHealth <= cap.maxHealth * retreatBelow) return false; // it goes home
    if (atHand.isNotEmpty && _engage(unit, atHand, const [])) return true;
    // Nobody is lured off a city, or into the reach of a tower.
    if (city?.position == unit.position) return false;
    return _engage(unit, beside, const [], scan: MapScan(s.state, danger: v.inDanger));
  }

  /// How near an enemy stands "beside" a unit (see [_strikeBeside]).
  static const besideTiles = 2;

  /// Below this share of its health a unit goes back to a city.
  static const retreatBelow = 0.35;

  bool _retreatIfWeak(Unit unit, AiView v) {
    final cap = unit.combatCapability;
    if (cap == null || cap.currentHealth > cap.maxHealth * retreatBelow) return false;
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
    // [reach] is as far as it can be over own land; past [near] the way is looked at.
    final open = MovementRules.reachBudget(s.state, unit, reserve: 1) + cap.attackRange;
    final reach = MovementRules.maxReach(s.state, unit, reserve: 1) + cap.attackRange;

    Position? bestTarget;
    var bestScore = -1e9;
    final tac = _focus;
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
      if (d > open && !_overOwnLand(unit, e.position, cap.attackRange)) return;
      var score = tac != null
          ? tac.attackValue(unit, e)
          : 10.0 - (e.combatCapability?.currentHealth ?? 0) / 10;
      if (tac == null && e.combatCapability == null) score += 5;
      score -= d * 0.1;
      score += EventResponse.targetBonus(s.state, s.playerId, e);
      if (score > bestScore || (score == bestScore && i < bestAt)) {
        bestScore = score;
        bestAt = i;
        bestTarget = e.position;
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
      final grid = _gridOf(enemyUnits);
      final found = grid.cellsNear(ux, uy, reach);
      final cells = _UnitGrid._found, start = grid.start, items = grid.items;
      for (var c = 0; c < found; c++) {
        final slot = cells[c];
        for (var k = start[slot], end = start[slot + 1]; k < end; k++) {
          final i = items[k];
          final p = enemyUnits[i].position;
          if ((ux - p.x).abs() + (uy - p.y).abs() > reach) continue;
          consider(i);
        }
      }
    }
    final ranged = cap.attackRange > 1;
    // A long list of buildings (asked for again and again) is passed over by
    // the numbers of their places: most are out of reach.
    final places = _placesOf(enemyBuildings);
    final buildingCount = enemyBuildings.length;
    // (Those within reach are picked in a loop of their own, small enough to
    // keep its numbers in registers; the others are not looked at again.)
    // By grid cell, so not in list order: of equal scores the first in the list wins, by its place.
    final candidates = places == null ? buildingCount : _withinReach(places, ux, uy, reach);
    final near = _nearBuf;
    var bestBuilding = -1;
    for (var q = 0; q < candidates; q++) {
      final j = places == null ? q : near[q];
      final b = enemyBuildings[j];
      if (ranged && !unit.isSiege && b is! Wall && !CombatRules.fallsByDamage(b)) continue; // archers cannot capture
      final d = unit.position.manhattanDistance(b.position);
      if (d > reach || d > open && !_overOwnLand(unit, b.position, cap.attackRange)) continue;
      var score = b.type == BuildingType.cityCenter ? 8.0 : (b is Wall ? 1.0 : 4.0);
      // Towers fall by damage. A tower in breach is taken by a
      // melee unit that reaches it (it fires for me then); one that is not
      // is only worth hitting when the army can bring it down within a few
      // rounds, else the units would only be shot at (docs/tower-breach.md).
      if (CombatRules.fallsByDamage(b)) {
        if (CombatRules.inBreach(b)) {
          if (CombatRules.isMeleeCapturer(unit)) {
            score = 9.0;
          } else if (!unit.isSiege && !unit.isAir) {
            continue;
          } else if (_breachFirst && _meleeNear(b)) {
            continue; // a melee unit takes it over (levels halved) rather than losing it
          } else {
            score = 8.0;
          }
        } else if (b.type == BuildingType.flakTower) {
          score = 2.0;
        } else if (!_canBreak(b) && !takenAnyway(b)) {
          continue;
        } else {
          score = unit.isSiege || ranged ? 9.0 : 5.0;
        }
      }
      score -= d * 0.1;
      if (score > bestScore || (score == bestScore && j < bestBuilding)) {
        bestScore = score;
        bestTarget = b.position;
        bestBuilding = j;
      }
    }
    final target = bestTarget;
    if (target == null) return false;

    final stand = tac != null && plan.fullTactics && cap.attackRange > 1 && AiExperiment.on('kite')
        ? tac.standFor(unit, target, cap.attackRange, danger: scan.danger)
        : scan.tileToAttackFrom(unit, target, cap.attackRange);
    if (stand == null) return false;
    if (stand != unit.position && !s.move(unit.id, stand)) return false;
    _struck = true;
    _stack.clear();
    return s.attack(unit.id, target);
  }

  /// The places of the buildings of a list as numbers, for the list asked
  /// for last, once it has been asked for twice in a row (short lists and
  /// lists made for one question are not worth it): null otherwise.
  _Places? _placesOf(List<Building> list) {
    if (list.length < 32) return null;
    final kept = _keptPlaces;
    if (kept != null && identical(kept.list, list)) return kept;
    if (!identical(_placesAsked, list)) {
      _placesAsked = list;
      return null;
    }
    final n = list.length;
    final xs = Int32List(n), ys = Int32List(n);
    for (var i = 0; i < n; i++) {
      final p = list[i].position;
      xs[i] = p.x;
      ys[i] = p.y;
    }
    return _keptPlaces = _Places(list, xs, ys);
  }

  _Places? _keptPlaces;
  List<Building>? _placesAsked;

  /// The places in the list (in [_nearBuf], by grid cell; how many) of the buildings of [places] within [reach] of
  /// (x, y): only the cells that reach are looked at, not every building.
  static int _withinReach(_Places places, int x, int y, int reach) {
    final xs = places.xs, ys = places.ys, grid = places.grid;
    var out = _nearBuf;
    if (out.length < xs.length) out = _nearBuf = Int32List(xs.length * 2);
    final cells = grid.cellsNear(x, y, reach);
    final slots = _UnitGrid._found, start = grid.start, items = grid.items;
    var found = 0;
    for (var c = 0; c < cells; c++) {
      final slot = slots[c];
      for (var k = start[slot], end = start[slot + 1]; k < end; k++) {
        final j = items[k];
        if ((xs[j] - x).abs() + (ys[j] - y).abs() <= reach) out[found++] = j;
      }
    }
    return found;
  }

  static Int32List _nearBuf = Int32List(256);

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
  /// When the route search gives up (a long way
  /// round a river or a lake), the tile within reach this turn that is
  /// nearest [goal] by land. The plain step toward the goal led into the
  /// shore, and the army walked to and fro there for hundreds of rounds.
  ///
  /// Null: [plain], the step straight toward the goal, is as good. It is not
  /// when it leads away from the goal by land, however short the way round:
  /// the unit would take the land step back next round, and so on for ever.
  /// Public so that a test can ask.
  Position? landStep(Unit unit, Position goal, Position? plain) {
    final field = _landField(goal, unit.position);
    final here = field?[LandField.tileKey(unit.position)];
    if (field == null || here == null) return null;
    final back = AiExperiment.on('noStepBack') &&
        !AiExperiment.stepBack.contains(s.playerId) &&
        plain != null &&
        (field[LandField.tileKey(plain)] ?? here) > here;
    // Only a long way round by land (water in between); walls and units in
    // the way are the plain step's business (it walks up to them and fights).
    if (!back && here <= unit.position.manhattanDistance(goal) * 1.4 + 6) return null;
    Position? best;
    var bestD = here;
    PathFinder.reachable(s.state, unit, unit.actionsLeft).forEach((p, cost) {
      if (p == unit.position) return;
      final d = field[LandField.tileKey(p)];
      if (d != null && d < bestD) {
        bestD = d;
        best = p;
      }
    });
    // No tile nearer by land in reach: better to stay than to step back.
    return best ?? (back ? unit.position : null);
  }

  /// Land distances to a goal, per round (the map and the goal the same).
  static final Map<int, _Field> _fields = {};
  static int _fieldsTurn = -1;
  static Object? _fieldsMap;

  /// The distances to [goal] for a unit at [from]; null when no way by land leads from there, and the unit is in none.
  LandField? _landField(Position goal, Position from) {
    if (_fieldsTurn != s.state.turn || !identical(_fieldsMap, s.state.map)) {
      _fields.clear();
      _fieldsTurn = s.state.turn;
      _fieldsMap = s.state.map;
    }
    final key = LandField.tileKey(goal);
    final known = _fields[key];
    if (known != null) {
      // Not worked out yet: whoever asked so far had no way, and one more without is not in it either.
      var field = known.field;
      if (field == null && !(identical(known.dams, _searchDams) && _parts.cutOff(known.map, known.dams, from, goal))) {
        field = known.field = _workOut(known);
      }
      if (field != null && field.containsKey(LandField.tileKey(from))) return field;
    }
    final reach = goal.manhattanDistance(from) + 40;
    final radius = reach < 60 ? 60 : reach;
    // The same search again (many units go to the same goal; a unit that
    // cannot get there by land is not in the field, so each of them asks
    // anew): the answer only depends on which tiles can be walked on, the dams,
    // the goal and the radius, hence it is kept for as long as those are the
    // same (a building put up or a tile harvested changes none of them).
    final state = s.state;
    final age = state.turn - _searchedSince;
    if (age >= _searchRounds || age < 0) {
      _searchedBefore = _searched;
      _searched = {};
      _searchedSince = state.turn;
    }
    if (!_searchesStillRight(state)) {
      _searched.clear();
      _searchedBefore.clear();
      _parts.clear();
      _searchMap = state.map;
      _searchBuildings = state.buildings;
      _searchDams = _damsOf(state.buildings);
    }
    final search = key * 1048576 + radius;
    var field = _kept(search);
    // No way at all: the search is left until a unit asks that may be in it.
    // Not under fog of war: every player then has a map of its own, the parts
    // were walked through again and again and cost far more than they saved.
    if (field == null && !state.fogOfWar && _parts.cutOff(state.map, _searchDams, from, goal)) {
      _fields[key] = _Field(state.map, _searchDams, goal, radius, search);
      return null;
    }
    field ??= _searched[search] = LandField.landDistancesOn(state.map, _searchDams, goal, radius);
    _fields[key] = _Field(state.map, _searchDams, goal, radius, search)..field = field;
    return field;
  }

  /// The search [waiting] was left for; kept with the others when the land and the dams are still its own.
  LandField _workOut(_Field waiting) {
    LandField search() => LandField.landDistancesOn(waiting.map, waiting.dams, waiting.goal, waiting.radius);
    if (!identical(waiting.dams, _searchDams)) return search();
    return _kept(waiting.search) ?? (_searched[waiting.search] = search());
  }

  static final LandParts _parts = LandParts();

  /// The finished search [search], moved over to the ones asked for lately.
  static LandField? _kept(int search) {
    var field = _searched[search];
    if (field == null) {
      field = _searchedBefore.remove(search);
      if (field != null) _searched[search] = field;
    }
    return field;
  }

  /// The finished land searches, by goal and radius: those asked for since round
  /// [_searchedSince], and those of the [_searchRounds] rounds before that. A
  /// search nobody asked for again in that time is dropped: a field takes up to
  /// some hundred KB, and kept for good they added up to about 100 MB late in a
  /// game of many countries. Nearly every one asked for again is asked for in the
  /// same or the next round, and one that was dropped is simply made again.
  static Map<int, LandField> _searched = {}, _searchedBefore = {};
  static int _searchedSince = 0;
  static const _searchRounds = 4;
  static TileMap? _searchMap;
  static List<Building>? _searchBuildings;
  static Set<int> _searchDams = const {};

  static Set<int> _damsOf(List<Building> buildings) {
    final dams = <int>{};
    for (final b in buildings) {
      if (b.type == BuildingType.dam) dams.add(LandField.tileKey(b.position));
    }
    return dams;
  }

  /// Whether the searches made for the map and buildings of the last look still
  /// hold in [state]: the same dams, and a map that was made from the old one by
  /// changing tiles one at a time, none of which changed whether it can be walked
  /// on. Then [_searchMap] and [_searchBuildings] move on to those of [state].
  static bool _searchesStillRight(GameState state) {
    final old = _searchMap;
    if (old == null) return false;
    if (!identical(_searchBuildings, state.buildings)) {
      final dams = _damsOf(state.buildings);
      if (dams.length != _searchDams.length || !dams.containsAll(_searchDams)) return false;
    }
    if (!TileMap.sameLand(old, state.map)) return false;
    _searchMap = state.map;
    _searchBuildings = state.buildings;
    return true;
  }
}

/// The land distances to [goal] within [radius] (see [MilitaryModule._landField]), worked out when first needed.
final class _Field {
  _Field(this.map, this.dams, this.goal, this.radius, this.search);
  final TileMap map;
  final Set<int> dams;
  final Position goal;
  /// The key of this search among the finished ones.
  final int radius, search;
  LandField? field;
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
  final CellIndex _index;

  /// The places in each cell (see [CellIndex]).
  Int32List get start => _index.start;
  Int32List get items => _index.items;

  _UnitGrid._(this._index);

  factory _UnitGrid.at(Int32List xs, Int32List ys) => _UnitGrid._(CellIndex(xs.length, _size, xs, ys, null));

  factory _UnitGrid(List<Unit> units) {
    final n = units.length;
    final xs = Int32List(n), ys = Int32List(n);
    for (var i = 0; i < n; i++) {
      final p = units[i].position;
      xs[i] = p.x;
      ys[i] = p.y;
    }
    return _UnitGrid._(CellIndex(n, _size, xs, ys, null));
  }

  static int _of(int v) => v >= 0 ? v ~/ _size : -((-v - 1) ~/ _size) - 1;

  /// The cells of the square around ([x], [y]) that holds every tile within
  /// [radius] steps, leaving out those wholly beyond reach or without units:
  /// their numbers (see [start]) are written to the first entries of [_found]
  /// (used again from call to call); returns how many.
  int cellsNear(int x, int y, int radius) {
    var out = _found;
    var n = 0;
    if (radius < 0) return 0;
    final x1 = _of(x + radius), y0 = _of(y - radius), y1 = _of(y + radius);
    final index = _index;
    for (var cx = _of(x - radius); cx <= x1; cx++) {
      final left = cx * _size, right = left + _size - 1;
      final nearX = x < left ? left - x : (x > right ? x - right : 0);
      for (var cy = y0; cy <= y1; cy++) {
        final top = cy * _size, bottom = top + _size - 1;
        final nearY = y < top ? top - y : (y > bottom ? y - bottom : 0);
        if (nearX + nearY > radius) continue;
        final slot = index.slotOf(cx, cy);
        if (slot < 0) continue;
        if (n == out.length) {
          out = _found = Int32List(n * 2)..setRange(0, n, out);
        }
        out[n++] = slot;
      }
    }
    return n;
  }

  static Int32List _found = Int32List(256);
}

/// The places of a list of buildings as numbers.
final class _Places {
  _Places(this.list, this.xs, this.ys);
  final List<Building> list;
  final Int32List xs, ys;
  late final _UnitGrid grid = _UnitGrid.at(xs, ys);
}
