import '../../models/buildings/building.dart';
import '../../models/buildings/building_abilities.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../commands/game_command.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/movement_rules.dart';
import '../../rules/naval_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/territory_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/unit_upgrade_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'counter_picker.dart';
import 'covert_module.dart';
import 'map_scan.dart';
import 'unit_places.dart';
import '../../models/same_sort.dart';

/// The AI at sea: fishing boats feed it from the water, and a few warships
/// from the harbour bombard what stands near the coast (the military module
/// moves and fires them like the land army).
class FleetModule {
  final AgentSession s;
  final AiPlan plan;
  final AiMemory mem;

  FleetModule(this.s, this.plan, this.mem);

  static const _foodFloor = 120;

  void run({bool combatOnly = false}) {
    if (plan.defendOnly) {
      _bringHome(AiView(s.state, s.playerId));
      return;
    }
    if (!plan.wantsResearch) return;
    final v = AiView(s.state, s.playerId);
    // Without a city there is nothing to feed ships from.
    if (v.myCities.isEmpty || v.buildingCount(BuildingType.harbour) == 0) return;
    if (!combatOnly) {
      _train(v);
      for (final boat in AiView(s.state, s.playerId).unitsOf(UnitType.fishingBoat)) {
        fish(boat.id);
      }
    }
    seaLift(combatOnly: combatOnly);
  }

  /// "AI defends": loaded boats sail back and put their troops ashore on my own land.
  void _bringHome(AiView v) {
    for (final boat in v.myUnits.where((u) => u.isNaval && NavalRules.capacity(u.type) > 0).toList()) {
      var b = UnitPlaces.find(s.state.units, boat.id);
      if (b == null || !b.canAct || NavalRules.cargoOf(s.state, b.id).isEmpty) continue;
      final city = v.nearestCity(b.position);
      if (city == null || _putAshore(b, city.position)) continue;
      final mooring = _mooring(b, city.position);
      final path = mooring == null ? null : PathFinder.path(s.state, b, mooring);
      // Too far out for the search: closer to home first.
      final leg = path == null || path.isEmpty
          ? MapScan(s.state).stepToward(b, city.position)
          : MovementRules.legEnd(s.state, b, path);
      if (leg != null) s.move(b.id, leg);
      b = UnitPlaces.find(s.state.units, boat.id);
      if (b != null) _putAshore(b, city.position);
    }
  }

  /// How far (action points of sailing) a shore is searched for.
  static const _mooringSearch = 40;

  /// The water tile [boat] reaches soonest from which troops can step onto my land; a way round a coast counts, the distance
  /// as the crow flies does not.
  Position? _mooring(Unit boat, Position home) {
    Position? best;
    var cost = 1 << 30;
    for (final e in PathFinder.reachable(s.state, boat, _mooringSearch).entries) {
      if (e.value >= cost || _homeShore(e.key, home).isEmpty) continue;
      best = e.key;
      cost = e.value;
    }
    return best;
  }

  /// The free tiles of my land right beside [water].
  List<Position> _homeShore(Position water, Position home) =>
      [for (final p in _shore(water, home)) if (plan.mayTarget(s.state, s.playerId, p)) p];

  /// Unloads [boat] onto the free tiles of my land beside it; false when nobody got off.
  bool _putAshore(Unit boat, Position home) {
    var landed = false;
    for (final passenger in NavalRules.cargoOf(s.state, boat.id)) {
      final spots = _homeShore(boat.position, home);
      if (spots.isEmpty) break;
      if (s.issue(Disembark(s.playerId, passenger.id, spots.first)).ok) landed = true;
    }
    return landed;
  }

  // ---- training ---------------------------------------------------------------

