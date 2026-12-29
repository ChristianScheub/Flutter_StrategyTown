import 'capital_rules.dart';
import 'objectives/objective_library.dart';
import 'strike_rules.dart';
import '../models/list_changes.dart';
import '../models/buildings/barracks.dart';
import '../models/buildings/building.dart';
import '../models/buildings/missile_silo.dart';
import '../models/buildings/city_building.dart';
import '../models/buildings/city_center.dart';
import '../models/buildings/defensive_tower.dart';
import '../models/buildings/farm.dart';
import '../models/buildings/fortress.dart';
import '../models/buildings/airfield.dart';
import '../models/buildings/flak_tower.dart';
import '../models/buildings/harbour.dart';
import '../models/buildings/library.dart';
import '../models/buildings/market.dart';
import '../models/buildings/masons_lodge.dart';
import '../models/buildings/mill.dart';
import '../models/buildings/sawmill.dart';
import '../models/buildings/lumber_camp.dart';
import '../models/buildings/mine.dart';
import '../models/buildings/university.dart';
import '../models/buildings/wall.dart';
import '../models/game/game_state.dart';
import '../models/game/type_counts.dart';
import 'event_rules.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import 'territory.dart';
import 'territory_source.dart';
import '../models/resource/resource.dart';
import '../models/units/civilian/architect.dart';
import '../models/units/civilian/farmer.dart';
import '../models/units/civilian/lumberjack.dart';
import '../models/units/civilian/miner.dart';
import '../models/units/military/soldier.dart';
import '../models/units/unit.dart';
import '../models/units/unit_abilities.dart';
import '../services/score_service.dart';
import 'action_result.dart';
import 'air/air_bases.dart';
import 'city_area.dart';
import 'city_names.dart';
import 'research_rules.dart';
import 'rule_helpers.dart';

/// How a unit type builds a given building: which unit may do it, whether the
/// unit is used up, and what the building looks like. One table instead of one
/// method per building type.
class _BuildSpec {
  final bool Function(Unit) unitMatches;
  final bool consumesUnit;
  final int Function(Unit) actionCost;
  final Building Function(Position, String ownerId, Tile tile) create;

  const _BuildSpec({
    required this.unitMatches,
    required this.create,
    this.consumesUnit = false,
    required this.actionCost,
  });
}

final Map<BuildingType, _BuildSpec> _buildSpecs = {
  BuildingType.farm: _BuildSpec(
    unitMatches: (u) => u is Farmer,
    consumesUnit: true,
    actionCost: (_) => 1,
    create: (p, o, _) => Farm.create(p, ownerID: o),
  ),
  BuildingType.lumberCamp: _BuildSpec(
    unitMatches: (u) => u is Lumberjack,
    consumesUnit: true,
    actionCost: (_) => 1,
    create: (p, o, _) => LumberCamp.create(p, ownerID: o),
  ),
  BuildingType.mine: _BuildSpec(
    unitMatches: (u) => u is Miner,
    consumesUnit: true,
    actionCost: (_) => 1,
    create: (p, o, tile) => Mine.create(p,
        isIronMine: tile.resourceType == ResourceType.iron, ownerID: o),
  ),
  BuildingType.barracks: _BuildSpec(
    unitMatches: (u) => u is Commander,
    actionCost: (_) => 2,
    create: (p, o, _) => Barracks.create(p, ownerID: o),
  ),
  BuildingType.defensiveTower: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.defensiveTower),
    create: (p, o, _) => DefensiveTower.create(p, ownerID: o),
  ),
  BuildingType.wall: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.wall),
    create: (p, o, _) => Wall.create(p, ownerID: o),
  ),
  BuildingType.library: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.library),
    create: (p, o, _) => Library.create(p, ownerID: o),
  ),
  BuildingType.university: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.university),
    create: (p, o, _) => University.create(p, ownerID: o),
  ),
  BuildingType.sawmill: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.sawmill),
    create: (p, o, _) => Sawmill.create(p, ownerID: o),
  ),
  BuildingType.mill: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.mill),
    create: (p, o, _) => Mill.create(p, ownerID: o),
  ),
  BuildingType.masonsLodge: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.masonsLodge),
    create: (p, o, _) => MasonsLodge.create(p, ownerID: o),
  ),
  BuildingType.market: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.market),
    create: (p, o, _) => Market.create(p, ownerID: o),
  ),
  BuildingType.harbour: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.harbour),
    create: (p, o, _) => Harbour.create(p, ownerID: o),
  ),
  BuildingType.airfield: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.airfield),
    create: (p, o, _) => Airfield.create(p, ownerID: o),
  ),
  BuildingType.flakTower: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.flakTower),
    create: (p, o, _) => FlakTower.create(p, ownerID: o),
  ),
  BuildingType.fortress: _BuildSpec(
    unitMatches: (u) => u is Architect,
    actionCost: (u) => (u as Architect).getBuildActionCost(BuildingType.fortress),
    create: (p, o, _) => Fortress.create(p, ownerID: o),
  ),
  for (final t in CityBuilding.cityLifeTypes)
    t: _BuildSpec(
      unitMatches: (u) => u is Architect,
      actionCost: (u) => (u as Architect).getBuildActionCost(t),
      create: (p, o, _) => CityBuilding.create(t, p, ownerID: o),
    ),
};

