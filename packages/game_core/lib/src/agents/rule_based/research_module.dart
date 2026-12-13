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
import '../../rules/era_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/mastery_rules.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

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
    'drill', 'steel_armour', 'composite_bows', 'trade', 'gunpowder', 'forestry',
    'shipbuilding', 'fishing', 'crop_rotation', 'deep_mining', 'standing_army',
    'cavalry_charge', 'artillery', 'supply_lines', 'siege_crews', 'cavalry_tactics',
    'fortification', 'engineering',
    // The sky and the sea open up as soon as the age allows.
    'flight', 'air_transport', 'paratroopers', 'electricity', 'radar', 'fighters',
    'bombers', 'anti_air',
    'rifled_weapons', 'sharpshooters', 'modern_logistics', 'heavy_ordnance',
    'combustion', 'cavalry_doctrine', 'armoured_warfare', 'modern_medicine',
    'navigation', 'naval_supremacy',
  ];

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
    final universities = plan.advanced && AiExperiment.on('universities')
        ? (2 + v.myCities.length ~/ 2).clamp(2, 6)
        : (1 + v.myCities.length ~/ 2).clamp(1, 4);
    final earlyUniversities = universities < 2 ? universities : 2;
    if (v.buildingCount(BuildingType.university) < earlyUniversities && _universityRoom(v, earlyUniversities)) {
      return BuildingType.university;
    }
    // On trial: a second library (a third in a large realm) in another city,
    // so that losing one city does not forget everything researched.
    if (AiExperiment.trial(s.playerId, 'libraries') &&
        v.buildingCount(BuildingType.library) < _librariesWanted(v) &&
        v.myCities.length > v.buildingCount(BuildingType.library)) {
      return BuildingType.library;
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
    // The market turns idle food into iron, stone and wood (improved logic).
    if (plan.advanced &&
        AiExperiment.on('trade') &&
        done.contains('trade') &&
        v.buildingCount(BuildingType.market) == 0) {
      return BuildingType.market;
    }
    // Sea and sky, once the technologies are there.
    if (done.contains('fishing') &&
        v.buildingCount(BuildingType.harbour) < (v.myCities.length >= 5 ? 2 : 1) &&
        v.turn >= mem.harbourRetryTurn) {
      return BuildingType.harbour;
    }
    // One airfield per few cities, and another when the aircraft cannot reach
    // the target from the ones it has (fuel range plus a drop of 4).
    final airfields = v.buildingCount(BuildingType.airfield);
    final goal = _airGoal(v, v.myCities.first.position);
    final tooFar = goal != null &&
        airfields > 0 &&
        v.myBuildings
            .where((b) => b.type == BuildingType.airfield)
            .every((b) => b.position.manhattanDistance(goal) > 14);
    if (done.contains('flight') &&
        airfields < (tooFar ? 3 : (1 + v.myCities.length ~/ 4).clamp(1, 3)) &&
        v.army.length >= 4) {
      return BuildingType.airfield;
    }
    if (done.contains('anti_air') &&
        v.enemyAirSeen &&
        v.buildingCount(BuildingType.flakTower) < v.myCities.length.clamp(1, 3)) {
      return BuildingType.flakTower;
    }
    // A landmark for every big city with room for one, once the stores allow.
    final landmark = _nextLandmark(v);
    if (landmark != null) return landmark;
    if (v.buildingCount(BuildingType.university) < universities && _universityRoom(v, universities)) {
      return BuildingType.university;
    }
    return null;
  }

  /// Libraries kept on trial ('libraries'): one more from three cities on,
  /// up to the most allowed from eight.
  static int _librariesWanted(AiView v) {
    final cities = v.myCities.length;
    final wanted = cities >= 8 ? 3 : (cities >= 3 ? 2 : 1);
    final most = BuildRules.maxPerPlayer[BuildingType.library] ?? wanted;
    return wanted < most ? wanted : most;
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
    final cities = [...v.myCities]..sort((a, b) => b.level.compareTo(a.level));
    for (final c in cities) {
      if (c is! CityCenter) continue;
      final why = BuildRules.cityUpgradeError(s.state, s.playerId, c);
      if (why == ActionError.capitalTaken) continue;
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
    if (BuildRules.cityUpgradeError(s.state, s.playerId, capital) == ActionError.capitalTaken) return;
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
  ];

  /// The next landmark to build, when a city of level 5 has a free place for
  /// it and the stores are rich.
  BuildingType? _nextLandmark(AiView v) {
    final area = CityArea.of(s.state);
    final big = v.myCities.where((c) => CityArea.landmarkSlotsFor(c.level) >
        area.buildingsIn(s.state, c.id).where((b) => landmarkTypes.contains(b.type)).length);
    if (big.isEmpty) return null;
    final cost = baseBuildingCosts[BuildingType.granary]!;
    // Only out of plenty: twice the price in the stores.
    if (!cost.entries.every((e) => v.amount(e.key) >= 2 * e.value + (_reserve[e.key] ?? 0))) return null;
    for (final t in _landmarks) {
      if (v.buildingCount(t) > 0) continue;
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
    // A further library goes to a city without one (on trial).
    final spread = type == BuildingType.library &&
        AiExperiment.trial(s.playerId, 'libraries') &&
        v.buildingCount(BuildingType.library) > 0;
    for (final city in cities) {
      if (growing != null && city.id != growing) continue;
      if (spread &&
          area.buildingsIn(s.state, city.id).any((b) => b.type == BuildingType.library && b.ownerID == s.playerId)) {
        continue;
      }
      final sites = [
        for (final p in area.freeSitesOf(s.state, city.id))
          if (BuildRules.zoneError(s.state, s.playerId, type, p) == null && !v.underTowerFire(p)) p,
      ];
      if (sites.isEmpty) continue;
      int score(Position p) {
        var n = 0;
        for (final b in s.state.buildings) {
          if (b.ownerID != s.playerId || b.position.manhattanDistance(p) != 1) continue;
          if (_likes(type, b.type)) n += 10;
        }
        return n - p.manhattanDistance(builder.position);
      }
      sites.sort((a, b) => score(b).compareTo(score(a)));
      for (final p in sites.take(5)) {
        if (p == builder.position || PathFinder.path(s.state, builder, p, maxNodes: 1500) != null) return p;
      }
    }
    if (type != BuildingType.housing && !landmarkTypes.contains(type)) _wantGrowth(v);
    return null;
  }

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
  /// fuel range and the paratroopers' jump reach it), outside tower fire.
  Position? _airfieldSite(AiView v, Unit builder, MapScan scan) {
    final goal = _airGoal(v, builder.position);
    final cities = [...v.myCities.where((c) => !v.underTowerFire(c.position))];
    if (cities.isEmpty) return null;
    if (goal == null) {
      final origin = v.frontCity ?? cities.first;
      return scan.nearestReachable(builder, origin.position, 8,
          (t) => scan.canPlace(s.playerId, BuildingType.airfield, t.position), minRadius: 2);
    }
    cities.sort((a, b) => a.position.manhattanDistance(goal).compareTo(b.position.manhattanDistance(goal)));
    final city = cities.first.position;
    final tiles = <Position>[];
    for (var d = 2; d <= 8; d++) {
      for (final p in scan.ring(city, d)) {
        if (scan.canPlace(s.playerId, BuildingType.airfield, p) && !v.underTowerFire(p)) tiles.add(p);
      }
    }
    tiles.sort((a, b) => a.manhattanDistance(goal).compareTo(b.manhattanDistance(goal)));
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
    final architects = v.unitsOf(UnitType.architect).where((a) => a.canAct).toList();
    if (architects.isEmpty) return;
    final Unit builder = architects.firstWhere(
        (a) => mem.homeProject[a.id] == type, orElse: () => architects.first);
    final underway = mem.homeProject[builder.id] == type && mem.buildSites.containsKey(builder.id);
    // Improved logic: while it saves up, the architect already walks to the
    // site instead of being sent back and forth by the other modules.
    final walkAhead = plan.advanced && AiExperiment.on('architects') && !underway && !_affordable(v, cost);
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
        final steps = route.length - 1 < builder.actionsLeft ? route.length - 1 : builder.actionsLeft;
        if (steps > 0) s.move(builder.id, route[steps - 1]);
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

  /// The free level of a new era goes at once to the line with the most units
  /// (ties: the first line of [MasteryRules.lines]); the gift needs no
  /// university and no library.
  void _chooseGifts() {
    while (s.state.researchOf(s.playerId).giftsPending > 0) {
      final lines = MasteryRules.giftLines(s.state, s.playerId);
      if (lines.isEmpty) return;
      final v = AiView(s.state, s.playerId);
      final weighed = AiExperiment.trial(s.playerId, 'mastery');
      var best = lines.first;
      var most = -1.0;
      for (final l in lines) {
        final n = weighed ? _weight(v, l) : _holdings(v, l).toDouble();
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

  /// What [line] is worth to me (on trial 'mastery'): the strength of its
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

  /// The strength a tower is counted as for the fortification line: about a
  /// strong unit, as its level raises both its damage and its health.
  static const double _towerWorth = 30;

  /// On trial 'mastery': mastery starts from this era (its first levels cost
  /// little and help every fight from then on).
  static const int _masteryEra = 2;

  /// Buys one level of mastery at a free university when all of this holds:
  /// - the player has researched [MasteryRules.aiMinTechs] technologies or
  ///   stands in era [MasteryRules.aiMinEra] (whichever comes first);
  /// - at most half of the universities work on mastery (the others keep to
  ///   the tree), unless no technology can be started at all (tree finished
  ///   or waiting for an era), then all may;
  /// - the line is the one with the highest units / (level + 1) (so lines take
  ///   turns, weighted by the number of their units); fortification takes part
  ///   from [MasteryRules.aiMinTowers] towers and fortresses on; a line with
  ///   no unit is never bought;
  /// - the player can pay [MasteryRules.aiStockFactor] times the price and
  ///   keeps the usual reserve (training and buildings go on).
  bool _buyMastery(AiView v) {
    final r = s.state.researchOf(s.playerId);
    final weighed = AiExperiment.trial(s.playerId, 'mastery');
    if (weighed) {
      if (EraRules.eraOf(s.state, s.playerId) < _masteryEra) return false;
    } else if (r.completed.length < MasteryRules.aiMinTechs &&
        EraRules.eraOf(s.state, s.playerId) < MasteryRules.aiMinEra) {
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
      final st = MasteryRules.status(s.state, s.playerId, i.line);
      if (st.blocker != null && st.blocker != ActionError.notEnoughResources) continue;
      final score = (weighed ? _weight(v, i.line) : held) / (st.level + 1);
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
    final me = s.playerId;
    final eraOrder = AiExperiment.trial(me, 'eraorder');
    final catchUp = AiExperiment.trial(me, 'catchup');
    if (eraOrder || catchUp) return _pickByEra(v, eraOrder: eraOrder, catchUp: catchUp);
    final available = ResearchRules.available(s.state, s.playerId);
    Technology? best;
    var bestScore = 1 << 30;
    for (final t in available) {
      final score = _score(t);
      if (score >= bestScore || !_affordable(v, t.cost)) continue;
      bestScore = score;
      best = t;
    }
    return best;
  }

  /// The place of [t] in the order of research (lower is sooner).
  int _score(Technology t) {
    var score = priority.indexOf(t.id);
    // What is not on the list comes last, the cheapest first: the universities
    // never sit idle once the wanted technologies are learned.
    if (score < 0) score = 1000 + t.cost.values.fold(0, (a, b) => a + b);
    if (plan.posture != Posture.calm && _martial.contains(t.id)) score -= 12;
    // The dials move whole branches up or down the order.
    final k = mem.knobs;
    if (t.branch == TechBranch.land || t.branch == TechBranch.defence) score -= (12 * k.martialResearch).round();
    if (t.branch == TechBranch.naval || t.branch == TechBranch.air) score -= (25 * k.navalAirResearch).round();
    return score;
  }

  /// How far the way to the key technology of the era comes forward.
  static const _keyPathBonus = 10;

  /// How far a technology comes forward that a rival I can see knows
  /// already (30% less time), and one an ally knows (half the time).
  static const _rivalBonus = 6;
  static const _allyBonus = 10;

  /// The order with the eras in mind (on trial):
  ///  * [eraOrder]: the technologies on the way to the key technology of my
  ///    era come first (it opens the next era); while the best one is out of
  ///    reach, nothing else is started that takes what it lacks (the stores
  ///    save for it once half of that is there); a technology off the list
  ///    of a costly era (from the fourth on) only out of plenty.
  ///  * [catchUp]: what a rival I can see, or an ally, knows already takes
  ///    less time (see [EraRules.catchUpShare]) and comes first; what nobody
  ///    knows waits a little, perhaps someone learns it meanwhile.
  Technology? _pickByEra(AiView v, {required bool eraOrder, required bool catchUp}) {
    final state = s.state;
    final me = s.playerId;
    final available = ResearchRules.available(state, me);
    if (available.isEmpty) return null;
    final done = state.researchOf(me).completed;
    Set<String> keyPath = const {};
    if (eraOrder) {
      final key = EraRules.keyTechs[EraRules.eraOf(state, me)];
      if (key != null && !done.contains(key)) keyPath = _waysTo(key, done);
    }
    final visible = catchUp ? EraRules.visibleRivals(state, me) : null;
    final scored = <(Technology, int)>[];
    for (final t in available) {
      var score = _score(t);
      if (keyPath.contains(t.id)) score -= _keyPathBonus;
      if (catchUp) {
        score -= switch (EraRules.catchUpOf(state, me, t.id, visible: visible)) {
          CatchUp.ally => _allyBonus,
          CatchUp.rival => _rivalBonus,
          CatchUp.none => 0,
        };
      }
      scored.add((t, score));
    }
    scored.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$1.id.compareTo(b.$1.id));
    // What the best technology still lacks, while it is out of reach.
    Set<ResourceType>? short;
    for (final (t, score) in scored) {
      if (eraOrder && score >= 1000 && t.era >= 4 && !_plenty(v, t.cost)) continue;
      if (short != null && t.cost.keys.any(short.contains)) continue;
      if (_affordable(v, t.cost)) return t;
      if (eraOrder && short == null) {
        final lacking = {
          for (final e in t.cost.entries)
            if (v.amount(e.key) - e.value < (_reserve[e.key] ?? 0)) e.key,
        };
        // Saving only pays when half of it is there already.
        final near = lacking.every((r) => 2 * v.amount(r) >= t.cost[r]! + (_reserve[r] ?? 0));
        if (near && lacking.isNotEmpty) short = lacking;
      }
    }
    return null;
  }

  /// [key] and the technologies it needs that are not [done] yet.
  static Set<String> _waysTo(String key, Set<String> done) {
    final out = <String>{};
    final open = [key];
    while (open.isNotEmpty) {
      final id = open.removeLast();
      if (done.contains(id) || !out.add(id)) continue;
      final t = TechTree.standard.byId(id);
      if (t != null) open.addAll(t.requires);
    }
    return out;
  }

  /// Twice the price in the stores, on top of the reserve.
  bool _plenty(AiView v, Map<ResourceType, int> cost) =>
      cost.entries.every((e) => v.amount(e.key) >= 2 * e.value + (_reserve[e.key] ?? 0));
}
