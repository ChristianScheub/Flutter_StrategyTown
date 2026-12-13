import '../models/buildings/building.dart';
import '../models/buildings/city_center.dart';
import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/resource/resource.dart';
import '../models/resource/resources_collection.dart';
import '../services/score_service.dart';
import 'city_area.dart';
import 'diplomacy_rules.dart';

/// What the fall of a city does (see docs/city-fall.md):
///
/// * the city keeps its place but loses half its levels ([levelAfter]) and
///   half of the health of its new maximum,
/// * the buildings of its former owner outside the smaller core are
///   demolished, those inside go to the new owner,
/// * the new owner loots 1/N of every store of the former owner (N: the
///   cities he had before),
/// * a [CityCapture] is recorded for the round report.
class CityFall {
  CityFall._();

  /// The level a captured city of [level] has: half, rounded down, at least 1.
  static int levelAfter(int level) => level ~/ 2 < 1 ? 1 : level ~/ 2;

  /// The share of each store the new owner loots: 1 / [cities], rounded down.
  static Map<ResourceType, int> lootOf(ResourcesCollection stores, int cities) => {
        for (final t in ResourceType.values) t: cities < 1 ? 0 : stores.getAmount(t) ~/ cities,
      };

  /// What the capture of [cityId] by [taker] would do right now, or null when
  /// there is no such city. [CityFall.take] gives exactly this result.
  static CityFallPreview? preview(GameState state, String cityId, String taker) {
    CityCenter? city;
    for (final b in state.buildings) {
      if (b is CityCenter && b.id == cityId) city = b;
    }
    if (city == null) return null;
    final victim = city.ownerID;
    final newLevel = levelAfter(city.level);
    var made = Building.create(BuildingType.cityCenter, city.position, ownerID: taker).copyWith(id: city.id) as CityCenter;
    for (var l = 1; l < newLevel; l++) {
      made = made.upgrade() as CityCenter;
    }
    final health = (made.maxHealth / 2).round().clamp(1, made.maxHealth);
    final fallen = made.copyWith(currentHealth: health);

    final area = CityArea.of(state);
    final home = <Building>[];
    for (final b in state.buildings) {
      if (b.ownerID != victim || b.type == BuildingType.cityCenter) continue;
      if (area.homeCityOf(victim, b.position)?.id == cityId) home.add(b);
    }
    final after = state.copyWith(buildings: [for (final b in state.buildings) b.id == cityId ? fallen : b]);
    final core = {for (final p in CityArea.of(after).coreOf(cityId)) '${p.x},${p.y}'};
    final lost = <Building>[], gained = <Building>[];
    for (final b in home) {
      (core.contains('${b.position.x},${b.position.y}') ? gained : lost).add(b);
    }
    // Buildings of the victim inside the new core that another own city looked after.
    final homeIds = {for (final b in home) b.id};
    for (final b in state.buildings) {
      if (b.ownerID == victim &&
          b.type != BuildingType.cityCenter &&
          !homeIds.contains(b.id) &&
          core.contains('${b.position.x},${b.position.y}')) {
        gained.add(b);
      }
    }
    final cities = state.buildings.where((b) => b.type == BuildingType.cityCenter && b.ownerID == victim).length;
    return CityFallPreview(
      cityId: cityId,
      cityName: area.nameOf(cityId),
      taker: taker,
      victim: victim,
      oldLevel: city.level,
      newLevel: newLevel,
      oldRadius: CityArea.radiusFor(city.level),
      newRadius: CityArea.radiusFor(newLevel),
      newMaxHealth: made.maxHealth,
      newHealth: health,
      lostBuildings: List.unmodifiable(lost),
      keptBuildings: List.unmodifiable(gained),
      loot: lootOf(state.getPlayerResources(victim), cities),
      citiesBefore: cities,
      fallen: fallen,
    );
  }

  /// [taker] takes the city [cityId]: everything of [preview].
  static GameState take(GameState state, String cityId, String taker) {
    final p = preview(state, cityId, taker);
    if (p == null) return state;
    final original = state.buildings.firstWhere((b) => b.id == cityId);
    final scored = ScoreService.handleBuildingCapture(state, original, taker);
    final lostIds = {for (final b in p.lostBuildings) b.id};
    final keptIds = {for (final b in p.keptBuildings) b.id};
    var map = scored.map;
    for (final b in p.lostBuildings) {
      map = map.withTile(map.getTile(b.position).copyWith(hasBuilding: false));
    }
    final buildings = <Building>[];
    for (final b in scored.buildings) {
      if (lostIds.contains(b.id)) continue;
      if (b.id == cityId) {
        buildings.add(p.fallen);
      } else if (keptIds.contains(b.id)) {
        buildings.add(b.copyWith(ownerID: taker));
      } else {
        buildings.add(b);
      }
    }
    final moved = {cityId, ...keptIds};
    var next = scored.copyWith(
      map: map,
      buildings: buildings,
      autoRepair: scored.autoRepair.any(moved.contains) ? scored.autoRepair.where((i) => !moved.contains(i)).toSet() : null,
      capitals: scored.capitals[p.victim] == cityId ? ({...scored.capitals}..remove(p.victim)) : null,
    );
    // The loot: the victim loses the share, the taker gets it (up to the limit).
    final victimStores = next.getPlayerResources(p.victim);
    final takerStores = next.getPlayerResources(taker);
    var from = victimStores, to = takerStores;
    for (final e in p.loot.entries) {
      if (e.value <= 0) continue;
      from = from.subtract(e.key, e.value);
      to = to.add(e.key, e.value);
    }
    next = next.updatePlayerResources(p.victim, from).updatePlayerResources(taker, to);
    next = DiplomacyRules.recordCityTaken(next, taker, p.victim);
    return next.copyWith(
      events: next.events.withCapture(CityCapture(
        round: state.turn,
        cityId: cityId,
        cityName: p.cityName,
        x: original.position.x,
        y: original.position.y,
        taker: taker,
        victim: p.victim,
        oldLevel: p.oldLevel,
        newLevel: p.newLevel,
        newRadius: p.newRadius,
        loot: p.loot,
        lost: [for (final b in p.lostBuildings) LostBuilding(type: b.type.name, level: b.level, x: b.position.x, y: b.position.y)],
        gained: p.keptBuildings.length,
      )),
    );
  }
}

/// What the fall of a city would do (for a preview in the UI) and does.
class CityFallPreview {
  final String cityId;
  final String cityName;
  final String taker;
  final String victim;
  final int oldLevel;
  final int newLevel;
  final int oldRadius;
  final int newRadius;
  final int newMaxHealth;

  /// Half of [newMaxHealth].
  final int newHealth;

  /// The buildings of the former owner that are demolished.
  final List<Building> lostBuildings;

  /// The buildings of the former owner that stay and go to the taker.
  final List<Building> keptBuildings;

  /// What the taker loots from each store (before the store limit).
  final Map<ResourceType, int> loot;

  /// How many cities the former owner has before the capture (N of 1/N).
  final int citiesBefore;

  /// The city as it will stand (new level, owner and health).
  final CityCenter fallen;

  const CityFallPreview({
    required this.cityId,
    required this.cityName,
    required this.taker,
    required this.victim,
    required this.oldLevel,
    required this.newLevel,
    required this.oldRadius,
    required this.newRadius,
    required this.newMaxHealth,
    required this.newHealth,
    required this.lostBuildings,
    required this.keptBuildings,
    required this.loot,
    required this.citiesBefore,
    required this.fallen,
  });

  int get lostCount => lostBuildings.length;
}
