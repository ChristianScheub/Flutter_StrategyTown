import '../../models/units/unit_spec.dart';
import '../../rules/movement_rules.dart';
import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/research/technology.dart';
import '../../models/research/mastery.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/buildings/city_center.dart';
import '../../rules/action_result.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/path_finder.dart';
import '../../rules/era_rules.dart';
import '../../rules/mastery_rules.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';
import 'covert_module.dart';
import 'cyber_module.dart';
import 'strike_module.dart';
import 'event_response.dart';
import 'build_helper.dart';
import '../../rules/map_scan.dart';
import '../../models/same_sort.dart';

/// The research side of the AI: an architect builds the library, universities
/// and the bonus buildings in a safe city, and idle universities get a
/// technology from a fixed priority list. Only runs for levels that research.
class ResearchModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  ResearchModule(this.s, this.mem, this.plan);

  /// What the AI wants to learn, roughly in this order: the economy first,
  /// then arms and defence, then the later ages. From the sea it takes fishing
  /// and the warship, from the air flight, transport planes, paratroopers,
  /// fighters, bombers and anti-air (mines and the cruiser it does not research
  /// on purpose).
  static const priority = [
    'tools', 'writing', 'milling', 'sawmilling', 'quarrying', 'granaries',
    'bronze_weapons', 'archery', 'masonry', 'ironworking', 'medicine',
    'mathematics', 'watchtowers', 'horseback_riding', 'siege_engineering', 'mercenaries',
    'drill', 'pike_formations', 'steel_armour', 'composite_bows', 'trade', 'gunpowder', 'forestry',
    'seafaring', 'shipbuilding', 'fishing', 'legions', 'war_elephants', 'guerrilla_warfare', 'crop_rotation', 'deep_mining', 'standing_army',
    'cavalry_charge', 'artillery', 'supply_lines', 'siege_crews', 'cavalry_tactics',
    'fortification', 'engineering',
    // The sky and the sea open up as soon as the age allows.
    'flight', 'air_transport', 'paratroopers', 'electricity', 'radar', 'fighters',
    'bombers', 'anti_air', 'rotorcraft',
    'rifled_weapons', 'machine_guns', 'espionage', 'motorisation', 'chemical_weapons', 'protective_equipment', 'airships', 'sharpshooters', 'modern_logistics', 'heavy_ordnance',
    'combustion', 'cavalry_doctrine', 'armoured_warfare', 'anti_tank_weapons', 'heavy_armour', 'rocket_artillery', 'modern_medicine',
    'navigation', 'naval_supremacy', 'naval_aviation', 'amphibious_warfare',
    // Era VI, the Digital Age (arsenal concept, K-20): the economy first, then the science that builds on it, then the army.
    // `computers` opens the digital research branches and shortens every later research.
    'computers', 'automation', 'precision_agriculture', 'smart_grid', 'smart_logistics', 'additive_manufacturing',
    'vertical_farming', 'networks', 'artificial_intelligence', 'robotics',
    // The cyber branch (stage 4): the defence first, then the attack and the second wall against it. What a rival's `cyber_warfare`
    // or the level of the AI changes is decided in `_pick`.
    'cryptography', 'cyber_warfare', 'firewalls',
    'stealth_technology', 'special_forces', 'nuclear_propulsion', 'aesa_radar', 'sonar_networks', 'counter_intelligence',
    'liquid_rockets', 'rocketry', 'missile_defence', 'hypersonics',
    'drone_warfare', 'autonomous_vessels', 'laser_defence', 'drone_swarms',
    'exoskeletons', 'hardened_structures', 'integrated_air_defence', 'composite_hulls',
    'naval_guidance', 'reactive_armour', 'smart_munitions', 'combined_arms',
    'main_battle_tank', 'space_programme',
  ];

  /// The places of the list that the technologies of the stealth line take (`CovertModule.researchWish`).
  static final int _planned = priority.indexOf('navigation'), _sighted = priority.indexOf('anti_air');

  /// Technologies that matter more when the AI feels threatened.
  static const _martial = {
    'bronze_weapons', 'archery', 'masonry', 'ironworking', 'watchtowers', 'drill',
    'steel_armour', 'composite_bows', 'gunpowder', 'fortification', 'standing_army',
  };

  /// Kept back when paying for research or buildings of the research side.
  static const _reserve = {
    ResourceType.wood: 120,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
    ResourceType.food: 100,
  };

  void run() {
    if (!plan.wantsResearch) return;
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    _growWhenRich(v);
    _grow(v);
    _buildHome(AiView(s.state, s.playerId));
    _chooseGifts();
    _research(AiView(s.state, s.playerId));
  }

  // ---- buildings --------------------------------------------------------------

  /// The next building of the research side, or null when nothing is missing.
  BuildingType? _nextProject(AiView v) {
    // A city that must grow and lacks the people for it gets housing first.
    if (_needsHousing(v)) return BuildingType.housing;
    if (v.buildingCount(BuildingType.library) == 0) return BuildingType.library;
    // Two universities first, then what the technologies unlock (harbour,
    // airfield, flak), and only then the rest of the universities.
    // The improved logic, with the market to pay for them, runs more universities.
    final universities = AiExperiment.on('universities')
        ? (2 + v.myCities.length ~/ 2).clamp(2, 6)
        : (1 + v.myCities.length ~/ 2).clamp(1, 4);
    final earlyUniversities = universities < 2 ? universities : 2;
    if (v.buildingCount(BuildingType.university) < earlyUniversities && _universityRoom(v, earlyUniversities)) {
      return BuildingType.university;
    }
    final done = s.state.researchOf(s.playerId).completed;
    const bonus = [
      (BuildingType.mill, 'milling', BuildingType.farm, 4),
      (BuildingType.sawmill, 'sawmilling', BuildingType.lumberCamp, 2),
      (BuildingType.masonsLodge, 'quarrying', BuildingType.mine, 2),
    ];
    for (final (building, tech, source, needs) in bonus) {
      if (done.contains(tech) && v.buildingCount(building) < 2 && v.buildingCount(source) >= needs) {
        return building;
      }
    }
    // The market turns idle food into iron, stone and wood.
    if (AiExperiment.on('trade') && done.contains('trade') && v.buildingCount(BuildingType.market) == 0) {
      return BuildingType.market;
    }
    // Sea and sky, once the technologies are there.
    if (done.contains('fishing') &&
        v.buildingCount(BuildingType.harbour) < (v.myCities.length >= 5 ? 2 : 1) &&
        v.turn >= mem.harbourRetryTurn) {
      return BuildingType.harbour;
    }
    // One airfield per few cities, and another when the aircraft cannot reach
    // the target from the ones it has (a bomber's radius).
    final airfields = v.buildingCount(BuildingType.airfield);
    final goal = _airGoal(v, v.myCities.first.position);
    final tooFar = goal != null &&
        airfields > 0 &&
        v.myBuildings
            .where((b) => b.type == BuildingType.airfield)
            .every((b) => b.position.manhattanDistance(goal) > UnitSpecs.of(UnitType.bomber).radius);
    if (done.contains('flight') &&
        airfields < (tooFar ? 3 : (1 + v.myCities.length ~/ 4).clamp(1, 3)) &&
        v.army.length >= 4) {
      return BuildingType.airfield;
    }
    if (done.contains('anti_air') &&
        mem.air.airSeen(v) &&
        v.buildingCount(BuildingType.flakTower) < mem.air.flakTowersWanted(v)) {
      return BuildingType.flakTower;
    }
    // The data centre of a level that hacks, once `cyber_warfare` is known (stage 4, `CyberModule`).
    if (CyberModule.wantsDataCentre(s.state, s.playerId, plan.profile.arsenal)) return BuildingType.dataCentre;
    // A landmark for every big city with room for one, once the stores allow.
    final landmark = _nextLandmark(v);
    if (landmark != null) return landmark;
    if (v.buildingCount(BuildingType.university) < universities && _universityRoom(v, universities)) {
      return BuildingType.university;
    }
    return null;
  }

  // ---- city growth --------------------------------------------------------------

  /// Whether my cities hold [wanted] universities (one each, two from a town);
  /// if not, the city with the most room is chosen to grow.
  bool _universityRoom(AiView v, int wanted) {
    var room = 0;
    for (final c in v.myCities) {
      room += CityArea.universitiesFor(c.level);
    }
    if (room > v.buildingCount(BuildingType.university)) return true;
    _wantGrowth(v);
    return false;
  }

  /// Picks the city to grow: the biggest one that may grow (needs no second
  /// capital).
  void _wantGrowth(AiView v) {
    if (mem.growCity != null || v.turn < mem.growRetryTurn) return;
    final cities = [...v.myCities]..sortSame((a, b) => b.level.compareTo(a.level));
    for (final c in cities) {
      if (c is! CityCenter) continue;
      final why = BuildRules.cityUpgradeError(s.state, s.playerId, c);
      if (why == ActionError.capitalTaken || why == ActionError.capitalClaim) continue;
      // The upgrades of the big cities cost a fortune (see CityGrowth): a city
      // is only picked when the stores are in reach of the price, else the
      // others (and the land around them) come first.
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, c);
      if (cost.entries.any((e) => e.value > 3 * v.amount(e.key) + 200)) continue;
      mem.growCity = c.id;
      return;
    }
  }

  CityCenter? _growing() {
    final id = mem.growCity;
    if (id == null) return null;
    for (final b in s.state.buildings) {
      if (b.id == id && b is CityCenter && b.ownerID == s.playerId) return b;
    }
    mem.growCity = null; // lost or gone
    return null;
  }

  /// Stores this full (each) make the AI grow its oldest city towards a city
  /// (level 5) for its countryside bonus and a landmark.
  static const _richStores = {
    ResourceType.wood: 900,
    ResourceType.stone: 900,
    ResourceType.food: 400,
  };

  void _growWhenRich(AiView v) {
    if (mem.growCity != null || v.turn < mem.growRetryTurn || v.myCities.isEmpty) return;
    if (!_richStores.entries.every((e) => v.amount(e.key) >= e.value)) return;
    final capital = v.myCities.first;
    if (capital is! CityCenter || capital.level >= 5) return;
    final why = BuildRules.cityUpgradeError(s.state, s.playerId, capital);
    if (why == ActionError.capitalTaken || why == ActionError.capitalClaim) return;
    mem.growCity = capital.id;
  }

  /// Grows the chosen city: upgrades it when it has the people (and the
  /// stores allow), else upgrades its housing.
  void _grow(AiView v) {
    final city = _growing();
    if (city == null) return;
    final why = BuildRules.cityUpgradeError(s.state, s.playerId, city);
    if (why == null) {
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, city);
      if (_affordable(v, cost) && s.upgrade(city.id)) mem.growCity = null;
      return;
    }
    if (why != ActionError.needsPeople) {
      mem.growCity = null;
      mem.growRetryTurn = v.turn + 30;
      return;
    }
    // Upgrading housing needs no room.
    final area = CityArea.of(s.state);
    for (final b in area.buildingsIn(s.state, city.id)) {
      if (b.type != BuildingType.housing || b.ownerID != s.playerId || b.atMaxLevel) continue;
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, b);
      if (_affordable(v, cost) && s.upgrade(b.id)) return;
    }
  }

  /// Whether the growing city lacks people and has no housing left to upgrade
  /// (so a new one is built).
  bool _needsHousing(AiView v) {
    final city = _growing();
    if (city == null) return false;
    if (BuildRules.cityUpgradeError(s.state, s.playerId, city) != ActionError.needsPeople) return false;
    final area = CityArea.of(s.state);
    final houses = area.buildingsIn(s.state, city.id).where((b) => b.type == BuildingType.housing && b.ownerID == s.playerId);
    if (houses.any((b) => !b.atMaxLevel)) return false;
    if (area.freeSitesOf(s.state, city.id).isEmpty) {
      // No room and nothing to upgrade: this city cannot grow for now.
      mem.growCity = null;
      mem.growRetryTurn = v.turn + 30;
      return false;
    }
    return true;
  }

  /// The order the AI builds landmarks in.
  static const _landmarks = [
    BuildingType.granary,
    BuildingType.greatLibrary,
    BuildingType.arena,
    BuildingType.lighthouse,
    BuildingType.manhattanProject,
    BuildingType.spaceCentre,
  ];

  /// The next landmark to build, when a city of level 5 has a free place for
  /// it and the stores are rich.
  BuildingType? _nextLandmark(AiView v) {
    final area = CityArea.of(s.state);
    // The cities with room for a landmark: counted only once one is affordable, and then once (each count reads all
    // buildings).
    List<Building>? big;
    for (final t in _landmarks) {
      if (t == BuildingType.manhattanProject &&
          !plan.profile.arsenal.usesStrategicStrikes) {
        continue;
      }
      // Only out of plenty: twice this landmark's price in the stores.
      final cost = baseBuildingCosts[t]!;
      if (!cost.entries.every((e) => v.amount(e.key) >= 2 * e.value + (_reserve[e.key] ?? 0))) continue;
      if (v.buildingCount(t) > 0 || !ResearchRules.canBuild(s.state, s.playerId, t)) continue;
      big ??= [
        for (final c in v.myCities)
          if (CityArea.landmarkSlotsFor(c.level) case final slots when slots > 0 && slots > area.landmarksIn(s.state, c.id))
            c,
      ];
      if (big.isEmpty) return null;
      for (final c in big) {
        if (area.freeSitesOf(s.state, c.id).any((p) => BuildRules.zoneError(s.state, s.playerId, t, p) == null)) return t;
      }
    }
    return null;
  }

  /// A free tile of one of my cities for the city building [type], the
  /// cities nearest [builder] first; among the tiles of a city those with
  /// helpful neighbours first. When no city has one, a city is chosen to grow.
  Position? _citySite(AiView v, Unit builder, BuildingType type, MapScan scan) {
    final area = CityArea.of(s.state);
    final growing = type == BuildingType.housing ? mem.growCity : null;
    final cities = v.economyCities(builder.position);
    Map<int, int>? liked;
    for (final city in cities) {
      if (growing != null && city.id != growing) continue;
      final sites = [
        for (final p in area.freeSitesOf(s.state, city.id))
          if (BuildRules.zoneError(s.state, s.playerId, type, p) == null && !v.underTowerFire(p)) p,
      ];
      if (sites.isEmpty) continue;
      // Ten for each liked neighbour of mine, less the walk. Worked out once per site, as the sort asks again and again.
      final near = liked ??= _likedTiles(type);
      final score = {
        for (final p in sites) p: 10 * _likedAround(near, p) - p.manhattanDistance(builder.position),
      };
      sites.sortSame((a, b) => score[b]!.compareTo(score[a]!));
      for (final p in sites.take(5)) {
        if (p == builder.position || PathFinder.path(s.state, builder, p, maxNodes: 1500) != null) return p;
      }
    }
    if (type != BuildingType.housing && !landmarkTypes.contains(type)) _wantGrowth(v);
    return null;
  }

  /// How many of my buildings that [type] likes to stand next to ([_likes]) are on each tile, by [Position.hashKey].
  Map<int, int> _likedTiles(BuildingType type) {
    final tiles = <int, int>{};
    for (final b in s.state.buildings) {
      if (b.ownerID != s.playerId || !_likes(type, b.type)) continue;
      final k = Position.hashKey(b.position.x, b.position.y);
      tiles[k] = (tiles[k] ?? 0) + 1;
    }
    return tiles;
  }

  /// The number in [tiles] ([_likedTiles]) on the four tiles right next to [p].
  static int _likedAround(Map<int, int> tiles, Position p) =>
      (tiles[Position.hashKey(p.x + 1, p.y)] ?? 0) +
      (tiles[Position.hashKey(p.x - 1, p.y)] ?? 0) +
      (tiles[Position.hashKey(p.x, p.y + 1)] ?? 0) +
      (tiles[Position.hashKey(p.x, p.y - 1)] ?? 0);

  /// Whether [type] gains from standing next to [neighbour] (see the
  /// neighbourhood bonuses of the rules).
  static bool _likes(BuildingType type, BuildingType neighbour) => switch (type) {
        BuildingType.university => neighbour == BuildingType.library || neighbour == BuildingType.housing,
        BuildingType.library => neighbour == BuildingType.university,
        BuildingType.housing => neighbour == BuildingType.university ||
            neighbour == BuildingType.housing ||
            neighbour == BuildingType.market ||
            neighbour == BuildingType.barracks,
        BuildingType.market => neighbour == BuildingType.housing || neighbour == BuildingType.harbour,
        BuildingType.mill => neighbour == BuildingType.farm,
        BuildingType.sawmill => neighbour == BuildingType.lumberCamp,
        BuildingType.masonsLodge => neighbour == BuildingType.mine,
        _ => false,
      };

  /// Where the AI wants to strike: the target of the player it attacks, or the
  /// nearest enemy asset.
  Position? _airGoal(AiView v, Position from) {
    final owner = plan.targetOwner;
    return owner == null ? null : v.attackTargetOf(owner, from);
  }

  /// A site for an airfield as near the target as my cities allow (so the
  /// radius of the aircraft and the paratroopers' jump reach it), outside tower fire.
  Position? _airfieldSite(AiView v, Unit builder, MapScan scan) {
    final goal = _airGoal(v, builder.position);
    final cities = [...v.myCities.where((c) => !v.underTowerFire(c.position))];
    if (cities.isEmpty) return null;
    if (goal == null) {
      final origin = v.frontCity ?? cities.first;
      return scan.nearestReachable(builder, origin.position, 8,
          (t) => scan.canPlace(s.playerId, BuildingType.airfield, t.position), minRadius: 2);
    }
    cities.sortSame((a, b) => a.position.manhattanDistance(goal).compareTo(b.position.manhattanDistance(goal)));
    final city = cities.first.position;
    final tiles = <Position>[];
    for (var d = 2; d <= 8; d++) {
      for (final p in scan.ring(city, d)) {
        if (scan.canPlace(s.playerId, BuildingType.airfield, p) && !v.underTowerFire(p)) tiles.add(p);
      }
    }
    tiles.sortSame((a, b) => a.manhattanDistance(goal).compareTo(b.manhattanDistance(goal)));
    for (final p in tiles.take(6)) {
      if (p == builder.position || PathFinder.path(s.state, builder, p, maxNodes: 1500) != null) return p;
    }
    return null;
  }

  /// Where [type] should go: harbours on the coast, airfields at the front
  /// city, flak towers in the city with the fewest, the rest near a safe city.
  Position? _findSite(AiView v, Unit builder, BuildingType type, MapScan scan) {
    switch (type) {
      case BuildingType.harbour:
        final cities = v.economyCities(builder.position);
        if (cities.isEmpty) return null;
        // On a city tile at the coast or right next to one.
        Position? site;
        for (final c in cities) {
          site = scan.nearestReachable(builder, c.position, CityArea.radiusFor(c.level) + 3,
              (t) => BuildRules.touchesWater(s.state, t.position) && scan.canPlace(s.playerId, type, t.position));
          if (site != null) break;
        }
        if (site == null) mem.harbourRetryTurn = v.turn + 20; // no coast near: look again later
        return site;
      case BuildingType.airfield:
        return _airfieldSite(v, builder, scan);
      case BuildingType.flakTower:
        final cities = v.citiesNeedingGrowth(builder.position, type: BuildingType.flakTower);
        return scan.nearestReachable(builder, cities.first.position, 5,
            (t) => scan.canPlace(s.playerId, type, t.position, spareCityRoom: true), minRadius: 1);
      default:
        return _citySite(v, builder, type, scan);
    }
  }

  bool _affordable(AiView v, Map<ResourceType, int> cost) =>
      cost.entries.every((e) => v.amount(e.key) - e.value >= (_reserve[e.key] ?? 0)) &&
      plan.canSpend(v, cost);

  void _buildHome(AiView v) {
    final type = _nextProject(v);
    if (type == null) return;
    final cost = ResearchRules.buildCost(s.state, s.playerId, type);
    // A project already under way (the architect is walking to its site).
    // The architect the hunt over water is using is left to it (taken and walked away each round, it never built
    // the harbour).
    final busy = plan.playsToWin && AiExperiment.onFor('seaScout', s.playerId) ? mem.homeBusy : const <String>{};
    final architects = v.unitsOf(UnitType.architect).where((a) => a.canAct && !busy.contains(a.id)).toList();
    if (architects.isEmpty) return;
    final Unit builder = architects.firstWhere(
        (a) => mem.homeProject[a.id] == type, orElse: () => architects.first);
    final underway = mem.homeProject[builder.id] == type && mem.buildSites.containsKey(builder.id);
    // Improved logic: while it saves up, the architect already walks to the
    // site instead of being sent back and forth by the other modules.
    final walkAhead = AiExperiment.on('architects') && !underway && !_affordable(v, cost);
    if (!underway && !walkAhead && !_affordable(v, cost)) return;
    if (!ResearchRules.canBuild(s.state, s.playerId, type)) return;
    if (v.visibleEnemyUnits.any((u) =>
        u.isCombatUnit && u.position.manhattanDistance(builder.position) <= 6)) {
      return; // not now
    }

    mem.homeBusy.add(builder.id);
    var site = mem.buildSites[builder.id];
    final scan = MapScan(s.state);
    if (!underway || site == null || !scan.canPlace(s.playerId, type, site)) {
      site = _findSite(v, builder, type, scan);
      if (site == null) return;
      mem.buildSites[builder.id] = site;
      mem.homeProject[builder.id] = type;
    }
    if (walkAhead) {
      final route = PathFinder.path(s.state, builder, site);
      if (route != null && route.length > 1) {
        // Up to the tile before the site: building there costs no step later.
        final leg = MovementRules.legEnd(s.state, builder, route, stopBeforeGoal: true);
        if (leg != null) s.move(builder.id, leg);
      }
      return;
    }
    if (BuildHelper.goAndBuild(s, builder, type, site)) {
      mem.buildSites.remove(builder.id);
      mem.homeProject.remove(builder.id);
    }
  }

  // ---- research ---------------------------------------------------------------

  void _research(AiView v) {
    final research = s.state.researchOf(s.playerId);
    final idle = v.myBuildings
        .where((b) => b.type == BuildingType.university && !research.busy(b.id))
        .toList();
    if (idle.isEmpty || v.buildingCount(BuildingType.library) == 0) return;
    for (final university in idle) {
      // A level of mastery first when the rule below allows one, else a technology.
      if (_buyMastery(AiView(s.state, s.playerId))) continue;
      final tech = _pick(AiView(s.state, s.playerId));
      if (tech == null) return;
      s.startResearch(university.id, tech.id);
    }
  }

  // ---- mastery (the rule of the computer players, docs/military-mastery.md) ------------------

  /// The free level of a new era goes at once to the line worth the most
  /// (see [_weight]; ties: the first line of [MasteryRules.lines]); the gift needs no
  /// university and no library.
  void _chooseGifts() {
    while (s.state.researchOf(s.playerId).giftsPending > 0) {
      final lines = MasteryRules.giftLines(s.state, s.playerId);
      if (lines.isEmpty) return;
      final v = AiView(s.state, s.playerId);
      var best = lines.first;
      var most = -1.0;
      for (final l in lines) {
        final n = _weight(v, l);
        if (n > most) {
          most = n;
          best = l;
        }
      }
      if (!s.chooseEraGift(best)) return;
    }
  }

  /// How much of [line] the player holds: its units, or for the fortification
  /// line its towers and fortresses.
  int _holdings(AiView v, MasteryLine line) {
    if (line == MasteryLine.fortification) {
      return v.buildingCount(BuildingType.defensiveTower) + v.buildingCount(BuildingType.fortress);
    }
    final types = MasteryRules.unitsOf(line);
    return v.army.where((u) => types.contains(u.type)).length;
  }

  /// What [line] is worth to me: the strength of its
  /// units in the field; for the fortification line its towers and
  /// fortresses, each counted like [_towerWorth] of strength (twice when I
  /// feel threatened, as the towers then fight).
  double _weight(AiView v, MasteryLine line) {
    if (line == MasteryLine.fortification) {
      final towers = _holdings(v, line);
      return towers * _towerWorth * (plan.posture == Posture.calm ? 1 : 2);
    }
    final types = MasteryRules.unitsOf(line);
    var sum = 0.0;
    for (final u in v.army) {
      if (types.contains(u.type)) sum += AiView.strengthOf(u);
    }
    return sum;
  }

  /// The strength a tower is counted as for the fortification line: about two
  /// strong units, as its level raises both its damage and its health.
  static const double _towerWorth = 60;

  /// Mastery starts from this era: its first levels cost little and help
  /// every fight from then on.
  static const int _masteryEra = 2;

  /// Buys one level of mastery at a free university when all of this holds:
  /// - the player stands in era [_masteryEra] or later;
  /// - at most half of the universities work on mastery (the others keep to
  ///   the tree), unless no technology can be started at all (tree finished
  ///   or waiting for an era), then all may;
  /// - the line is the one with the highest [_weight] / (level + 1) (so lines
  ///   take turns, weighted by the strength of their units); fortification takes part
  ///   from [MasteryRules.aiMinTowers] towers and fortresses on; a line with
  ///   no unit is never bought;
  /// - the player can pay [MasteryRules.aiStockFactor] times the price and
  ///   keeps the usual reserve (training and buildings go on).
  bool _buyMastery(AiView v) {
    final r = s.state.researchOf(s.playerId);
    if (EraRules.eraOf(s.state, s.playerId) < _masteryEra) return false;
    // In the last era a player that plays to win keeps every university on the tree while a technology is open
    // (even if it cannot be paid yet): the first to finish the victory research wins, and a level of mastery only
    // postpones it.
    if (plan.playsToWin &&
        v.state.researchVictory &&
        AiExperiment.onFor('raceFocus', s.playerId) &&
        EraRules.eraOf(s.state, s.playerId) >= 6 &&
        ResearchRules.available(s.state, s.playerId).isNotEmpty) {
      return false;
    }
    final universities = v.buildingCount(BuildingType.university);
    if (r.masteryActive.length >= universities ~/ 2 && ResearchRules.available(s.state, s.playerId).isNotEmpty) {
      return false;
    }
    MasteryLine? best;
    var bestScore = 0.0;
    for (final i in MasteryRules.lines) {
      if (!i.available) continue;
      final held = _holdings(v, i.line);
      if (held == 0 || (i.line == MasteryLine.fortification && held < MasteryRules.aiMinTowers)) continue;
      final blocker = MasteryRules.blockerOf(s.state, s.playerId, i.line);
      if (blocker != null && blocker != ActionError.notEnoughResources) continue;
      final score = _weight(v, i.line) / (r.levelOf(i.line) + 1);
      if (score > bestScore) {
        bestScore = score;
        best = i.line;
      }
    }
    if (best == null) return false;
    final cost = MasteryRules.costOf(best, r.levelOf(best) + 1);
    final ok = cost.entries.every((e) => v.amount(e.key) >= MasteryRules.aiStockFactor * e.value + (_reserve[e.key] ?? 0)) &&
        plan.canSpend(v, cost);
    return ok && s.buyMastery(best);
  }

  /// The best technology to start now, or null.
  Technology? _pick(AiView v) {
    final available = ResearchRules.available(s.state, s.playerId);
    Technology? best;
    var bestScore = 1 << 30;
    // Events: a plague is announced or runs; Medicine makes it hurt less.
    final medicine = EventResponse.wantsMedicine(s.state, s.playerId);
    // Events: a flood threatens and a river runs near: dams.
    final hydraulics = EventResponse.wantsHydraulics(s.state, s.playerId);
    for (final t in available) {
      // AGI I grants global sight even in conquest games. AGI II only wins.
      if (!v.state.researchVictory && t.id == ResearchRules.victoryTech) continue;
      var score = priority.indexOf(t.id);
      if ((plan.profile.arsenal.usesMissiles && StrikeModule.research.contains(t.id)) ||
          (plan.profile.arsenal.usesStrategicStrikes && StrikeModule.advancedResearch.contains(t.id))) {
        score = priority.indexOf('nuclear_propulsion');
      }
      if (medicine && (t.id == 'medicine' || t.id == 'modern_medicine')) score -= 60;
      if (hydraulics && t.id == 'hydraulics') score -= 60;
      // What is not on the list comes last, the cheapest first: the universities
      // never sit idle once the wanted technologies are learned.
      if (score < 0) score = 1000 + t.cost.values.fold(0, (a, b) => a + b);
      if (plan.posture != Posture.calm && _martial.contains(t.id)) score -= 12;
      // What another module needs now comes first (the hunt over the water).
      if (mem.urgentTechs.contains(t.id)) score -= 10000;
      // The cyber branch (stage 4): the counter against a rival's hack first, the attack early for the levels that hack.
      score -= CyberModule.researchBonus(s.state, s.playerId, plan.profile.arsenal, t.id);
      // Submarines for a level that crosses covertly, `sonar` and the way to it for a level that has seen a stealth unit (stage 2): the list
      // leaves them to the end, so they take the place of a technology of the list (after the army, or soon after a sighting).
      switch (CovertModule.researchWish(plan.profile.arsenal, CovertModule.recent(mem, s.state.turn), t.id)) {
        case CovertModule.wishPlanned:
          score = score < _planned ? score : _planned;
        case CovertModule.wishSighted:
          score = score < _sighted ? score : _sighted;
      }
      // The dials move whole branches up or down the order.
      final k = mem.knobs;
      if (t.branch == TechBranch.land || t.branch == TechBranch.defence) score -= (12 * k.martialResearch).round();
      if (t.branch == TechBranch.naval || t.branch == TechBranch.air) score -= (25 * k.navalAirResearch).round();
      // The AGI payment is the reserve itself: it is allowed to consume the
      // hoarded amount, while every ordinary technology must leave it intact.
      final canPayAgi = v.state.researchVictory && (t.id == 'agi_1' || t.id == ResearchRules.victoryTech) &&
          t.cost.entries.every((e) => v.amount(e.key) >= e.value);
      if (score >= bestScore || !(canPayAgi || _affordable(v, t.cost))) continue;
      bestScore = score;
      best = t;
    }
    return best;
  }
}
