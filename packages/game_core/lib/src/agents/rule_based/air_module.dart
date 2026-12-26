import '../../models/buildings/building.dart';
import '../../models/buildings/building_abilities.dart';
import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/combat/combat_system.dart';
import '../../models/combat/combat_role.dart';
import '../../models/combat/counter_table.dart';
import '../../commands/game_command.dart';
import '../../models/map/tile.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/naval_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../../rules/unit_upgrade_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'rule_based_agent.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'covert_module.dart';
import 'counter_picker.dart';
import 'map_scan.dart';
import 'ai_profile.dart';
import 'unit_places.dart';
import '../../models/same_sort.dart';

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
    // Before the gate below: whoever is aboard comes out, however small the empire.
    if (plan.defendOnly) _bringTroopsHome();
    if (!plan.wantsResearch) return;
    RuleBasedAgent.timed('air.fly.units', () {
      for (final id in AiView(s.state, s.playerId).airForce.map((u) => u.id).toList()) {
        flyUnit(id);
      }
    });
    RuleBasedAgent.timed('air.fly.scout', scout);
    _paratroopers();
    load();
    RuleBasedAgent.timed('air.fly.lift', airlift);
  }

  // ---- training ---------------------------------------------------------------

  /// How many aircraft the AI wants: a few per four soldiers, at least two.
  int _wantedCount(AiView v) =>
      ((v.army.length ~/ 4 + 1 + mem.knobs.airBase) * mem.knobs.airFactor).round().clamp(1, _rich(v) ? richAirCap : 12);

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
    final needRadar = plan.profile.arsenal.wantsDetectors &&
        CovertModule.recent(mem, v.turn) && v.unitCount(UnitType.awacs) == 0 &&
        ResearchRules.canTrain(s.state, s.playerId, UnitType.awacs);
    final needDroneCounter = plan.profile.arsenal.atLeast(ArsenalSkill.basic) &&
        v.roleCount(CombatRole.fighter) == 0 && v.enemyDronesSeen;
    if (have >= want && !needRadar && !needDroneCounter) return;
    // The counts are by role, not by type (the arsenal concept, 6.5): two aircraft of the role fighter are two fighters whatever their
    // type. The patrol bomber is the bomber that the water factor makes a ship hunter (`strongAgainst[water]` of 2 or more), counted
    // and wished for on its own, as before; for the types of today these are the numbers that the counts by type gave.
    final seaHunters = v.airForce.where((u) => _isSeaHunter(u.spec)).length;
    final bombers = v.roleCount(CombatRole.bomber) - seaHunters;
    final needsBombers = v.knownEnemyTowers.isNotEmpty || plan.breachId != null || v.enemyCities.isNotEmpty;
    final fighters = v.roleCount(CombatRole.fighter);
    final candidates = _candidates(v, fields.first as UnitTrainer);
    UnitType? ofRole(bool Function(UnitSpec spec) test) {
      for (final t in candidates) {
        if (test(UnitSpecs.of(t))) return t;
      }
      return null;
    }

    final fighter = ofRole((spec) => spec.role == CombatRole.fighter);
    final bomber = ofRole((spec) => spec.role == CombatRole.bomber && !_isSeaHunter(spec));
    final seaHunter = ofRole(_isSeaHunter);
    final helicopter = ofRole((spec) => spec.role == CombatRole.helicopter);
    final options = <UnitType>[
      if (needDroneCounter && fighter != null) fighter,
      if (needRadar) UnitType.awacs,
      if (have < want) ...[
        // Against enemy aircraft the first fighters come first; otherwise bombers
        // (the ones that break towers) keep pace with the fighters that guard them.
        if (!needDroneCounter && v.enemyAirSeen && fighters < 2 && fighter != null) fighter,
        if (needsBombers && bomber != null && (_rich(v) ? 2 * bombers < fighters : bombers <= fighters * mem.knobs.bomberShare)) bomber,
        if (v.visibleEnemyShips.isNotEmpty && seaHunters < 2 && seaHunter != null) seaHunter,
        if (helicopter != null && wantsHelicopter(v, plan.profile)) helicopter,
        // The fall-back: the fighter and the bomber, as before, at `ArsenalSkill.none`; from `basic` the candidates, best first, without
        // the two that have a wish and a limit of their own above (the attack helicopter and the sea hunter are not trained "because they
        // rank first": a helicopter ranks well against infantry as well, and it is wished for against armour only, two at a time).
        if (plan.profile.arsenal != ArsenalSkill.none)
          ...[
            for (final t in candidates)
              if (UnitSpecs.of(t).role != CombatRole.helicopter && !_isSeaHunter(UnitSpecs.of(t))) t,
          ]
        else ...[
          if (fighter != null) fighter,
          if (bomber != null) bomber,
        ],
      ],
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

  /// Whether [spec] is the sea hunter among the bombers (the patrol bomber: the water factor is 2 or more).
  static bool _isSeaHunter(UnitSpec spec) => spec.role == CombatRole.bomber && (spec.strongAgainst[UnitDomain.water] ?? 1.0) >= 2;

  /// The armed aircraft that this AI may train, best first (the arsenal concept, 6.5): at `ArsenalSkill.none` the fighter, the
  /// bomber and the patrol bomber, as the options of before named them; from `basic` those first and then the other armed aircraft
  /// that the airfield trains, ordered by `CounterPicker`.
  List<UnitType> _candidates(AiView v, UnitTrainer airfield) {
    const today = [UnitType.fighter, UnitType.bomber, UnitType.patrolBomber];
    final listed = airfield.trainableUnits;
    if (plan.profile.arsenal == ArsenalSkill.none) {
      return [for (final t in today) if (listed.contains(t)) UnitUpgradeRules.trainingChoice(s.state, s.playerId, airfield, t)];
    }
    final first = [for (final t in today) if (listed.contains(t) && !UnitUpgradeRules.replacedIn(s.state, s.playerId, airfield, t)) t];
    final rest = [
      for (final t in listed)
        if (!today.contains(t) && UnitFactory.isCombatUnit(t) && UnitSpecs.of(t).domain == UnitDomain.air) t,
    ];
    return CounterPicker.rank(v, plan.profile, [for (final t in [...first, ...rest]) if (ResearchRules.canTrain(s.state, s.playerId, t) && !UnitUpgradeRules.replacedIn(s.state, s.playerId, airfield, t)) t],
        costOf: (t) => airfield.getTrainingCost(t).values.fold(0, (a, b) => a + b).toDouble());
  }

  /// The arsenal concept (stage 1): from `basic` the AI wishes for two attack helicopters once it has seen enemy armour (x1.6 against it
  /// by the counter table); Very easy and Easy keep the air list of today. The picker of PR 1.4 builds the whole list by role and keeps
  /// this gate (a candidate list is cut to the legacy types at `ArsenalSkill.none`).
  static bool wantsHelicopter(AiView v, AiProfile profile) =>
      profile.arsenal.atLeast(ArsenalSkill.basic) &&
      v.roleCount(CombatRole.helicopter) < 2 &&
      v.visibleEnemyUnits.any((u) => u.spec.role == CombatRole.armour);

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

  Unit? _unit(String id) => UnitPlaces.find(s.state.units, id);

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
      if (unit.position.manhattanDistance(target) <= 1) {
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

    // "AI defends": aircraft reach far, so they only go for enemies near my cities and workers.
    for (final e in plan.defendOnly ? v.homeThreats(7) : v.enemyUnits) {
      if (!CombatSystem.canHit(unit, e) || e.position.manhattanDistance(unit.position) > reach + 1) continue;
      if (s.state.isEmbarked(e.id)) continue;
      final stand = standFor(e.position);
      if (stand == null) continue;
      var score = 8.0 - (e.combatCapability?.currentHealth ?? 30) / 12;
      if (e.isAir) score += unit.spec.hitsAir ? 6 : -4; // fighters hunt aircraft
      score += CounterTable.matchup(unit.spec, e.spec) * 2;
      if (e.type == UnitType.commander) score += 2;
      if (unit.spec.splash > 0) {
        for (final hit in CombatSystem.splashHits(v.state, unit, e)) {
          score += hit.damage / 12;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestStand = stand;
        bestTarget = e.position;
      }
    }
    if (unit.isSiege) {
      for (final b in v.enemyBuildings) {
        if (b.position.manhattanDistance(unit.position) > reach + 1) continue;
        if (!plan.mayTarget(s.state, s.playerId, b.position)) continue;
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
    if (fields.isEmpty || plan.targetOwner == null) return;
    // Only for a city a drop can take (in reach of the plane, a landing place
    // out of tower fire, few defenders), and only as many paratroopers as that
    // drop needs: two every few rounds walked into a tower ring and died.
    final aim = _airTarget(v);
    if (aim == null || !(plan.landShut || _blocked(v))) return;
    final wantsPlane = v.unitCount(UnitType.transportPlane) == 0;
    // A scout plane first: it shows what stands at the target.
    _trainScout(v, fields);
    final paras = v.unitCount(UnitType.paratrooper);
    final most = aim.$2;
    final wants = [
      if (wantsPlane) UnitType.transportPlane,
      if (paras < most) UnitType.paratrooper,
      if (paras + 1 < most) UnitType.paratrooper,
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
    for (final plane in [
      ...v.unitsOf(UnitType.scoutPlane),
      if (plan.profile.arsenal.wantsDetectors) ...v.unitsOf(UnitType.awacs),
    ]) {
      final p = _unit(plane.id);
      if (p == null || !p.canAct) continue;
      _stage(p, AiView(s.state, s.playerId));
    }
  }

  /// Paratroopers next to (or at) a transport plane with room climb aboard.
  /// Paratroopers climb aboard a transport plane at or next to them.
  void load() {
    if (plan.defendOnly) return;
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
    _judgeDrop(v);
    final planes = v.unitsOf(UnitType.transportPlane).toList();
    // Only a loaded plane asks where to drop: with none the search for a city is not made.
    final aim = planes.any((p) => NavalRules.cargoOf(s.state, p.id).isNotEmpty) ? _airTarget(v) : null;
    for (final plane in planes) {
      var p = _unit(plane.id);
      if (p == null || !p.canAct) continue;
      final cargo = NavalRules.cargoOf(s.state, p.id);
      if (cargo.isEmpty) {
        if (_homeDistance(p.position) > p.spec.fuel) _goHome(p);
        continue;
      }
      if (plan.defendOnly) continue; // see [_bringTroopsHome]
      final owner = plan.targetOwner;
      final blocked = owner != null && _blocked(v);
      // Off only with a city to take and the whole force aboard; without one
      // the plane waits at home.
      final atHome = _homeDistance(p.position) == 0;
      if (aim == null || !(plan.landShut || blocked)) {
        if (!atHome) _goHome(p);
        continue;
      }
      if (atHome && cargo.length < aim.$2) continue;
      final target = aim.$1;
      final jump = cargo.map((u) => u.spec.dropRange).reduce((a, b) => a < b ? a : b);
      final drop = _bestDrop(v, p, target, jump);
      if (drop == null) {
        _stage(p, v); // fly on toward the target, always within fuel range
        continue;
      }
      if (drop.$1 != p.position && !s.move(p.id, drop.$1)) continue;
      final jumped = <String>[];
      for (final passenger in cargo) {
        final spot = _landingSpots(drop.$1, passenger.spec.dropRange, target).firstOrNull;
        if (spot == null) break;
        if (s.issue(Disembark(s.playerId, passenger.id, spot)).ok) jumped.add(passenger.id);
      }
      if (jumped.isNotEmpty) mem.airDrop = (v.turn, target, jumped);
      final after = _unit(plane.id);
      if (after != null && after.canAct) _goHome(after);
    }
  }

  /// "AI defends": loaded planes fly home and let their troops out on my land.
  void _bringTroopsHome() {
    for (final plane in AiView(s.state, s.playerId).unitsOf(UnitType.transportPlane)) {
      final cargo = NavalRules.cargoOf(s.state, plane.id);
      if (cargo.isEmpty || !plane.canAct) continue;
      if (!plan.mayTarget(s.state, s.playerId, plane.position)) _goHome(plane);
      final at = _unit(plane.id);
      if (at == null || !plan.mayTarget(s.state, s.playerId, at.position)) continue;
      for (final passenger in cargo) {
        final spot = _landingSpots(at.position, passenger.spec.dropRange, at.position)
            .where((p) => plan.mayTarget(s.state, s.playerId, p))
            .firstOrNull;
        if (spot == null) break;
        s.issue(Disembark(s.playerId, passenger.id, spot));
      }
    }
  }

  /// Free land tiles out of tower reach a passenger can jump to from [from],
  /// nearest to [target] first.
  List<Position> _landingSpots(Position from, int range, Position target) {
    final spots = <Position>[];
    for (var dx = -range; dx <= range; dx++) {
      for (var dy = -range; dy <= range; dy++) {
        final d = dx.abs() + dy.abs();
        if (d < 1 || d > range) continue;
        final l = Position(x: from.x + dx, y: from.y + dy);
        if (s.state.map.getTile(l).type == TileType.water && !s.state.hasDamAt(l)) continue;
        if (NavalRules.canLandAlone(s.state, s.playerId, l)) spots.add(l);
      }
    }
    final v = AiView(s.state, s.playerId);
    spots.removeWhere(v.inTowerRange);
    spots.sortSame((a, b) => a.manhattanDistance(target).compareTo(b.manhattanDistance(target)));
    return spots;
  }

  /// The tile to fly to and the tile to drop on, when a drop within 3 tiles of
  /// the target and out of tower reach is possible this turn from within fuel
  /// range; else null. Looks at the few free tiles near the target first and
  /// then for a tile to fly to, instead of trying every tile in reach for
  /// every landing place.
  (Position, Position)? _bestDrop(AiView v, Unit plane, Position target, int jump) {
    final spots = _safeSpots(v, target);
    if (spots.isEmpty) return null;
    final fuel = plane.spec.fuel;
    final reach = PathFinder.reachable(s.state, plane, plane.actionsLeft).keys.where((p) =>
        _homeDistance(p) <= fuel && !_underFlak(v, p)).toList();
    for (final l in spots.take(12)) {
      final from = reach.where((p) => p.manhattanDistance(l) <= jump && p.manhattanDistance(l) >= 1).toList();
      if (from.isEmpty) continue;
      // The tile that keeps the plane closest to its airfield.
      from.sortSame((a, b) => _homeDistance(a).compareTo(_homeDistance(b)));
      return (from.first, l);
    }
    return null;
  }

  // ---- airlift: a drop masses its paratroopers, goes for the city it can take,
  // lands out of tower fire, and after a failed drop leaves that city alone.

  /// One plane's load: the most paratroopers a drop sends.
  static int get airliftLoad => UnitSpecs.of(UnitType.transportPlane).capacity;

  /// Rounds a city is left alone after a drop on it failed.
  static const airPauseRounds = 40;

  /// Paratroopers a drop sends at least, and per defender seen at the city.
  static const airBase = 2, airPerDefender = 2;

  static int _tileKey(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);

  /// Free land tiles within 3 of [target] out of tower reach, nearest first.
  List<Position> _safeSpots(AiView v, Position target) {
    final spots = <Position>[];
    final scan = MapScan(s.state);
    for (var d = 0; d <= 3; d++) {
      for (final l in scan.ring(target, d)) {
        if (s.state.map.getTile(l).type == TileType.water && !s.state.hasDamAt(l)) continue;
        if (v.inTowerRange(l)) continue;
        if (NavalRules.canLandAlone(s.state, s.playerId, l)) spots.add(l);
      }
    }
    return spots;
  }

  /// The city of the rival a drop can take, and how many paratroopers it
  /// needs: within reach of the plane from an airfield, with a landing place
  /// out of tower fire, not left alone after a failed drop, and with few
  /// enough defenders for one plane's load. The fewest defenders first, then
  /// the nearest to an airfield. Null if there is none.
  (Position, int)? _airTarget(AiView v) {
    final owner = plan.targetOwner;
    if (owner == null || _airfields(s.state.buildings, s.playerId).isEmpty) return null;
    final reach = UnitSpecs.of(UnitType.transportPlane).fuel + UnitSpecs.of(UnitType.paratrooper).dropRange + 3;
    (Position, int)? best;
    var bestScore = 1 << 30;
    for (final c in v.citiesOf(owner)) {
      final key = _tileKey(c.position);
      if ((mem.airPause[key] ?? -1) > v.turn) continue;
      final home = _homeDistance(c.position);
      if (home > reach) continue;
      var defenders = 0;
      for (final e in v.visibleEnemyUnits) {
        if (e.ownerID == owner && e.isCombatUnit && !e.isAir && e.position.manhattanDistance(c.position) <= 3) {
          defenders++;
        }
      }
      final need = airBase + airPerDefender * defenders + (mem.airExtra[key] ?? 0);
      if (need > airliftLoad) continue;
      if (_safeSpots(v, c.position).isEmpty) continue;
      final score = need * 100 + home;
      if (score < bestScore) {
        bestScore = score;
        best = (c.position, need);
      }
    }
    return best;
  }

  /// How the last drop went: its city taken (done), or every paratrooper of
  /// it dead with the city still standing (that city is left alone for a
  /// while, and the next drop on it needs one more).
  void _judgeDrop(AiView v) {
    final drop = mem.airDrop;
    if (drop == null) return;
    final key = _tileKey(drop.$2);
    final standing = v.enemyCities.any((c) => c.position == drop.$2);
    if (!standing) {
      mem.airDrop = null;
      mem.airExtra.remove(key);
      return;
    }
    if (drop.$3.any((id) => _unit(id) != null)) return;
    mem.airDrop = null;
    mem.airPause[key] = v.turn + airPauseRounds;
    mem.airExtra[key] = (mem.airExtra[key] ?? 0) + 1;
  }

  /// Paratroopers on the ground: those of the last drop fight for its city;
  /// the others walk to a transport plane at an airfield and wait there.
  void _paratroopers() {
    // "AI defends": they fight and walk home with the army (see [MilitaryModule.run]).
    if (plan.defendOnly) return;
    final drop = mem.airDrop;
    for (final para in AiView(s.state, s.playerId).unitsOf(UnitType.paratrooper)) {
      if (s.state.isEmbarked(para.id) || !para.canAct) continue;
      if (drop != null && drop.$3.contains(para.id)) {
        _paraFight(para.id, drop.$2);
      } else {
        _paraWait(para.id);
      }
    }
  }

  void _paraWait(String id) {
    final para = _unit(id);
    if (para == null) return;
    Position? plane;
    for (final p in AiView(s.state, s.playerId).unitsOf(UnitType.transportPlane)) {
      if (_homeDistance(p.position) != 0) continue;
      if (plane == null || p.position.manhattanDistance(para.position) < plane.manhattanDistance(para.position)) {
        plane = p.position;
      }
    }
    if (plane == null || plane.manhattanDistance(para.position) <= 1) return;
    final step = MapScan(s.state).stepToAttack(para, plane, 1);
    if (step != null && step != para.position) s.move(para.id, step);
  }

  /// Strikes an enemy in reach, else walks on toward [target] (out of tower
  /// fire where it can) and strikes what is in reach then.
  void _paraFight(String id, Position target) {
    bool strike() {
      final u = _unit(id);
      if (u == null || !u.canAct) return true;
      final range = u.combatCapability?.attackRange ?? 1;
      final v = AiView(s.state, s.playerId);
      Unit? foe;
      for (final e in v.visibleEnemyUnits) {
        if (s.state.isEmbarked(e.id) || !CombatSystem.canHit(u, e)) continue;
        if (e.position.manhattanDistance(u.position) > range) continue;
        if (foe == null || (e.currentHealth < foe.currentHealth)) foe = e;
      }
      if (foe != null) return s.attack(id, foe.position);
      // A city falls by damage: strike it once in reach.
      if (u.position.manhattanDistance(target) <= range &&
          v.enemyBuildings.any((b) => b.position == target && b.type == BuildingType.cityCenter)) {
        return s.attack(id, target);
      }
      return false;
    }

    if (strike()) return;
    final u = _unit(id);
    if (u == null || !u.canAct) return;
    final v = AiView(s.state, s.playerId);
    final range = u.combatCapability?.attackRange ?? 1;
    final step = MapScan(s.state, danger: v.inTowerRange).stepToAttack(u, target, range) ??
        MapScan(s.state).stepToAttack(u, target, range);
    if (step != null && step != u.position) s.move(id, step);
    strike();
  }
}
