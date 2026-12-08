import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';

/// A read-only snapshot of the game from one player's point of view.
///
/// Cheap to rebuild, so the AI creates a fresh one whenever it needs current
/// information after issuing commands. There is no fog of war in the game,
/// so the view contains everything (the AI is omniscient, like the UI).
class AiView {
  final GameState state;
  final String me;

  AiView(this.state, this.me);

  late final List<Unit> myUnits = state.units.where((u) => u.ownerID == me).toList();
  late final List<Building> myBuildings =
      state.buildings.where((b) => b.ownerID == me).toList();
  late final List<Unit> enemyUnits = state.units.where((u) => u.ownerID != me).toList();
  late final List<Building> enemyBuildings =
      state.buildings.where((b) => b.ownerID != me).toList();

  List<Building> get myCities =>
      myBuildings.where((b) => b.type == BuildingType.cityCenter).toList();
  List<Building> get enemyCities =>
      enemyBuildings.where((b) => b.type == BuildingType.cityCenter).toList();

  int buildingCount(BuildingType t) => myBuildings.where((b) => b.type == t).length;
  int unitCount(UnitType t) => myUnits.where((u) => u.type == t).length;
  List<Unit> unitsOf(UnitType t) => myUnits.where((u) => u.type == t).toList();

  int get turn => state.turn;

  /// The mineral that is currently more urgently needed: stone for
  /// buildings first, then iron for soldiers.
  ResourceType get scarceMineral => amount(ResourceType.stone) < 150
      ? ResourceType.stone
      : (amount(ResourceType.iron) < 250 ? ResourceType.iron : ResourceType.stone);

  int amount(ResourceType t) => state.getPlayerResources(me).getAmount(t);

  bool canAfford(Map<ResourceType, int> cost) =>
      state.getPlayerResources(me).hasEnoughMultiple(cost);

  /// Fighting units that belong to the army (commanders are builders).
  List<Unit> get army => myUnits
      .where((u) => u.isCombatUnit && u.type != UnitType.commander)
      .toList();

  static double strengthOf(Unit u) {
    final cap = u.combatCapability;
    if (cap == null) return 0;
    return cap.attackValue * 1.5 + cap.defenseValue + cap.currentHealth / 10;
  }

  double get armyStrength => army.fold(0.0, (s, u) => s + strengthOf(u));

  /// Ids of the other players that still own anything (a city, a barracks, any
  /// building or any unit), so a player who lost the capital is still a target.
  List<String> get enemyOwnersWithCities => {
        ...enemyBuildings.map((b) => b.ownerID),
        ...enemyUnits.where((u) => u.isCombatUnit).map((u) => u.ownerID),
      }.toList();

  /// Where to hit [owner] next: a city first, then a barracks, then any other
  /// building, then fighters. Nearest to [from] within each kind.
  Position? attackTargetOf(String owner, Position from) {
    final buildings = enemyBuildings.where((b) => b.ownerID == owner).toList();
    for (final kind in [BuildingType.cityCenter, BuildingType.barracks]) {
      final of = buildings.where((b) => b.type == kind).toList();
      if (of.isNotEmpty) return _nearest(of.map((b) => b.position), from);
    }
    if (buildings.isNotEmpty) return _nearest(buildings.map((b) => b.position), from);
    final fighters = enemyUnits.where((u) => u.ownerID == owner && u.isCombatUnit);
    return fighters.isEmpty ? null : _nearest(fighters.map((u) => u.position), from);
  }

  Position _nearest(Iterable<Position> ps, Position from) {
    var best = ps.first;
    for (final p in ps) {
      if (p.manhattanDistance(from) < best.manhattanDistance(from)) best = p;
    }
    return best;
  }

  List<Building> citiesOf(String owner) =>
      enemyCities.where((b) => b.ownerID == owner).toList();

  double armyStrengthOf(String owner) => enemyUnits
      .where((u) => u.ownerID == owner && u.isCombatUnit)
      .fold(0.0, (s, u) => s + strengthOf(u));

  int armySizeOf(String owner) =>
      enemyUnits.where((u) => u.ownerID == owner && u.isCombatUnit).length;

  /// Rough defensive value of an enemy's army plus its towers.
  double defenceOf(String owner) =>
      armyStrengthOf(owner) +
      12.0 *
          enemyBuildings
              .where((b) => b.ownerID == owner && b.type == BuildingType.defensiveTower)
              .length;

  /// The enemy that is easiest and closest to attack, or null.
  String? weakestNeighbour() {
    String? best;
    var bestScore = double.infinity;
    for (final owner in enemyOwnersWithCities) {
      var nearest = 1 << 30;
      for (final mine in myCities) {
        final target = attackTargetOf(owner, mine.position);
        if (target == null) continue;
        final d = mine.position.manhattanDistance(target);
        if (d < nearest) nearest = d;
      }
      if (nearest == 1 << 30) continue;
      final score = defenceOf(owner) + 0.8 * nearest;
      if (score < bestScore) {
        bestScore = score;
        best = owner;
      }
    }
    return best;
  }

  /// Enemy fighting units that could be a danger.
  List<Unit> get enemyArmy => enemyUnits.where((u) => u.isCombatUnit).toList();

  double get enemyArmyStrength => enemyArmy.fold(0.0, (s, u) => s + strengthOf(u));

  /// Enemy fighting units close to anything of mine, nearest first.
  List<Unit> threatsNear({int radius = 9}) {
    final anchors = [
      ...myBuildings.map((b) => b.position),
      ...myUnits.where((u) => !u.isCombatUnit).map((u) => u.position),
    ];
    final threats = enemyArmy
        .where((e) => anchors.any((a) => a.manhattanDistance(e.position) <= radius))
        .toList();
    threats.sort((a, b) => _distToNearestOwn(a.position).compareTo(_distToNearestOwn(b.position)));
    return threats;
  }

  int _distToNearestOwn(Position p) {
    var best = 1 << 30;
    for (final b in myBuildings) {
      final d = b.position.manhattanDistance(p);
      if (d < best) best = d;
    }
    return best;
  }

  /// How many of my buildings stand within [radius] of [center]
  /// (optionally only of one [type]).
  int buildingsNear(Position center, {int radius = 8, BuildingType? type}) =>
      myBuildings
          .where((b) =>
              (type == null || b.type == type) &&
              b.position.manhattanDistance(center) <= radius)
          .length;

  /// My cities, least built-up first (ties: nearest to [from] first). New and
  /// captured cities get workers and buildings before the already busy ones.
  List<Building> citiesNeedingGrowth(Position from, {BuildingType? type}) {
    final list = [...myCities];
    list.sort((a, b) {
      final c = buildingsNear(a.position, type: type)
          .compareTo(buildingsNear(b.position, type: type));
      return c != 0
          ? c
          : a.position.manhattanDistance(from).compareTo(b.position.manhattanDistance(from));
    });
    return list;
  }

  /// The nearest of my cities to [p], or null if I have none.
  Building? nearestCity(Position p) {
    Building? best;
    var bestD = 1 << 30;
    for (final c in myCities) {
      final d = c.position.manhattanDistance(p);
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    return best;
  }
}