class BuildRules {
  BuildRules._();

  /// Whether [position] has open water right next to it (up, down, left,
  /// right): a sea or a lake, not a river of one or two tiles (see
  /// `TileMap.isOpenWater`).
  static bool touchesWater(GameState state, Position position) {
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (state.map.isOpenWater(position.x + d.$1, position.y + d.$2)) return true;
    }
    return false;
  }

  /// How many of a building type a player may have at most (the others have
  /// no limit). The libraries hold all knowledge: it is lost only when the
  /// last one is gone.
  static const Map<BuildingType, int> maxPerPlayer = {
    BuildingType.library: 3,
    // Only the best three of each kind raise the yield: a fourth would
    // be wasted.
    BuildingType.mill: 3,
    BuildingType.sawmill: 3,
    BuildingType.masonsLodge: 3,
  };

  /// Whether [playerId] already has as many of [type] as allowed.
  static bool _onlyOnce(GameState state, String playerId, BuildingType type) {
    final max = maxPerPlayer[type];
    if (max == null) return false;
    var count = 0;
    for (final b in state.buildings) {
      if (b.ownerID == playerId && b.type == type && ++count >= max) return true;
    }
    return false;
  }

  /// The buildings that claim land and must touch land of an own city, tower or fortress when they are built: a farm may
  /// start on free land, a tower may not hop across the map from farm to farm.
  static const Set<BuildingType> _needsLink = {BuildingType.defensiveTower, BuildingType.fortress};

  /// The four tiles right next to a tile (up, down, left, right).
  static const List<(int, int)> _around = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  /// Whether [p] or a tile right next to it is land of a city, tower or fortress of [playerId]: what claims the tile, not what
  /// stands on it (a wall or a farm on city land does not make it the land of a farm).
  static bool _linked(Territory land, String playerId, Position p) {
    bool holds(Position at) {
      final source = land.claimSourceAt(at);
      return source != null && source.ownerId == playerId && (source.tier == SourceTier.city || source.tier == SourceTier.fortification);
    }

    return holds(p) || _around.any((d) => holds(Position(x: p.x + d.$1, y: p.y + d.$2)));
  }

  /// Why [playerId] may not put [type] at [position] because of the land, or
  /// null when the place is right (whoever builds there, a unit or the player's
  /// order; [buildAtError] adds what an order without a unit needs):
  /// * nobody builds on another player's land, a city's tiles or any other, nor on the tile of another player's building
  ///   ([ActionError.foreignCityArea], [ActionError.foreignTerritory]);
  /// * a tower or fortress touches land of an own city, tower or fortress ([ActionError.notLinked]);
  /// * city buildings stand on an own city tile, a harbour also right next to
  ///   one ([ActionError.notInCityArea]);
  /// * farms, fortresses and airfields do not stand on a city tile
  ///   ([ActionError.reservedForCity]);
  /// * a city holds one university (two from a town), and a landmark needs a
  ///   city of level 5 with a free landmark place ([ActionError.cityLimit],
  ///   [ActionError.cityTooSmall]); each landmark once per player
  ///   ([ActionError.alreadyBuilt]), the lighthouse at the coast.
  static ActionError? zoneError(GameState state, String playerId, BuildingType type, Position position) {
    final area = CityArea.of(state);
    final city = area.cityAt(position);
    if (city != null && city.ownerID != playerId) return ActionError.foreignCityArea;
    final land = Territory.of(state);
    final holder = land.ownerAt(position);
    if (holder != null && holder != playerId) return ActionError.foreignTerritory;
    if (_needsLink.contains(type) && !_linked(land, playerId, position)) return ActionError.notLinked;
    if (type == BuildingType.harbour) {
      if (city != null) return null;
      for (final d in _around) {
        if (area.ownerAt(Position(x: position.x + d.$1, y: position.y + d.$2)) == playerId) return null;
      }
      return ActionError.notInCityArea;
    }
    if (CityArea.outsideOnly.contains(type)) {
      return city == null ? null : ActionError.reservedForCity;
    }
    if (!CityArea.cityOnly.contains(type)) return null;
    if (city == null) return ActionError.notInCityArea;
    if (type == BuildingType.university) {
      final have = area.countOf(state, city.id, BuildingType.university, playerId);
      if (have >= CityArea.universitiesFor(city.level)) return ActionError.cityLimit;
    }
    if (type == BuildingType.missileSilo) {
      final have = area.countOf(state, city.id, BuildingType.missileSilo, playerId);
      if (have >= MissileSilo.perCity) return ActionError.cityLimit;
    }
    if (landmarkTypes.contains(type)) {
      // Counted once per list of buildings: a search asks the same for many tiles.
      if (TypeCounts.buildings(state.buildings, playerId, type) > 0) return ActionError.alreadyBuilt;
      final slots = CityArea.landmarkSlotsFor(city.level);
      if (slots == 0) return ActionError.cityTooSmall;
      final have = area.landmarksIn(state, city.id);
      if (have >= slots) return ActionError.cityLimit;
      if (type == BuildingType.lighthouse && !touchesWater(state, position)) return ActionError.needsCoast;
    }
    return null;
  }

  /// Why [playerId] may not order [type] at [position] without a unit there ([BuildAt]), or null: what [zoneError] says, and the
  /// tile must be land of the player (a unit may build where it stands, a bare order only at home).
  static ActionError? buildAtError(GameState state, String playerId, BuildingType type, Position position) {
    final zone = zoneError(state, playerId, type, position);
    if (zone != null) return zone;
    return Territory.of(state).isOwn(playerId, position) ? null : ActionError.notOwnTerritory;
  }

  /// Why the city [city] of [playerId] may not grow to its next level, or
  /// null: it needs the people for it ([CityArea.peopleNeededFor]), and only
  /// one city of a player is the capital.
  static ActionError? cityUpgradeError(GameState state, String playerId, CityCenter city) {
    if (EventRules.plagueActive(state, playerId)) return ActionError.plague;
    final next = city.level + 1;
    final need = CityArea.peopleNeededFor(next);
    if (need > 0 && CityArea.of(state).peopleOf(state, city.id) < need) return ActionError.needsPeople;
    if (next >= CityArea.capitalLevel) {
      // The old capital of somebody else does not grow into the holder's while its countdown runs.
      if (CapitalRules.claimOnCity(state, city.id) != null) return ActionError.capitalClaim;
      final capital = CityArea.capitalOf(state, playerId);
      if (capital != null && capital.id != city.id) return ActionError.capitalTaken;
      // A lost capital is not replaced by growing: a new one is named first.
      if (capital == null && CapitalRules.applies(state) && CapitalRules.lostBy(state, playerId) > 0) {
        return ActionError.capitalTaken;
      }
    }
    return null;
  }

  /// Why [playerId] cannot make [cityId] its capital now, or null.
  static ActionError? moveCapitalError(GameState state, String playerId, String cityId) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, cityId);
    if (building == null) return err;
    if (building is! CityCenter) return ActionError.wrongUnitType;
    if (CityArea.capitalOf(state, playerId)?.id == cityId) return ActionError.isCapital;
    // The old capital of somebody else, whose countdown runs, is not a capital of the holder.
    if (CapitalRules.claimOnCity(state, cityId) != null) return ActionError.capitalClaim;
    final moved = state.capitalMoved[playerId];
    if (moved != null && state.turn - moved < CityArea.moveCapitalPause && CapitalRules.pauseCounts(state, playerId)) {
      return ActionError.capitalPause;
    }
    if (!state.getPlayerResources(playerId).hasEnoughMultiple(CapitalRules.moveCost(state, playerId))) {
      return ActionError.notEnoughResources;
    }
    return null;
  }

  /// [playerId] makes its city [cityId] the capital: only it can grow to
  /// level 8 then. The old capital, if above level 7, falls back to level 7
  /// (its second landmark stays and keeps working).
  static ActionResult moveCapital(GameState state, String playerId, String cityId) {
    final why = moveCapitalError(state, playerId, cityId);
    if (why != null) return ActionResult.fail(state, why);
    final old = CityArea.capitalOf(state, playerId);
    var buildings = state.buildings;
    if (old != null && old.level >= CityArea.capitalLevel) {
      buildings = _replaced(buildings, old.id, (b) => atLevel(b, CityArea.capitalLevel - 1));
    }
    final paid = state.updatePlayerResources(
        playerId, state.getPlayerResources(playerId).subtractMultiple(CapitalRules.moveCost(state, playerId)));
    return ActionResult.ok(CapitalRules.onCapitalNamed(
        paid.copyWith(
          buildings: buildings,
          capitals: {...state.capitals, playerId: cityId},
          capitalMoved: {...state.capitalMoved, playerId: state.turn},
        ),
        playerId,
        cityId));
  }

  /// [b] at [level], with the health of that level (as a building upgraded
  /// from level 1), keeping its share of health.
  static Building atLevel(Building b, int level) {
    var built = Building.create(b.type, b.position, ownerID: b.ownerID).copyWith(id: b.id);
    for (var l = 1; l < level; l++) {
      built = built.upgrade();
    }
    if (b is CityCenter) built = (built as CityCenter).copyWith(cityName: b.cityName);
    final share = b.maxHealth <= 0 ? 1.0 : b.currentHealth / b.maxHealth;
    return built.copyWith(currentHealth: (built.maxHealth * share).round().clamp(1, built.maxHealth));
  }

  /// Building types that a specialised unit can build on its own tile.
  static Iterable<BuildingType> get unitBuildableTypes => _buildSpecs.keys;

  /// Whether no city centre (of any player) stands closer to [p] than the
  /// game's [GameState.cityGap].
  static bool cityGapKept(GameState state, Position p) {
    if (state.cityGap <= 0) return true;
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter && b.position.manhattanDistance(p) < state.cityGap) return false;
    }
    return true;
  }

  /// Why [playerId] cannot found a city at [p], or null when the site is fine: the tile must take a building, no city core may
  /// lie on it, the land must not be held by another player (a border is a border, whether a farm or a city sets it), and no
  /// city may stand closer than the game's gap. The one site check: [foundCity], the computer players and the map that shows
  /// where a settler may found all ask it. With [setup] the land another player holds does not count: the start of a game
  /// founds its cities by authored data and not by play (see [foundCity]).
  static ActionError? citySiteError(GameState state, String playerId, Position p, {bool setup = false}) {
    if (!state.map.getTile(p).canBuildOn) return ActionError.cannotBuildHere;
    final owner = CityArea.of(state).ownerAt(p);
    if (owner != null) return owner == playerId ? ActionError.tooCloseToCity : ActionError.foreignCityArea;
    if (!setup) {
      final holder = Territory.of(state).ownerAt(p);
      if (holder != null && holder != playerId) return ActionError.foreignTerritory;
    }
    if (!cityGapKept(state, p)) return ActionError.cityGap;
    return null;
  }

  /// A settler founds a city on its tile and is used up. [setup]: the start of a game or scenario founds its cities by authored
  /// data, in a row, so the land the cities founded a moment before hold does not close a site (everything else is checked as
  /// ever).
  static ActionResult foundCity(GameState state, String playerId, String unitId, {bool setup = false}) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (ObjectiveLibrary.namedTagOf(state, unit.id) != null) return ActionResult.fail(state, ActionError.missionLocked);
    if (unit is! SettlerCapable || !(unit as SettlerCapable).canFoundCity()) {
      return ActionResult.fail(state, ActionError.cannotFoundCity);
    }
    final siteError = citySiteError(state, playerId, unit.position, setup: setup);
    if (siteError != null) return ActionResult.fail(state, siteError);
    final tile = state.map.getTile(unit.position);

    // The cities that stand keep their names, the new one takes one of those left; a start names all its cities at its end.
    final base = setup ? state : CityNames.assign(state);
    var city = base.createBuilding(BuildingType.cityCenter, unit.position,
        ownerID: unit.ownerID);
    if (!setup) city = CityNames.named(base, city as CityCenter);
    final next = base.copyWith(
      map: base.map.withTile(tile.copyWith(hasBuilding: true)),
      units: base.units.where((u) => u.id != unit.id).toList(),
      buildings: withAdded<Building>(base.buildings, city),
    );
    return ActionResult.ok(ScoreService.addCityFoundationPoints(
        CapitalRules.firstCapital(next, unit.ownerID, city.id), unit.ownerID));
  }

  /// A specialised unit builds [type] on the tile it stands on.
  static ActionResult buildWithUnit(
      GameState state, String playerId, String unitId, BuildingType type) {
    final spec = _buildSpecs[type];
    if (spec == null) return ActionResult.fail(state, ActionError.cannotBuildHere);
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (ObjectiveLibrary.namedTagOf(state, unit.id) != null) return ActionResult.fail(state, ActionError.missionLocked);
    if (!spec.unitMatches(unit)) return ActionResult.fail(state, ActionError.wrongUnitType);

    if (_onlyOnce(state, playerId, type)) {
      return ActionResult.fail(state, ActionError.alreadyBuilt);
    }
    if (!ResearchRules.canBuild(state, playerId, type)) {
      return ActionResult.fail(state, ActionError.notResearched);
    }
    if (type == BuildingType.harbour && !touchesWater(state, unit.position)) {
      return ActionResult.fail(state, ActionError.needsCoast);
    }
    final zone = zoneError(state, playerId, type, unit.position);
    if (zone != null) return ActionResult.fail(state, zone);
    final tile = state.map.getTile(unit.position);
    if (!(unit as BuilderUnit).canBuild(type, tile)) {
      return ActionResult.fail(state, ActionError.cannotBuildHere);
    }
    final cost = ResearchRules.buildCost(state, playerId, type);
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnoughMultiple(cost)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }

    final building = ResearchRules.shapeNewBuilding(
        state, playerId, spec.create(unit.position, playerId, tile));
    // The unit taken out or spent in a copy of the list (as a filter or a
    // map over it would), noted so the caches of the new list follow from
    // the old one.
    final from = state.units;
    final places = GameState.placesOf(from, unit.id);
    final List<Unit> units;
    if (spec.consumesUnit) {
      if (places.length == 1) {
        final at = places.first;
        units = from.sublist(0, from.length - 1);
        for (var i = at; i < units.length; i++) {
          units[i] = from[i + 1];
        }
        GameState.noteRemoved(units, from, at);
      } else {
        units = from.where((u) => u.id != unit.id).toList();
      }
    } else {
      units = from.sublist(0);
      for (final i in places) {
        final u = units[i];
        units[i] = u.copyWith(actionsLeft: u.actionsLeft - spec.actionCost(unit));
      }
      ListChanges.replaced(units, from, places);
    }
    final paid = state.updatePlayerResources(playerId, resources.subtractMultiple(cost));
    final next = paid.copyWith(
      map: state.map.withTile(tile.copyWith(hasBuilding: true)),
      buildings: withAdded<Building>(state.buildings, building),
      units: units,
    );
    return ActionResult.ok(ScoreService.addBuildingUpgradePoints(next, building, playerId));
  }

  /// Places [type] at [position] without a builder unit (used by the
  /// selection-based UI flow).
  static ActionResult buildAt(
      GameState state, String playerId, BuildingType type, Position position) {
    if (_onlyOnce(state, playerId, type)) {
      return ActionResult.fail(state, ActionError.alreadyBuilt);
    }
    if (!ResearchRules.canBuild(state, playerId, type)) {
      return ActionResult.fail(state, ActionError.notResearched);
    }
    if (type == BuildingType.harbour && !touchesWater(state, position)) {
      return ActionResult.fail(state, ActionError.needsCoast);
    }
    final tile = state.map.getTile(position);
    if (!tile.canBuildOnFor(type)) return ActionResult.fail(state, ActionError.cannotBuildHere);

    final placeError = buildAtError(state, playerId, type, position);
    if (placeError != null) return ActionResult.fail(state, placeError);
    final cost = ResearchRules.buildCost(state, playerId, type);
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnoughMultiple(cost)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }
    final base = type == BuildingType.cityCenter ? CityNames.assign(state) : state;
    var building = ResearchRules.shapeNewBuilding(
        base, playerId, base.createBuilding(type, position, ownerID: playerId));
    if (building is CityCenter) building = CityNames.named(base, building);
    final paid = base.updatePlayerResources(playerId, resources.subtractMultiple(cost));
    final next = paid.copyWith(
      map: base.map.withTile(tile.copyWith(hasBuilding: true)),
      buildings: withAdded<Building>(base.buildings, building),
    );
    // A city placed this way is a city like a founded one.
    final named = type == BuildingType.cityCenter ? CapitalRules.firstCapital(next, playerId, building.id) : next;
    return ActionResult.ok(ScoreService.addBuildingUpgradePoints(named, building, playerId));
  }

  static ActionResult upgradeBuilding(
      GameState state, String playerId, String buildingId) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, buildingId);
    if (building == null) return ActionResult.fail(state, err!);
    if (building.atMaxLevel) return ActionResult.fail(state, ActionError.maxLevel);
    if (building is CityCenter) {
      final why = cityUpgradeError(state, playerId, building);
      if (why != null) return ActionResult.fail(state, why);
    }
    final cost = ResearchRules.upgradeCost(state, playerId, building);
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnoughMultiple(cost)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }
    final buildings = _replaced(state.buildings, building.id, (b) => b.upgrade());
    var paid = state.updatePlayerResources(playerId, resources.subtractMultiple(cost));
    // The first city to reach level 8 becomes the capital.
    if (building is CityCenter &&
        building.level + 1 >= CityArea.capitalLevel &&
        CityArea.capitalOf(state, playerId) == null) {
      paid = paid.copyWith(capitals: {...paid.capitals, playerId: building.id});
    }
    return ActionResult.ok(ScoreService.addBuildingUpgradePoints(
        paid.copyWith(buildings: buildings), building, playerId));
  }

  /// [buildings] with the building of id [id] (ids are unique within a list)
  /// replaced by [change] of it, noted as such (see [ListChanges]).
  static List<Building> _replaced(List<Building> buildings, String id, Building Function(Building) change) {
    final out = buildings.sublist(0); // a copy (sublist copies in one go)
    final places = <int>[];
    final at = RuleLookup.placeOfBuilding(buildings, id);
    if (at >= 0) {
      out[at] = change(out[at]);
      places.add(at);
    }
    ListChanges.replaced(out, buildings, places);
    return out;
  }

  /// The share of its health a building gets back per repair, and the most
  /// a building is repaired in one round.
  static const double repairShare = 0.10;

  /// Whether [b] can be repaired at all: every building (a city centre falls
  /// by damage now, so it is repaired like a tower).
  static bool repairable(Building b) => true;

  /// What one repair of [b] gives back (a tenth of its health, at most what
  /// is missing) and costs: half the building's cost for the share repaired.
  static (int, Map<ResourceType, int>) repairStep(Building b) {
    final missing = b.maxHealth - b.currentHealth;
    if (missing <= 0) return (0, const {});
    final step = (b.maxHealth * repairShare).ceil();
    final amount = missing < step ? missing : step;
    final share = amount / b.maxHealth;
    final base = baseBuildingCosts[b.type] ?? const <ResourceType, int>{};
    return (amount, {
      for (final e in base.entries)
        if (e.value > 0) e.key: (e.value * share * 0.5).ceil(),
    });
  }

  /// Why [buildingId] of [playerId] cannot be repaired now, or null.
  static ActionError? repairError(GameState state, String playerId, String buildingId) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, buildingId);
    if (building == null) return err;
    if (!repairable(building)) return ActionError.wrongUnitType;
    if (building.currentHealth >= building.maxHealth) return ActionError.nothingToRepair;
    if (state.repaired[buildingId] == state.turn) return ActionError.repairedThisRound;
    if (!state.getPlayerResources(playerId).hasEnoughMultiple(repairStep(building).$2)) {
      return ActionError.notEnoughResources;
    }
    return null;
  }

  /// Repairs [buildingId] by a tenth of its health (once a round).
  static ActionResult repair(GameState state, String playerId, String buildingId) {
    final why = repairError(state, playerId, buildingId);
    if (why != null) return ActionResult.fail(state, why);
    final building = state.buildings[RuleLookup.placeOfBuilding(state.buildings, buildingId)];
    final (amount, cost) = repairStep(building);
    final buildings = _replaced(state.buildings, building.id,
        (b) => b.copyWith(currentHealth: (b.currentHealth + amount).clamp(0, b.maxHealth)));
    final paid = state.updatePlayerResources(playerId, state.getPlayerResources(playerId).subtractMultiple(cost));
    return ActionResult.ok(paid.copyWith(
      buildings: buildings,
      repaired: {...state.repaired, buildingId: state.turn},
    ));
  }

  /// The older name of [repair] (walls were the first to be repaired).
  static ActionResult repairWall(GameState state, String playerId, String buildingId) =>
      repair(state, playerId, buildingId);

  /// Switches the self-repair of [buildingId] on or off.
  static ActionResult setAutoRepair(GameState state, String playerId, String buildingId, bool on) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, buildingId);
    if (building == null) return ActionResult.fail(state, err!);
    if (!repairable(building)) return ActionResult.fail(state, ActionError.wrongUnitType);
    final next = {...state.autoRepair};
    on ? next.add(buildingId) : next.remove(buildingId);
    return ActionResult.ok(state.copyWith(autoRepair: next));
  }

  /// End of a round: every building set to repair itself takes its repair
  /// when damaged, not repaired this round and its owner can pay (in the
  /// order of the building list). Gone or captured buildings are dropped.
  static GameState autoRepairAll(GameState state) {
    if (state.autoRepair.isEmpty) return state;
    var s = state;
    final keep = <String>{};
    for (final b in state.buildings) {
      if (!state.autoRepair.contains(b.id)) continue;
      keep.add(b.id);
      if (repairError(s, b.ownerID, b.id) == null) s = repair(s, b.ownerID, b.id).state;
    }
    // A captured building is no longer set by its old owner.
    return keep.length == state.autoRepair.length ? s : s.copyWith(autoRepair: keep);
  }

  /// The own building the architect [unitId] stands on, if any.
  static Building? buildingToDemolish(GameState state, String playerId, String unitId) {
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null || unit.ownerID != playerId || unit.type != UnitType.architect) return null;
    for (final b in state.buildings) {
      if (b.position == unit.position && b.ownerID == playerId) return b;
    }
    return null;
  }

  /// An architect tears down the own building it stands on. Nothing is paid
  /// back and the architect's turn is over. A city centre can go too (the
  /// city is gone then; without a city or a settler the player has
  /// [GameState.homelessLimit] rounds to found a new one). What the building
  /// gave goes with it, e.g. research is forgotten when the last library is
  /// gone.
  static ActionResult demolish(GameState state, String playerId, String unitId) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (unit.type != UnitType.architect) return ActionResult.fail(state, ActionError.wrongUnitType);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    Building? building;
    for (final b in state.buildings) {
      if (b.position == unit.position) {
        building = b;
        break;
      }
    }
    if (building == null) return ActionResult.fail(state, ActionError.buildingNotFound);
    if (building.ownerID != playerId) return ActionResult.fail(state, ActionError.notOwner);
    final forbidden = CapitalRules.demolishError(state, playerId, building);
    if (forbidden != null) return ActionResult.fail(state, forbidden);
    // An airfield with aircraft on it stays until they are moved.
    if (building.type == BuildingType.airfield && AirBases.aircraftAt(state, playerId, building.position).isNotEmpty) {
      return ActionResult.fail(state, ActionError.aircraftAboard);
    }
    final gone = StrikeRules.onBuildingLost(state.withoutBuilding(building), building);
    final units = gone.units.map((u) => u.id == unit.id ? u.spent() : u).toList();
    return ActionResult.ok(gone.copyWith(units: units));
  }
}