  void _train(AiView v) {
    final harbours = v.myBuildings.where((b) => b.type == BuildingType.harbour).toList();
    final fishers = v.unitCount(UnitType.fishingBoat);
    final fishWanted = (harbours.length * 2).clamp(0, 4);
    if (fishers < fishWanted && _hasFishNear(v, harbours)) {
      _trainOne(v, harbours, UnitType.fishingBoat);
    }
    // Carriers serve an existing air force. Keep them out of the ordinary ship
    // ranking below, which otherwise bypasses both the threshold and the cap.
    if (plan.profile.arsenal.usesCarriers && v.unitCount(UnitType.carrier) == 0 &&
        v.myUnits.where((u) => u.isAir).take(4).length == 4) {
      _trainOne(v, harbours, UnitType.carrier);
    }
    // A detector once a stealth unit has been seen, or was found on our land (6.5, from `basic`): one destroyer, then a second when it keeps coming.
    if (plan.profile.arsenal.wantsDetectors && CovertModule.recent(mem, s.state.turn) && v.unitCount(UnitType.destroyer) < 2) {
      _trainOne(v, harbours, UnitType.destroyer);
    }
    // A full surface fleet must not crowd out the first covert scout.
    if (plan.profile.arsenal.crossesCovertly && v.unitCount(UnitType.submarine) == 0) {
      _trainOne(v, harbours, UnitType.submarine);
    }
    // A full fleet can still add one long-range ship during a war.
    if (canUseMissileSubmarine(v, plan) && v.unitCount(UnitType.missileSubmarine) == 0) {
      _trainOne(v, harbours, UnitType.missileSubmarine);
    }
    // A small fleet once the army is real: ships can wreck buildings on the coast.
    final shipsWanted = ((v.army.length ~/ 8 + mem.knobs.seaBase) * mem.knobs.seaFactor).round().clamp(0, 5 + mem.knobs.seaBase);
    if (v.navy.length < shipsWanted && plan.phase != AiPhase.found) {
      for (final t in _shipOptions(v, harbours)) {
        if (ResearchRules.canTrain(s.state, s.playerId, t) && _trainOne(v, harbours, t)) break;
      }
    }
  }

  static bool canUseMissileSubmarine(AiView view, AiPlan plan) =>
      plan.profile.arsenal.usesStrategicStrikes && view.opponents.isNotEmpty;

  /// The armed ships that this AI may train, best first. The arsenal concept (stage 1, 6.5): at `ArsenalSkill.none` (Very easy and
  /// Easy) exactly the list of before, the galleon and then the warship; from `basic` the types of today first and then the other armed
  /// ships that the harbour trains (the cruiser and the flak cruiser, and those of the later stages), ordered by `CounterPicker`.
  List<UnitType> _shipOptions(AiView v, List<Building> harbours) {
    const today = [UnitType.galleon, UnitType.warship];
    if (harbours.isEmpty || harbours.first is! UnitTrainer) return today;
    final trainer = harbours.first as UnitTrainer;
    if (plan.profile.arsenal == ArsenalSkill.none) {
      return {for (final t in today) UnitUpgradeRules.trainingChoice(s.state, s.playerId, trainer, t)}.toList();
    }
    final rest = [
      for (final t in trainer.trainableUnits)
        if (t != UnitType.carrier && t != UnitType.missileSubmarine && !today.contains(t) && UnitFactory.isCombatUnit(t) && UnitSpecs.of(t).domain == UnitDomain.water) t,
    ];
    // The units that the AI can train now (6.5): an untrainable type is not ranked (and costs no id draw).
    return CounterPicker.rank(v, plan.profile, [for (final t in [...today, ...rest]) if (ResearchRules.canTrain(s.state, s.playerId, t) && !UnitUpgradeRules.replacedIn(s.state, s.playerId, trainer, t)) t],
        costOf: (t) => trainer.getTrainingCost(t).values.fold(0, (a, b) => a + b).toDouble());
  }

  bool _hasFishNear(AiView v, List<Building> harbours) {
    for (final h in harbours) {
      for (var d = 1; d <= 10; d++) {
        for (final p in _ring(h.position, d)) {
          if (_isFish(s.state.map.getTile(p))) return true;
        }
      }
    }
    return false;
  }

  bool _trainOne(AiView v, List<Building> harbours, UnitType type) {
    if (!ResearchRules.canTrain(s.state, s.playerId, type)) return false;
    if (v.amount(ResourceType.food) - UnitFactory.getUnitFoodCost(type) < _foodFloor) return false;
    final extra = (UnitFactory.createUnit(type, Position(x: 0, y: 0), ownerID: s.playerId)
                .spec
                .upkeep *
            ResearchRules.upkeepFactor(s.state, s.playerId))
        .ceil();
    final net = UpkeepRules.netFood(s.state, s.playerId) - extra;
    if (net < 0 && v.amount(ResourceType.food) < -net * 25) return false;
    for (final h in harbours) {
      if (v.underTowerFire(h.position)) continue;
      if (s.train(h.id, type)) return true;
    }
    return false;
  }

  // ---- fishing ----------------------------------------------------------------

  static bool _isFish(Tile t) =>
      t.type == TileType.water && t.resourceType == ResourceType.food && t.resourceAmount > 0;

  Iterable<Position> _ring(Position c, int d) sync* {
    for (var dx = -d; dx <= d; dx++) {
      final dy = d - dx.abs();
      yield Position(x: c.x + dx, y: c.y + dy);
      if (dy != 0) yield Position(x: c.x + dx, y: c.y - dy);
    }
  }

