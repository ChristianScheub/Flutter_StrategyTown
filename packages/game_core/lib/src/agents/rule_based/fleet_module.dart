import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_view.dart';

/// The AI at sea: fishing boats feed it from the water, and a few warships
/// from the harbour bombard what stands near the coast (the military module
/// moves and fires them like the land army).
class FleetModule {
  final AgentSession s;
  final AiPlan plan;

  FleetModule(this.s, this.plan);

  static const _foodFloor = 120;

  void run() {
    if (!plan.wantsResearch) return;
    final v = AiView(s.state, s.playerId);
    if (v.buildingCount(BuildingType.harbour) == 0) return;
    _train(v);
    for (final boat in AiView(s.state, s.playerId).unitsOf(UnitType.fishingBoat)) {
      fish(boat.id);
    }
  }

  // ---- training ---------------------------------------------------------------

  void _train(AiView v) {
    final harbours = v.myBuildings.where((b) => b.type == BuildingType.harbour).toList();
    final fishers = v.unitCount(UnitType.fishingBoat);
    final fishWanted = (harbours.length * 2).clamp(0, 4);
    if (fishers < fishWanted && _hasFishNear(v, harbours)) {
      _trainOne(v, harbours, UnitType.fishingBoat);
    }
    // A small fleet once the army is real: ships can wreck buildings on the coast.
    final shipsWanted = (v.army.length ~/ 8).clamp(0, 3);
    if (v.navy.length < shipsWanted && plan.phase != AiPhase.found) {
      for (final t in const [UnitType.galleon, UnitType.warship]) {
        if (ResearchRules.canTrain(s.state, s.playerId, t) && _trainOne(v, harbours, t)) break;
      }
    }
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
    final extra = (UnitFactory.createUnit(type, v.myCities.first.position, ownerID: s.playerId)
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
    var boat = s.state.units.where((u) => u.id == id).firstOrNull;
    if (boat == null || !boat.canAct) return;
    // A catch every action point; swim on when the tile is empty.
    for (var guard = 0; guard < 6; guard++) {
      boat = s.state.units.where((u) => u.id == id).firstOrNull;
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
      if (cost == 0 || !_isFish(s.state.map.getTile(p))) return;
      final d = cost;
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    });
    if (best != null) return best;
    // None in reach: sail toward the nearest fish tile in sight.
    Position? far;
    for (var d = 1; d <= 14 && far == null; d++) {
      for (final p in _ring(boat.position, d)) {
        if (_isFish(s.state.map.getTile(p))) {
          far = p;
          break;
        }
      }
    }
    if (far == null) return null;
    var closest = boat.position;
    var closestD = boat.position.manhattanDistance(far);
    reach.forEach((p, cost) {
      final d = p.manhattanDistance(far!);
      if (cost > 0 && d < closestD) {
        closestD = d;
        closest = p;
      }
    });
    return closest == boat.position ? null : closest;
  }
}
