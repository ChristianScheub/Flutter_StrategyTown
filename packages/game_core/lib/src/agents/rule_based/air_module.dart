import '../../models/game/game_state.dart';
import '../../models/buildings/building.dart';
import '../../models/buildings/building_abilities.dart';
import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/combat/combat_system.dart';
import '../../commands/game_command.dart';
import '../../models/map/tile.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../rules/naval_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'rule_based_agent.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'map_scan.dart';
import 'ai_profile.dart';

/// The AI's air force: trains fighters and bombers at its airfields and flies
/// them. Aircraft only operate within fuel range of an airfield: they strike
/// from tiles inside that range, otherwise they wait at the edge of it (or go
/// home to repair), so none of them is ever lost to fuel.
class AirModule {
  final AgentSession s;
  final AiPlan plan;
  final AiMemory mem;

  AirModule(this.s, this.plan, this.mem);

  static const _foodFloor = 120;

  /// Trains aircraft (before the soldiers, who would eat the iron).
  void train() {
    mem.reserveIron = 0;
    if (!plan.wantsResearch) return;
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty || v.buildingCount(BuildingType.airfield) == 0) return;
    _train(v);
    _trainScout(v, v.myBuildings.where((b) => b.type == BuildingType.airfield).toList());
    _trainAirlift(AiView(s.state, s.playerId));
    load();
  }

  /// Flies the aircraft (after the army has moved).
  void fly() {
    if (!plan.wantsResearch) return;
    RuleBasedAgent.timed('air.fly.units', () {
      for (final id in AiView(s.state, s.playerId).airForce.map((u) => u.id).toList()) {
        flyUnit(id);
      }
    });
    RuleBasedAgent.timed('air.fly.scout', scout);
    RuleBasedAgent.timed('air.fly.lift', airlift);
  }

  // ---- training ---------------------------------------------------------------

  /// How many aircraft the AI wants: a few per four soldiers, at least two.
  int _wantedCount(AiView v) =>
      ((v.army.length ~/ 4 + 1) * mem.knobs.airFactor).round().clamp(1, _rich(v) ? richAirCap : 12);

  /// Improved logic ('airPower'): towers do not shoot at aircraft, so once the
  /// stores are full more of them fly, fighters first (they hit harder and
  /// guard the sky), and bombers leave towers alone that they cannot hurt.
  bool get _airPower => plan.allFronts && AiExperiment.on('airPower');

  bool _rich(AiView v) => _airPower && v.amount(ResourceType.food) >= richFood;

  static const int richFood = 1000000;
  static const int richAirCap = 30;

  void _train(AiView v) {
    final fields = v.myBuildings.where((b) => b.type == BuildingType.airfield).toList();
    if (fields.isEmpty || plan.phase == AiPhase.found) return;
    final have = v.airForce.length;
    final want = _wantedCount(v);
    if (have >= want) return;
    final bombers = v.unitCount(UnitType.bomber);
    final needsBombers = v.knownEnemyTowers.isNotEmpty || plan.breachId != null || v.enemyCities.isNotEmpty;
    final fighters = v.unitCount(UnitType.fighter);
    final options = <UnitType>[
      // Against enemy aircraft the first fighters come first; otherwise bombers
      // (the ones that break towers) keep pace with the fighters that guard them.
      if (v.enemyAirSeen && fighters < 2) UnitType.fighter,
      if (needsBombers && (_rich(v) ? 2 * bombers < fighters : bombers <= fighters)) UnitType.bomber,
      if (v.visibleEnemyShips.isNotEmpty && v.unitCount(UnitType.patrolBomber) < 2) UnitType.patrolBomber,
      UnitType.fighter,
      UnitType.bomber,
    ];

    var trained = 0;
    for (final type in options) {
      if (trained >= 2) break;
      if (!ResearchRules.canTrain(s.state, s.playerId, type)) continue;
      // Not enough iron yet: let the soldiers wait while the first aircraft are missing.
      final iron = ResearchRules.trainingCost(s.state, s.playerId, fields.first as UnitTrainer, type)[ResourceType.iron] ?? 0;
      if (v.amount(ResourceType.iron) < iron) {
        if (have + trained < 2 + v.army.length ~/ 8) mem.reserveIron = iron;
        continue;
      }
      if (_foodAfter(v, type) < (plan.phase == AiPhase.defend ? 40 : _foodFloor)) continue;
      if (!_upkeepOk(v, type)) continue;
      for (final f in fields) {
        if (s.train(f.id, type)) {
          trained++;
          break;
        }
      }
      if (have + trained >= want) break;
    }
  }

  int _foodAfter(AiView v, UnitType type) =>
      v.amount(ResourceType.food) - UnitFactory.getUnitFoodCost(type);

  bool _upkeepOk(AiView v, UnitType type) {
    final extra = (UnitFactory.createUnit(type, Position(x: 0, y: 0), ownerID: s.playerId)
                .spec
                .upkeep *
            ResearchRules.upkeepFactor(s.state, s.playerId))
        .ceil();
    final net = UpkeepRules.netFood(s.state, s.playerId) - extra;
    return net >= 0 || v.amount(ResourceType.food) >= -net * 25;
  }

  // ---- flying -----------------------------------------------------------------

  Unit? _unit(String id) => GameState.unitById(s.state.units, id);

  int _homeDistance(Position p) {
    var best = 1 << 30;
    for (final f in _airfields(s.state.buildings, s.playerId)) {
      final d = f.manhattanDistance(p);
      if (d < best) best = d;
    }
    return best;
  }

  /// Where the airfields of [owner] stand, in list order, per list of
  /// buildings (a state's lists are never changed; asked for every tile in reach).
  static List<Position> _airfields(List<Building> buildings, String owner) =>
      _airfieldsByOwner(buildings)[owner] ??= [
        for (final b in buildings)
          if (b.type == BuildingType.airfield && b.ownerID == owner) b.position,
      ];

  static final Expando<Map<String, List<Position>>> _airfieldsOf = Expando();

  /// The list asked last, checked before the expando.
  static List<Building>? _airfieldsList;
  static Map<String, List<Position>>? _airfieldsMap;

  static Map<String, List<Position>> _airfieldsByOwner(List<Building> buildings) {
    if (identical(buildings, _airfieldsList)) return _airfieldsMap!;
    _airfieldsList = buildings;
    return _airfieldsMap = _airfieldsOf[buildings] ??= {};
  }

  /// Where aircraft other than [unit] stand.
  Set<Position> _otherAircraft(Unit unit) => {
        for (final u in s.state.units)
          if (u.isAir && u.id != unit.id) u.position,
      };

  /// Whether an enemy flak tower could shoot at [p].
  bool _underFlak(AiView v, Position p) => v.knownEnemyFlak
      .any((f) => f.position.manhattanDistance(p) <= 6 + ResearchRules.towerRangeBonus(s.state, f.ownerID));

  /// Flies one aircraft: strike a target in fuel range, or wait or go home.
  void flyUnit(String id) {
    var unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    final fuel = unit.spec.fuel;
    final hurt = unit.currentHealth < unit.maxHealth * 0.5;
    if (hurt) {
      _goHome(unit);
      return;
    }
    // The best target whose firing position is within fuel range.
    Position? bestStand;
    Position? bestTarget;
    var bestScore = -1e9;
    final reach = unit.actionsLeft - 1;
    Set<Position>? aircraft;

    Position? standFor0(Position target) {
      if (unit!.position.manhattanDistance(target) <= 1) {
        final here = unit.position;
        return _homeDistance(here) <= fuel && !_underFlak(v, here) ? here : null;
      }
      Position? best;
      var bestD = 1 << 30;
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final p = Position(x: target.x + d.$1, y: target.y + d.$2);
        final cost = unit.position.manhattanDistance(p);
        if (cost > reach || _homeDistance(p) > fuel || _underFlak(v, p)) continue;
        if ((aircraft ??= _otherAircraft(unit)).contains(p)) continue;
        if (cost < bestD) {
          bestD = cost;
          best = p;
        }
      }
      return best;
    }

    // The answer depends on the target's tile only (enemies stand in stacks).
    final standAt = <int, Position?>{};
    Position? standFor(Position target) {
      final key = (target.x + 16384) * 32768 + (target.y + 16384);
      if (standAt.containsKey(key)) return standAt[key];
      return standAt[key] = standFor0(target);
    }

    for (final e in v.enemyUnits) {
      if (!CombatSystem.canHit(unit, e) || e.position.manhattanDistance(unit.position) > reach + 1) continue;
      if (s.state.isEmbarked(e.id)) continue;
      final stand = standFor(e.position);
      if (stand == null) continue;
      var score = 8.0 - (e.combatCapability?.currentHealth ?? 30) / 12;
      if (e.isAir) score += unit.spec.hitsAir ? 6 : -4; // fighters hunt aircraft
      score += (unit.spec.strongAgainst[e.spec.domain] ?? 1.0) * 2;
      if (e.type == UnitType.commander) score += 2;
      if (score > bestScore) {
        bestScore = score;
        bestStand = stand;
        bestTarget = e.position;
      }
    }
    if (unit.isSiege) {
      for (final b in v.enemyBuildings) {
        if (b.position.manhattanDistance(unit.position) > reach + 1) continue;
        // Towers do not shoot at aircraft, but a tower the air group cannot
        // wear down against its repair (a tenth a round) is left alone.
        if (_airPower &&
            (b.type == BuildingType.defensiveTower || b.type == BuildingType.fortress) &&
            (v.roundsToDemolish(b, radius: 30) ?? 99) > AiView.maxBreakRounds + 3) {
          continue;
        }
        final stand = standFor(b.position);
        if (stand == null) continue;
        var score = switch (b.type) {
          BuildingType.defensiveTower || BuildingType.fortress => 9.0,
          BuildingType.flakTower => 8.0,
          BuildingType.barracks => 7.0,
          BuildingType.cityCenter => 5.0,
          BuildingType.wall => 2.0,
          _ => 4.0,
        };
        score += (1 - b.currentHealth / b.maxHealth) * 2;
        if (score > bestScore) {
          bestScore = score;
          bestStand = stand;
          bestTarget = b.position;
        }
      }
    }
    if (bestTarget != null && bestStand != null) {
      if (bestStand != unit.position && !s.move(unit.id, bestStand)) return;
      s.attack(unit.id, bestTarget);
      return;
    }
    _stage(unit, v);
  }

  /// Back to the nearest airfield (repairs there at the end of the round).
  void _goHome(Unit unit) {
    Position? home;
    var bestD = 1 << 30;
    for (final b in s.state.buildings) {
      if (b.type != BuildingType.airfield || b.ownerID != s.playerId) continue;
      final d = b.position.manhattanDistance(unit.position);
      if (d < bestD) {
        bestD = d;
        home = b.position;
      }
    }
    if (home == null || unit.position == home) return;
    if (bestD <= unit.actionsLeft) {
      s.move(unit.id, home);
    } else {
      final reach = PathFinder.reachable(s.state, unit, unit.actionsLeft);
      Position? best;
      var d0 = bestD;
      reach.forEach((p, _) {
        final d = p.manhattanDistance(home!);
        if (d < d0) {
          d0 = d;
          best = p;
        }
      });
      if (best != null) s.move(unit.id, best!);
    }
  }

  /// With nothing to strike: wait as far toward the enemy as the fuel allows.
  void _stage(Unit unit, AiView v) {
    final fuel = unit.spec.fuel;
    final owner = plan.targetOwner;
    final goal = owner == null ? null : v.attackTargetOf(owner, unit.position);
    if (goal == null) {
      if (_homeDistance(unit.position) > fuel) _goHome(unit);
      return;
    }
    // The reachable tile nearest the goal that keeps a tile of fuel margin.
    Position? best;
    var bestD = 1 << 30;
    final aircraft = _otherAircraft(unit);
    PathFinder.reachable(s.state, unit, unit.actionsLeft).forEach((p, _) {
      if (_homeDistance(p) > fuel - 1 || _underFlak(v, p)) return;
      if (aircraft.contains(p)) return;
      final d = p.manhattanDistance(goal);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    });
    if (best != null && best != unit.position) s.move(unit.id, best!);
  }

  // ---- airlift: paratroopers over the walls ------------------------------------

  /// Whether an airlift makes sense: the way by land to the target is shut
  /// (walls, water), or a long detour (a mountain range in between), so that
  /// paratroopers from the sky would be a surprise and a shortcut.
  bool _blocked(AiView v) {
    if (plan.breachId != null) return true;
    final owner = plan.targetOwner;
    final probe = v.army.firstOrNull;
    if (owner == null || probe == null) return false;
    final target = v.attackTargetOf(owner, probe.position);
    if (target == null) return false;
    return v.landWayShutOrLong(probe, target);
  }

  /// A transport plane and a few paratroopers when the land is closed.
  void _trainAirlift(AiView v) {
    final fields = v.myBuildings.where((b) => b.type == BuildingType.airfield).toList();
    if (fields.isEmpty || plan.targetOwner == null || !_blocked(v)) return;
    final wantsPlane = v.unitCount(UnitType.transportPlane) == 0;
    // A scout plane first: it shows what stands at the target.
    _trainScout(v, fields);
    final paras = v.unitCount(UnitType.paratrooper);
    final wants = [
      if (wantsPlane) UnitType.transportPlane,
      if (paras < 6) UnitType.paratrooper,
      if (paras < 6) UnitType.paratrooper,
    ];
    for (final type in wants) {
      if (!ResearchRules.canTrain(s.state, s.playerId, type)) continue;
      if (_foodAfter(v, type) < 60 || !_upkeepOk(v, type)) continue;
      for (final f in fields) {
        if (s.train(f.id, type)) break;
      }
    }
  }

  void _trainScout(AiView v, List<Building> fields) {
    if (v.unitCount(UnitType.scoutPlane) > 0) return;
    if (!ResearchRules.canTrain(s.state, s.playerId, UnitType.scoutPlane)) return;
    if (_foodAfter(v, UnitType.scoutPlane) < 60 || !_upkeepOk(v, UnitType.scoutPlane)) return;
    for (final f in fields) {
      if (s.train(f.id, UnitType.scoutPlane)) return;
    }
  }

  /// The scout plane flies as far toward the enemy as its fuel allows and
  /// shows the AI what is there (towers, flak, armies).
  void scout() {
    final v = AiView(s.state, s.playerId);
    for (final plane in v.unitsOf(UnitType.scoutPlane)) {
      final p = _unit(plane.id);
      if (p == null || !p.canAct) continue;
      _stage(p, AiView(s.state, s.playerId));
    }
  }

  /// Paratroopers next to (or at) a transport plane with room climb aboard.
  /// Paratroopers climb aboard a transport plane at or next to them.
  void load() {
    final v = AiView(s.state, s.playerId);
    for (final para in v.unitsOf(UnitType.paratrooper)) {
      if (s.state.isEmbarked(para.id) || !para.canAct) continue;
      for (final plane in AiView(s.state, s.playerId).unitsOf(UnitType.transportPlane)) {
        if (plane.position.manhattanDistance(para.position) > 1) continue;
        if (s.issue(Embark(s.playerId, para.id, plane.id)).ok) break;
      }
    }
  }

  /// Loaded transport planes drop their paratroopers once the land way is shut.
  void airlift() {
    final v = AiView(s.state, s.playerId);
    for (final plane in v.unitsOf(UnitType.transportPlane)) {
      var p = _unit(plane.id);
      if (p == null || !p.canAct) continue;
      final cargo = NavalRules.cargoOf(s.state, p.id);
      if (cargo.isEmpty) {
        if (_homeDistance(p.position) > p.spec.fuel) _goHome(p);
        continue;
      }
      final owner = plan.targetOwner;
      final blocked = owner != null && _blocked(v);
      // Wait at the airfield for company, and while the land is open.
      final atHome = _homeDistance(p.position) == 0;
      if (!blocked || (atHome && cargo.length < 2 && v.unitCount(UnitType.paratrooper) > cargo.length)) continue;
      final target = v.attackTargetOf(owner, p.position);
      if (target == null) continue;
      final jump = cargo.map((u) => u.spec.dropRange).reduce((a, b) => a < b ? a : b);
      final drop = _bestDrop(v, p, target, jump);
      if (drop == null) {
        _stage(p, v); // fly on toward the target, always within fuel range
        continue;
      }
      if (drop.$1 != p.position && !s.move(p.id, drop.$1)) continue;
      for (final passenger in cargo) {
        final spot = _landingSpots(drop.$1, passenger.spec.dropRange, target).firstOrNull;
        if (spot == null) break;
        s.issue(Disembark(s.playerId, passenger.id, spot));
      }
      final after = _unit(plane.id);
      if (after != null && after.canAct) _goHome(after);
    }
  }

  /// Free land tiles a passenger can jump to from [from], nearest to [target] first.
  List<Position> _landingSpots(Position from, int range, Position target) {
    final spots = <Position>[];
    for (var dx = -range; dx <= range; dx++) {
      for (var dy = -range; dy <= range; dy++) {
        final d = dx.abs() + dy.abs();
        if (d < 1 || d > range) continue;
        final l = Position(x: from.x + dx, y: from.y + dy);
        if (s.state.map.getTile(l).type == TileType.water && !s.state.hasDamAt(l)) continue;
        if (NavalRules.canLandOn(s.state, s.playerId, l)) spots.add(l);
      }
    }
    // Near the target, but out of tower reach where that is possible.
    final v = AiView(s.state, s.playerId);
    double score(Position p) => p.manhattanDistance(target) + (v.inTowerRange(p) ? 1.5 : 0);
    spots.sort((a, b) => score(a).compareTo(score(b)));
    return spots;
  }

  /// The tile to fly to and the tile to drop on, when a drop within 3 tiles of
  /// the target is possible this turn from within fuel range; else null.
  /// Looks at the few free tiles near the target first and then for a tile to
  /// fly to, instead of trying every tile in reach for every landing place.
  (Position, Position)? _bestDrop(AiView v, Unit plane, Position target, int jump) {
    final spots = <Position>[];
    for (var d = 0; d <= 3; d++) {
      for (final l in MapScan(s.state).ring(target, d)) {
        if (s.state.map.getTile(l).type == TileType.water && !s.state.hasDamAt(l)) continue;
        if (NavalRules.canLandOn(s.state, s.playerId, l)) spots.add(l);
      }
    }
    if (spots.isEmpty) return null;
    // Near the target, but out of tower reach where that is possible.
    double score(Position p) => p.manhattanDistance(target) + (v.inTowerRange(p) ? 1.5 : 0);
    spots.sort((a, b) => score(a).compareTo(score(b)));
    final fuel = plane.spec.fuel;
    final reach = PathFinder.reachable(s.state, plane, plane.actionsLeft).keys.where((p) =>
        _homeDistance(p) <= fuel && !_underFlak(v, p)).toList();
    for (final l in spots.take(12)) {
      final from = reach.where((p) => p.manhattanDistance(l) <= jump && p.manhattanDistance(l) >= 1).toList();
      if (from.isEmpty) continue;
      // The tile that keeps the plane closest to its airfield.
      from.sort((a, b) => _homeDistance(a).compareTo(_homeDistance(b)));
      return (from.first, l);
    }
    return null;
  }
}