  /// Catches fish with one boat until its action points are used.
  void fish(String id) {
    var boat = UnitPlaces.find(s.state.units, id);
    if (boat == null || !boat.canAct) return;
    // A catch every action point; swim on when the tile is empty.
    for (var guard = 0; guard < 6; guard++) {
      boat = UnitPlaces.find(s.state.units, id);
      if (boat == null || !boat.canAct) return;
      if (_isFish(s.state.map.getTile(boat.position)) && s.harvest(boat.id)) continue;
      final target = _nearestFish(boat);
      if (target == null) return;
      if (!s.move(boat.id, target)) return;
    }
  }

  Position? _nearestFish(Unit boat) {
    final reach = PathFinder.reachable(s.state, boat, boat.actionsLeft - 1);
    Position? best;
    var bestD = 1 << 30;
    reach.forEach((p, cost) {
      if (p == boat.position || !_isFish(s.state.map.getTile(p))) return;
      final d = cost;
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    });
    if (best != null) return best;
    // None in reach: sail toward the nearest fish tile in sight.
    Position? far;
    final map = s.state.map, cx = boat.position.x, cy = boat.position.y;
    search:
    for (var d = 1; d <= 14; d++) {
      for (var dx = -d; dx <= d; dx++) {
        final dy = d - dx.abs();
        var p = Position(x: cx + dx, y: cy + dy);
        if (_isFish(map.getTile(p))) {
          far = p;
          break search;
        }
        if (dy == 0) continue;
        p = Position(x: cx + dx, y: cy - dy);
        if (_isFish(map.getTile(p))) {
          far = p;
          break search;
        }
      }
    }
    if (far == null) return null;
    var closest = boat.position;
    var closestD = boat.position.manhattanDistance(far);
    reach.forEach((p, cost) {
      final d = p.manhattanDistance(far!);
      if (p != boat.position && d < closestD) {
        closestD = d;
        closest = p;
      }
    });
    return closest == boat.position ? null : closest;
  }

  // ---- landings from the sea ---------------------------------------------------

  /// The sea is the way to the target: no way by land, but a coast near it.
  bool _seaWanted(AiView v) {
    final owner = plan.targetOwner;
    final probe = v.army.firstOrNull;
    if (owner == null || probe == null) return false;
    final target = v.attackTargetOf(owner, probe.position);
    return target != null && v.landWayShutOrLong(probe, target);
  }

