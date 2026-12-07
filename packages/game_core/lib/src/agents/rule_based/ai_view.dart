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

  /// Ids of the other players that still own a city.
  List<String> get enemyOwnersWithCities =>
      enemyCities.map((b) => b.ownerID).toSet().toList();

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
      for (final c in citiesOf(owner)) {
        final mine = nearestCity(c.position);
        if (mine == null) continue;
        final d = mine.position.manhattanDistance(c.position);
        if (d < nearest) nearest = d;
      }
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