  /// A free land tile with water beside it, close to [target], that [boat]
  /// can sail next to: (water tile to sail to, land tile to step onto).
  (Position, Position)? _landingSite(Unit boat, Position target) {
    final scan = MapScan(s.state);
    final canLand = _landingNear(target, 9);
    final candidates = <Position>[];
    for (var d = 1; d <= 9; d++) {
      for (final p in scan.ring(target, d)) {
        final t = scan.tile(p);
        if (!t.isWalkable || !canLand(p)) continue;
        candidates.add(p);
      }
    }
    var tested = 0;
    for (final land in candidates) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final w = Position(x: land.x + d.$1, y: land.y + d.$2);
        if (scan.tile(w).type != TileType.water) continue;
        if (w == boat.position || PathFinder.path(s.state, boat, w, maxNodes: 3000) != null) return (w, land);
        if (++tested >= 5) return null;
      }
    }
    return null;
  }

  /// [NavalRules.landing] for the tiles within [reach] of [target]: the same answers there, from the units and buildings
  /// there (the whole lists were put into sets for every look).
  bool Function(Position) _landingNear(Position target, int reach) {
    final state = s.state;
    int key(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);
    bool near(Position p) => (p.x - target.x).abs() + (p.y - target.y).abs() <= reach;
    final aboard = {for (final ids in state.cargo.values) ...ids};
    final standing = <int>{}, foreign = <int>{}, dams = <int>{};
    final units = state.units;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (near(u.position) && !aboard.contains(u.id)) standing.add(key(u.position));
    }
    final buildings = state.buildings;
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      if (!near(b.position)) continue;
      if (b.ownerID != s.playerId) foreign.add(key(b.position));
      if (b.type == BuildingType.dam) dams.add(key(b.position));
    }
    final closed = TerritoryRules.closedLand(state, s.playerId);
    return (p) {
      if (closed.closedAt(p.x, p.y)) return false;
      final k = key(p);
      if (!state.map.getTile(p).isWalkable && !dams.contains(k)) return false;
      return !standing.contains(k) && !foreign.contains(k);
    };
  }

  /// Soldiers board a boat at the harbour, sail to a coast by the target and
  /// step ashore there.
  void seaLift({bool combatOnly = false}) {
    // The hunt over the water (HuntModule) has the boats while it runs.
    if (mem.huntGoal != null) return;
    final v = AiView(s.state, s.playerId);
    final boats = v.myUnits
        .where((u) => u.isNaval && NavalRules.capacity(u.type) > 0)
        .toList();
    final carrying = boats.any((b) => NavalRules.cargoOf(s.state, b.id).isNotEmpty);
    if (!carrying && !_seaWanted(v)) return;
    final harbours = v.myBuildings.where((b) => b.type == BuildingType.harbour).toList();
    if (harbours.isEmpty) return;
    if (boats.isEmpty) {
      if (combatOnly) return;
      for (final t in const [UnitType.cruiser, UnitType.scoutBoat]) {
        if (_trainOne(v, harbours, t)) break;
      }
      return;
    }
    final owner = plan.targetOwner;
    for (final boat in boats) {
      var b = UnitPlaces.find(s.state.units, boat.id);
      if (b == null || !b.canAct || owner == null) continue;
      final target = v.attackTargetOf(owner, b.position);
      if (target == null) continue;
      final capacity = NavalRules.capacity(b.type);
      var cargo = NavalRules.cargoOf(s.state, b.id);
      final nearHome = harbours.any((h) => h.position.manhattanDistance(b!.position) <= 6);
      if (nearHome && cargo.length < capacity.clamp(1, 4)) {
        _board(v, b, capacity.clamp(1, 4));
        cargo = NavalRules.cargoOf(s.state, b.id);
      }
      if (cargo.length < capacity.clamp(1, 4) && nearHome) continue; // wait for a full boat
      final site = _landingSite(b, target);
      if (site == null) continue;
      if (b.position != site.$1) {
        final step = MapScan(s.state).stepToward(b, site.$1);
        if (step != null) s.move(b.id, step);
        b = UnitPlaces.find(s.state.units, boat.id);
        if (b == null || b.position != site.$1) continue;
      }
      for (final passenger in cargo) {
        final spots = _shore(b.position, target);
        if (spots.isEmpty) break;
        s.issue(Disembark(s.playerId, passenger.id, spots.first));
      }
    }
  }

  /// Free land tiles right beside [boat], nearest to [target] first.
  List<Position> _shore(Position boat, Position target) {
    final spots = [
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
        Position(x: boat.x + d.$1, y: boat.y + d.$2),
    ].where((p) => s.state.map.getTile(p).isWalkable && NavalRules.canLandOn(s.state, s.playerId, p)).toList();
    spots.sortSame((a, b) => a.manhattanDistance(target).compareTo(b.manhattanDistance(target)));
    return spots;
  }

  /// Draws soldiers to the boat: the nearest ones walk to a tile beside it and board.
  void _board(AiView v, Unit boat, int wanted) {
    final room = wanted - NavalRules.cargoOf(s.state, boat.id).length;
    if (room <= 0) return;
    var soldiers = v.army.where((u) => !u.isSiege && u.canAct).toList()
      ..sortSame((a, b) => a.position
          .manhattanDistance(boat.position)
          .compareTo(b.position.manhattanDistance(boat.position)));
    // Next logic: only as many soldiers as there is room for are drawn to the
    // boat. Every soldier that could not reach it this turn used to be
    // drafted and walk toward it, so for four seats the whole army left its
    // post (and in the defend phase none is sent at all).
    if (AiExperiment.on('draftFew')) {
      if (plan.phase == AiPhase.defend) return;
      soldiers = soldiers.take(room).toList();
    }
    var boarded = 0;
    for (final soldier in soldiers) {
      if (boarded >= room) break;
      mem.drafted.add(soldier.id);
      var u = UnitPlaces.find(s.state.units, soldier.id);
      if (u == null) continue;
      if (u.position.manhattanDistance(boat.position) > 1) {
        // A land tile beside the boat that the soldier can reach this turn.
        final reach = PathFinder.reachable(s.state, u, u.actionsLeft - 1); // keep a point to climb aboard
        Position? spot;
        var best = 1 << 30;
        for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final p = Position(x: boat.position.x + d.$1, y: boat.position.y + d.$2);
          final cost = reach[p];
          if (cost != null && cost < best && s.state.map.getTile(p).isWalkable) {
            best = cost;
            spot = p;
          }
        }
        if (spot == null) {
          final step = MapScan(s.state).stepToward(u, boat.position);
          if (step != null) s.move(u.id, step);
          continue;
        }
        if (!s.move(u.id, spot)) continue;
      }
      if (s.issue(Embark(s.playerId, u.id, boat.id)).ok) boarded++;
    }
  }
}
