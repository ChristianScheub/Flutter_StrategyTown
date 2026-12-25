import 'objectives/objective_library.dart';
import '../models/buildings/building.dart';
import '../models/buildings/buildings_by_owner.dart';
import '../models/game/game_state.dart';
import '../models/game/game_events.dart';
import '../models/game/type_counts.dart';
import '../models/research/player_research.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import '../models/buildings/building_abilities.dart';
import '../models/buildings/wall.dart';
import '../models/units/stealth.dart';
import '../models/units/unit.dart';
import '../models/map/position.dart';
import 'action_result.dart';
import 'city_area.dart';
import 'cyber_rules.dart';
import 'era_rules.dart';
import 'mastery_rules.dart';
import 'rule_helpers.dart';
import '../models/same_sort.dart';

/// Research: a library stores the knowledge, a university does the work (one
/// research at a time per university). A player may have up to three
/// libraries; only when the last one is gone is everything that was
/// researched forgotten.
class ResearchRules {
  static const victoryTech = 'agi_2';

  static bool runningFinal(GameState state, String id) => state.researchVictory &&
      state.researchOf(id).active.values.any((a) => a.techId == victoryTech);

  /// Full winner checks on cache misses, measured by the N-09 benchmark.
  static int victorsRuns = 0;

  static List<String> victors(GameState state) {
    if (GameState.measure) victorsRuns++;
    if (!state.researchVictory || state.research.isEmpty) return const [];
    return [for (final id in state.playerManager.playerIds)
      if (state.research[id]?.completed.contains(victoryTech) == true && !state.isEliminated(id)) id];
  }

  /// To be read only: it is kept for the next question.
  static Map<String, ({int stage, ActiveResearch? running})> raceOf(GameState state) {
    if (!state.researchVictory) return const {};
    // Asked for every view of a computer player: kept while the research and what decides who is still in stay.
    final last = _raceState;
    if (last != null &&
        last.turn == state.turn &&
        identical(last.research, state.research) &&
        identical(last.playerManager, state.playerManager) &&
        identical(last.units, state.units) &&
        identical(last.buildings, state.buildings) &&
        identical(last.playersIn, state.playersIn) &&
        identical(last.homeless, state.homeless) &&
        identical(last.capitalClaims, state.capitalClaims) &&
        identical(last.diplomacy, state.diplomacy)) {
      return _race;
    }
    final result = <String, ({int stage, ActiveResearch? running})>{};
    for (final id in state.activePlayerIds) {
      final r = state.researchOf(id);
      ActiveResearch? running;
      for (final a in r.active.values) {
        if (a.techId != 'agi_1' && a.techId != victoryTech) continue;
        if (running == null || a.turnsLeft < running.turnsLeft) running = a;
      }
      result[id] = (stage: r.completed.contains(victoryTech) ? 2 : r.completed.contains('agi_1') ? 1 : 0, running: running);
    }
    _raceState = state;
    return _race = result;
  }

  static GameState? _raceState;
  static Map<String, ({int stage, ActiveResearch? running})> _race = const {};

  ResearchRules._();

  static bool hasLibrary(GameState state, String playerId) =>
      // The counts are carried from list to list (the computer players ask again and again).
      TypeCounts.buildings(state.buildings, playerId, BuildingType.library) > 0;

  /// Extra attack of [type] units of [playerId] (e.g. 0.15 = +15%).
  static double attackBonus(GameState state, String playerId, UnitType type,
      {TechTree tree = TechTree.standard}) {
    final tech = techAttackBonus(state, playerId, type, tree: tree);
    // Mastery goes into the same sum; both together stop at +150%.
    final mastery = MasteryRules.attackBonus(state.researchOf(playerId), type);
    if (mastery == 0) return tech;
    final total = tech + mastery;
    if (total <= MasteryRules.attackCap) return total;
    return tech > MasteryRules.attackCap ? tech : MasteryRules.attackCap;
  }

  /// What the technologies alone add to the attack of [type] units.
  static double techAttackBonus(GameState state, String playerId, UnitType type,
      {TechTree tree = TechTree.standard}) {
    final done = ResearchRules._done0(state, playerId, tree);
    final sums = _bonusesOf[done] ??= _Bonuses();
    return sums.attack[type.index] ??= done.fold<double>(0.0, (sum, t) => sum + (t.attackBonus[type] ?? 0));
  }

  static double defenceBonus(GameState state, String playerId, UnitType type,
      {TechTree tree = TechTree.standard}) {
    final done = ResearchRules._done0(state, playerId, tree);
    final sums = _bonusesOf[done] ??= _Bonuses();
    return sums.defence[type.index] ??= done.fold<double>(0.0, (sum, t) => sum + (t.defenceBonus[type] ?? 0));
  }

  /// The attack and defence bonuses per unit type, kept per list of completed
  /// technologies (asked in every fight; summed as before on the first ask).
  static final Expando<_Bonuses> _bonusesOf = Expando();
  static final Expando<int> _strides = Expando();

  static int landStride(PlayerResearch research) =>
      _strides[research.completed] ??= research.completed.fold<int>(1, (stride, id) {
        final next = TechTree.standard.byId(id)?.landStride ?? 1;
        return next > stride ? next : stride;
      });

  /// What [unit] costs when trained in [trainer] after research discounts
  /// (barracks units get cheaper with a standing army).
  static Map<ResourceType, int> trainingCost(
      GameState state, String playerId, UnitTrainer trainer, UnitType unit,
      {TechTree tree = TechTree.standard}) {
    final base = trainer.getTrainingCost(unit);
    if (trainer is! Building) return base;
    final building = trainer as Building;
    var discount = 0.0;
    if (building.type == BuildingType.barracks) {
      discount += _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + t.trainDiscount);
      // A barracks next to housing trains cheaper.
      if (CityArea.hasNeighbour(state, playerId, building.position, BuildingType.housing)) {
        discount += housingBarracksDiscount;
      }
    } else if (building.type == BuildingType.harbour && hasLandmark(state, playerId, BuildingType.lighthouse)) {
      discount += lighthouseDiscount;
    }
    if (discount <= 0) return base;
    discount = discount.clamp(0.0, 0.8);
    return base.map((k, v) => MapEntry(k, (v * (1 - discount)).round()));
  }

  /// What a barracks next to housing takes off its training costs.
  static const double housingBarracksDiscount = 0.10;

  /// What the lighthouse takes off the cost of boats.
  static const double lighthouseDiscount = 0.20;

  /// What the granary takes off the food upkeep.
  static const double granaryDiscount = 0.10;

  /// What the arena adds to the health of units trained in its city.
  static const double arenaHealthBonus = 0.10;

  /// Whether [playerId] has a landmark of [type].
  static bool hasLandmark(GameState state, String playerId, BuildingType type) =>
      TypeCounts.buildings(state.buildings, playerId, type) > 0;

  /// Whether wounded units of [playerId] recover a little everywhere.
  static bool healsAnywhere(GameState state, String playerId,
          {TechTree tree = TechTree.standard}) =>
      _done0(state, playerId, tree).any((t) => t.healAnywhere);

  /// What share of the nominal upkeep [playerId] pays (1.0 = all of it).
  static double upkeepFactor(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    var saved = _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + t.upkeepDiscount);
    if (hasLandmark(state, playerId, BuildingType.granary)) saved += granaryDiscount;
    return (1 - saved).clamp(0.2, 1.0);
  }

  /// Extra maximum health of [type] units of [playerId]: technologies and
  /// mastery in one sum.
  static double healthBonus(GameState state, String playerId, UnitType type,
          {TechTree tree = TechTree.standard}) =>
      techHealthBonus(state, playerId, type, tree: tree) + MasteryRules.healthBonus(state.researchOf(playerId), type);

  /// What the technologies alone add to the maximum health of [type] units.
  static double techHealthBonus(GameState state, String playerId, UnitType type,
          {TechTree tree = TechTree.standard}) =>
      _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + (t.healthBonus[type] ?? 0));

  /// A newly trained [unit] of [playerId] gets the health bonuses researched
  /// so far, and the arena's when it is trained at [trainedAt] in a city
  /// with an arena (on its tiles, or the nearest own city).
  static Unit shapeNewUnit(GameState state, String playerId, Unit unit,
      {TechTree tree = TechTree.standard, Position? trainedAt}) {
    final cap = unit.combatCapability;
    var bonus = healthBonus(state, playerId, unit.type, tree: tree);
    if (trainedAt != null && cap != null && hasLandmark(state, playerId, BuildingType.arena)) {
      final area = CityArea.of(state);
      final home = area.homeCityOf(playerId, trainedAt);
      if (home != null &&
          area.buildingsIn(state, home.id).any((b) => b.type == BuildingType.arena && b.ownerID == playerId)) {
        bonus += arenaHealthBonus;
      }
    }
    if (cap == null || bonus <= 0) return unit;
    final max = (cap.maxHealth * (1 + bonus)).round();
    return unit.copyWith(combatCapability: cap.copyWith(maxHealth: max, currentHealth: max));
  }

  /// The damage a tower of [playerId] with the value [base] does to a building
  /// or an aircraft: the fortification mastery raises it (against units it
  /// goes through [attackBonus] of the tower's virtual unit, the same factor).
  static int towerDamage(GameState state, String playerId, int base) {
    final bonus = attackBonus(state, playerId, UnitType.virtualTower);
    return bonus == 0 ? base : (base * (1 + bonus)).round();
  }

  /// Range added to the player's towers.
  static int towerRangeBonus(GameState state, String playerId,
          {TechTree tree = TechTree.standard}) {
    final done = _done0(state, playerId, tree);
    return _towerRangeOf[done] ??= done.fold<int>(0, (sum, t) => sum + t.towerRange);
  }

  /// How many tiles farther every detector of [playerId] finds stealth units of [medium]: the sum of the `detectionBonus` of the
  /// completed technologies (arsenal concept 6.2.2 rule 2), kept per list of completed technologies like the sums below.
  static int detectionBonus(GameState state, String playerId, StealthMedium medium, {TechTree tree = TechTree.standard}) {
    final done = _done0(state, playerId, tree);
    final sums = _detectionOf[done] ??= List<int?>.filled(StealthMedium.values.length, null);
    return sums[medium.index] ??= done.fold<int>(0, (sum, t) => sum + (t.detectionBonus[medium] ?? 0));
  }

  static final Expando<List<int?>> _detectionOf = Expando();

  /// Sums asked again and again (in every fight and AI check), kept per list
  /// of completed technologies; each is summed as before, in the same order.
  static final Expando<int> _towerRangeOf = Expando();
  static final Expando<double> _upgradeDiscountOf = Expando();

  static Iterable<Technology> _done0(GameState state, String playerId, TechTree tree) {
    // Asked in every fight and many AI checks: the technologies are looked up
    // once per set of completed ids (a state's sets are never changed), in
    // the order of the set.
    final completed = state.researchOf(playerId).completed;
    final Map<TechTree, List<Technology>> byTree;
    if (identical(completed, _doneSet)) {
      byTree = _doneMap!;
    } else {
      byTree = _doneOf[completed] ??= Map.identity();
      _doneSet = completed;
      _doneMap = byTree;
    }
    return byTree[tree] ??= List.unmodifiable([
      for (final id in completed)
        if (tree.byId(id) case final t?) t,
    ]);
  }

  static final Expando<Map<TechTree, List<Technology>>> _doneOf = Expando();

  /// The set [_done0] asked last, checked before the expando.
  static Object? _doneSet;
  static Map<TechTree, List<Technology>>? _doneMap;

  /// What upgrading [building] costs [playerId] after research discounts.
  static Map<ResourceType, int> upgradeCost(GameState state, String playerId, Building building,
      {TechTree tree = TechTree.standard}) {
    final discount = upgradeDiscount(state, playerId, tree: tree);
    return building.getUpgradeCost().map((k, v) => MapEntry(k, (v * (1 - discount)).round()));
  }

  /// The share [upgradeCost] takes off every upgrade of [playerId].
  static double upgradeDiscount(GameState state, String playerId, {TechTree tree = TechTree.standard}) {
    final done = _done0(state, playerId, tree);
    return (_upgradeDiscountOf[done] ??= done.fold<double>(0.0, (sum, t) => sum + t.upgradeDiscount))
        .clamp(0.0, 0.8);
  }

  /// What building [type] costs [playerId] (walls get cheaper with masonry).
  static Map<ResourceType, int> buildCost(GameState state, String playerId, BuildingType type,
      {TechTree tree = TechTree.standard}) {
    final base = baseBuildingCosts[type] ?? const <ResourceType, int>{};
    if (type != BuildingType.wall) return base;
    final discount = _done0(state, playerId, tree)
        .fold(0.0, (sum, t) => sum + t.wallDiscount)
        .clamp(0.0, 0.8);
    return base.map((k, v) => MapEntry(k, (v * (1 - discount)).round()));
  }

  /// A newly built [building] of [playerId]: walls get the masonry health bonus.
  static Building shapeNewBuilding(GameState state, String playerId, Building building,
      {TechTree tree = TechTree.standard}) {
    // Walls: the masonry technologies and the fortification mastery; towers:
    // the mastery only.
    var bonus = MasteryRules.buildingHealthBonus(state.researchOf(playerId), building.type);
    if (building is Wall) bonus += _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + t.wallHealthBonus);
    if (bonus <= 0) return building;
    final max = (building.maxHealth * (1 + bonus)).round();
    return building.copyWith(maxHealth: max, currentHealth: max);
  }

  /// Whether [playerId] may train [unit] (some units need a technology).
  static bool canTrain(GameState state, String playerId, UnitType unit,
      {TechTree tree = TechTree.standard}) {
    final unlockers = identical(tree, TechTree.standard)
        ? _standardUnlockers[unit] ??= tree.technologies.where((t) => t.unlocksUnits.contains(unit)).toList()
        : tree.technologies.where((t) => t.unlocksUnits.contains(unit));
    // A hot path: one null check for every game that is no mission.
    if (ObjectiveLibrary.locksOf(state, playerId)?.units.contains(unit) ?? false) return false;
    if (unlockers.isEmpty) return true;
    final done = state.researchOf(playerId).completed;
    // A plain loop: a closure and its context were made for every question.
    for (final t in unlockers) {
      if (done.contains(t.id)) return true;
    }
    return false;
  }

  /// The technologies of the standard tree that unlock each unit, in tree
  /// order (the tree is a constant).
  static final Map<UnitType, List<Technology>> _standardUnlockers = {};

  /// The last era of this game: the one a mission is set in (see [Locks.era]), else the last of the tree.
  static int eraCap(GameState state, {TechTree tree = TechTree.standard}) {
    final scenario = state.scenario;
    if (scenario?.objectives == null) return tree.maxEra;
    return ObjectiveLibrary.of(scenario!.id).locks.era ?? tree.maxEra;
  }

  /// Whether the game stops before the last era of the tree: a mission set in its time.
  static bool eraCapped(GameState state) => eraCap(state) < TechTree.standard.maxEra;

  /// Whether the mission closes [t] to [playerId], by name or because its era is beyond the cap.
  static bool closedByMission(GameState state, String playerId, Technology t) =>
      t.era > eraCap(state) || (ObjectiveLibrary.locksOf(state, playerId)?.techs.contains(t.id) ?? false);

  /// Whether the technologies of [era] are open to [playerId]: the previous
  /// era must be researched to 60% including its key technology, and the
  /// game must reach that far (see [eraCap]).
  static bool eraUnlocked(GameState state, String playerId, int era,
      {TechTree tree = TechTree.standard}) =>
      era <= 1 || era <= eraCap(state, tree: tree) && eraResearched(state, playerId, era, tree: tree);

  /// Whether the research of [playerId] is enough for [era], leaving the cap aside.
  static bool eraResearched(GameState state, String playerId, int era,
      {TechTree tree = TechTree.standard}) {
    if (era <= 1) return true;
    final done = state.researchOf(playerId).completed;
    // The answer depends on the completed set (a state's sets are never
    // changed), the era and the tree only: worked out once per set.
    final eras = _erasOf[done] ??= _Eras(tree);
    if (!identical(eras.tree, tree)) return _eraUnlocked(done, era, tree);
    return eras.byEra[era] ??= _eraUnlocked(done, era, tree);
  }

  static bool _eraUnlocked(Set<String> done, int era, TechTree tree) {
    final previous = tree.technologies.where((t) => t.era == era - 1).toList();
    final count = previous.where((t) => done.contains(t.id)).length;
    final key = TechTree.eraKeys[era - 1];
    return count >= (previous.length * TechTree.eraProgress).ceil() &&
        (key == null || done.contains(key));
  }

  static final Expando<_Eras> _erasOf = Expando();

  /// Whether [playerId] may build [type] (some buildings need a technology).
  static bool canBuild(GameState state, String playerId, BuildingType type,
      {TechTree tree = TechTree.standard}) {
    if (ObjectiveLibrary.locksOf(state, playerId)?.buildings.contains(type) ?? false) return false;
    // Airships need a base an era before powered flight. Flight remains sufficient on its own.
    if (type == BuildingType.airfield && state.researchOf(playerId).completed.contains('airships')) return true;
    final needed = buildingRequiresTech[type];
    return needed == null || state.researchOf(playerId).completed.contains(needed);
  }

  /// Output multiplier for farms (food), lumber camps (wood) or mines
  /// (minerals): technologies add their bonus, and each bonus building
  /// (mill, sawmill, mason's lodge; up to three) adds 15%.
  static double yieldMultiplier(GameState state, String playerId, YieldKind kind,
      {TechTree tree = TechTree.standard}) {
    // The completed technologies of the tree, in the order of the set (the
    // same terms in the same order as looking each id up).
    final done = _done0(state, playerId, tree);
    // What the technologies give is kept per list of completed ones and kind:
    // adding it up again for every producer made many numbers to collect.
    final kinds = _yieldsOf[done] ??= List.filled(YieldKind.values.length, null);
    final tech = kinds[kind.index] ??= _techYield(done, kind);
    final building = switch (kind) {
      YieldKind.food => BuildingType.mill,
      YieldKind.wood => BuildingType.sawmill,
      YieldKind.minerals => BuildingType.masonsLodge,
    };
    return tech.$1 + bonusBuildingsShare(state, playerId, building, tech.$2);
  }

  /// The multiplier of the technologies [done] for [kind], and what each bonus building adds with them.
  static (double, double) _techYield(Iterable<Technology> done, YieldKind kind) {
    var m = 1.0;
    for (final t in done) {
      m += t.yieldBonus[kind] ?? 0;
    }
    var perBuilding = bonusPerBuilding;
    for (final t in done) {
      perBuilding += t.bonusBuildingBoost[kind] ?? 0;
    }
    return (m, perBuilding);
  }

  static final Expando<List<(double, double)?>> _yieldsOf = Expando();

  /// What each bonus building (mill, sawmill, mason's lodge) adds at level 1.
  static const double bonusPerBuilding = 0.15;

  /// What each level above 1 of a bonus building adds (up to its highest
  /// level, 3).
  static const double bonusPerLevel = 0.05;

  /// How many bonus buildings of one kind count (the best ones).
  static const int bonusBuildingsCounted = 3;

  /// The share the bonus buildings of [type] of [playerId] add: [perBuilding]
  /// each plus [bonusPerLevel] for each level above 1, for the
  /// [bonusBuildingsCounted] highest.
  static double bonusBuildingsShare(GameState state, String playerId, BuildingType type, double perBuilding) {
    // Most players have none or one; the count is cached per building list.
    if (TypeCounts.buildings(state.buildings, playerId, type) == 0) return 0;
    // What each counts beyond [perBuilding] (its level and its place), the
    // best ones summed; kept per list of buildings and map.
    final kept = _workshopsOf[state.buildings] ??= {};
    // One slot per type: asked for every producing building, so no key is put together.
    final ofPlayer = kept[playerId] ??= List.filled(BuildingType.values.length, null);
    final (count, extra) = ofPlayer[type.index] ??= _workshopsKept(state, playerId, type);
    return count * perBuilding + extra;
  }

  static final Expando<Map<String, List<(int, double)?>>> _workshopsOf = Expando();

  /// [_workshopExtras], kept for as long as the player's own buildings (their
  /// group in [BuildingsByOwner]) and the land of the cities are the same: it
  /// depends on nothing else, while almost every list of buildings differs from
  /// the one before only in another player's.
  static (int, double) _workshopsKept(GameState state, String playerId, BuildingType type) {
    final own = BuildingsByOwner.of(state.buildings, playerId);
    final land = CityArea.of(state).land;
    final kept = _workshopsOfOwn[own] ??= List.filled(BuildingType.values.length, null);
    final last = kept[type.index];
    if (last != null && identical(last.$1, land)) return last.$2;
    final extras = _workshopExtras(state, playerId, type);
    kept[type.index] = (land, extras);
    return extras;
  }

  static final Expando<List<(Object, (int, double))?>> _workshopsOfOwn = Expando();

  /// What a workshop adds when it stands at the edge of its city with a farm,
  /// camp or mine of its kind within two tiles.
  static const double workshopEdgeBonus = 0.05;

  /// The farm, camp or mine a workshop (mill, sawmill, mason's lodge) serves.
  static BuildingType? servedBy(BuildingType workshop) => switch (workshop) {
        BuildingType.mill => BuildingType.farm,
        BuildingType.sawmill => BuildingType.lumberCamp,
        BuildingType.masonsLodge => BuildingType.mine,
        _ => null,
      };

  /// Whether the workshop [b] gets [workshopEdgeBonus].
  static bool workshopAtEdge(GameState state, Building b) {
    final served = servedBy(b.type);
    if (served == null || !CityArea.of(state).isEdge(b.position)) return false;
    final own = BuildingsByOwner.of(state.buildings, b.ownerID);
    for (var i = 0, n = own.length; i < n; i++) {
      final o = own[i];
      if (o.type == served && o.position.manhattanDistance(b.position) <= 2) return true;
    }
    return false;
  }

  static (int, double) _workshopExtras(GameState state, String playerId, BuildingType type) {
    final extras = <double>[];
    final own = BuildingsByOwner.of(state.buildings, playerId);
    for (var i = 0, n = own.length; i < n; i++) {
      final b = own[i];
      if (b.type == type) {
        extras.add(bonusPerLevel * (b.effectiveLevel - 1) + (workshopAtEdge(state, b) ? workshopEdgeBonus : 0));
      }
    }
    extras.sortSame((a, b) => b.compareTo(a));
    var sum = 0.0;
    final counted = extras.take(bonusBuildingsCounted).toList();
    for (final e in counted) {
      sum += e;
    }
    return (counted.length, sum);
  }

  /// Share of maximum health that [playerId]'s units recover per round.
  static double healFraction(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    var best = 0.2;
    for (final id in state.researchOf(playerId).completed) {
      final f = tree.byId(id)?.healFraction;
      if (f != null && f > best) best = f;
    }
    return best;
  }

  /// Rounds a research of [tech] takes for [playerId] (research technologies
  /// shorten it, but never below 2 rounds, or the technology's own length if
  /// that is shorter).
  ///
  /// Asking for many technologies, hand over [visibleRivals] (see
  /// [EraRules.visibleRivals]) so that sight is worked out once. With
  /// [catchUp] false the time before catching up is returned (the screens
  /// show "9 -> 5 rounds").
  static int turnsFor(GameState state, String playerId, Technology tech,
      {TechTree tree = TechTree.standard, Building? university, Set<String>? visibleRivals, bool catchUp = true}) {
    final saved = turnsSaved(state, playerId, university: university, tree: tree);
    final floor = tech.turns < 2 ? tech.turns : 2;
    var turns = tech.turns - saved;
    if (turns < floor) turns = floor;
    if (!catchUp) return turns;
    // Catching up: what an ally knows takes half the time, what a rival you
    // can see knows 30% less (never below 2 rounds; the cost stays).
    final share = EraRules.catchUpShare(state, playerId, tech, visible: visibleRivals);
    return EraRules.shortened(turns, share);
  }

  /// Rounds every research of [playerId] saves (technologies, the great
  /// library, a university with library and housing next to it).
  static int turnsSaved(GameState state, String playerId, {Building? university, TechTree tree = TechTree.standard}) {
    var saved = 0;
    for (final id in state.researchOf(playerId).completed) {
      saved += tree.byId(id)?.researchTurnsSaved ?? 0;
    }
    // The great library saves a round everywhere; a university with a library
    // and housing right next to it one more.
    if (hasLandmark(state, playerId, BuildingType.greatLibrary)) saved += 1;
    if (university != null && universityNeighbourhood(state, playerId, university)) saved += 1;
    for (final effect in state.events.effects) {
      if (effect.kind == EventKind.rogueAi && effect.player == playerId && effect.runsIn(state.turn)) {
        return saved > effect.value ? saved - effect.value : 0;
      }
    }
    return saved;
  }

  /// Whether [university] has both a library and housing of [playerId] right
  /// next to it (it researches a round faster).
  static bool universityNeighbourhood(GameState state, String playerId, Building university) =>
      CityArea.hasNeighbour(state, playerId, university.position, BuildingType.library) &&
      CityArea.hasNeighbour(state, playerId, university.position, BuildingType.housing);

  /// Technologies [playerId] could start right now (known, not researched, not
  /// running, prerequisites done).
  static List<Technology> available(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    final running = r.active.values.map((a) => a.techId).toSet();
    final closed = ObjectiveLibrary.locksOf(state, playerId)?.techs ?? const <String>{};
    return tree.technologies
        .where((t) =>
            t.implemented &&
            !closed.contains(t.id) &&
            eraUnlocked(state, playerId, t.era, tree: tree) &&
            !r.completed.contains(t.id) &&
            !running.contains(t.id) &&
            t.requires.every(r.completed.contains))
        .toList();
  }

  static ActionResult startResearch(
      GameState state, String playerId, String universityId, String techId,
      {TechTree tree = TechTree.standard}) {
    final (building, err) = RuleLookup.ownedBuilding(state, playerId, universityId);
    if (building == null) return ActionResult.fail(state, err!);
    if (building.type != BuildingType.university) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    if (!hasLibrary(state, playerId)) return ActionResult.fail(state, ActionError.noLibrary);

    final tech = tree.byId(techId);
    if (tech == null) return ActionResult.fail(state, ActionError.unknownTechnology);
    if (!tech.implemented) return ActionResult.fail(state, ActionError.notAvailableYet);
    if (ObjectiveLibrary.locksOf(state, playerId)?.techs.contains(techId) ?? false) {
      return ActionResult.fail(state, ActionError.missionLocked);
    }
    if (!eraUnlocked(state, playerId, tech.era, tree: tree)) {
      return ActionResult.fail(state, ActionError.eraLocked);
    }

    final r = state.researchOf(playerId);
    if (r.busy(universityId)) {
      return ActionResult.fail(state, ActionError.universityBusy);
    }
    if (r.completed.contains(techId) || r.active.values.any((a) => a.techId == techId)) {
      return ActionResult.fail(state, ActionError.alreadyResearched);
    }
    if (!tech.requires.every(r.completed.contains)) {
      return ActionResult.fail(state, ActionError.missingPrerequisite);
    }
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnoughMultiple(tech.cost)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }

    final paid = state.updatePlayerResources(playerId, resources.subtractMultiple(tech.cost));
    final next = r.copyWith(active: {...r.active, universityId: ActiveResearch(techId, turnsFor(state, playerId, tech, tree: tree, university: building))});
    return ActionResult.ok(paid.copyWith(research: {...paid.research, playerId: next}));
  }

  /// [playerId] knows [techId] from now on (a find, as opposed to a research
  /// that ran its course): the technology is added and, as when a research
  /// finishes, its health bonuses reach the existing units. A new set is made,
  /// since what is derived from the completed technologies is kept per set.
  static GameState grant(GameState state, String playerId, String techId,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    if (r.completed.contains(techId)) return state;
    var next = state.copyWith(
        research: {...state.research, playerId: r.copyWith(completed: {...r.completed, techId})});
    final t = tree.byId(techId);
    if (t != null && t.healthBonus.isNotEmpty) next = _upgradeUnits(next, playerId, t);
    return next;
  }

  static GameState _upgradeUnits(GameState state, String playerId, Technology tech) {
    final units = state.units.map((u) {
      final bonus = tech.healthBonus[u.type];
      final cap = u.combatCapability;
      if (u.ownerID != playerId || bonus == null || cap == null) return u;
      final max = (cap.maxHealth * (1 + bonus)).round();
      return u.copyWith(
          combatCapability: cap.copyWith(
              maxHealth: max, currentHealth: cap.currentHealth + (max - cap.maxHealth)));
    }).toList();
    return state.copyWith(units: units);
  }

  /// The ids of the universities of every owner, in the order of [buildings].
  static Map<String, Set<String>> _universitiesByOwner(List<Building> buildings) {
    final out = <String, Set<String>>{};
    for (final b in buildings) {
      if (b.type == BuildingType.university) (out[b.ownerID] ??= <String>{}).add(b.id);
    }
    return out;
  }

  /// End of a round: forget everything without a library, otherwise let every
  /// running research move on and finish what is done.
  static GameState advance(GameState state, {TechTree tree = TechTree.standard}) {
    if (state.research.isEmpty) return state;
    final out = <String, PlayerResearch>{};
    final players = <String>[];
    // Every player's universities, from one pass over the buildings and only when somebody asks. Nothing below builds,
    // takes or removes a building, so it holds for the whole round.
    Map<String, Set<String>>? universitiesByOwner;
    Set<String> universitiesOf(String owner) => (universitiesByOwner ??= _universitiesByOwner(state.buildings))[owner] ?? const {};
    for (final e in state.research.entries.toList()) {
      final playerId = e.key;
      var r = e.value;
      if (!hasLibrary(state, playerId)) {
        // Everything researched is forgotten, and what runs is lost; the
        // mastery levels and the free levels not yet chosen stay.
        // A hack stays, with its author (arsenal concept 6.2.5): losing the library does not end it.
        r = PlayerResearch(
            mastery: r.mastery, giftEra: r.giftEra, giftsPending: r.giftsPending, hackedUntil: r.hackedUntil, hackedBy: r.hackedBy);
      } else {
        final universities = universitiesOf(playerId);
        final completed = {...r.completed};
        final active = <String, ActiveResearch>{};
        // A hacked player skips some of the ticks of every university, by the integer pattern of [CyberRules.skipsTick] (the round is
        // the one that ends now); a player that is not hacked takes the same path as before.
        final skip = r.hackedUntil > state.turn && CyberRules.skipsTick(state.turn, CyberRules.dragFor(r, state.turn, tree: tree));
        for (final a in r.active.entries) {
          if (!universities.contains(a.key)) continue; // university lost: work lost
          if (skip) {
            active[a.key] = a.value;
            continue;
          }
          final ticked = a.value.ticked();
          if (ticked.turnsLeft <= 0) {
            completed.add(ticked.techId);
          } else {
            active[a.key] = ticked;
          }
        }
        r = r.copyWith(completed: completed, active: active);
        // Health bonuses of freshly finished technologies reach existing units.
        for (final id in completed.difference(e.value.completed)) {
          final t = tree.byId(id);
          if (t == null || t.healthBonus.isEmpty) continue;
          state = _upgradeUnits(state, playerId, t);
        }
        if (r.masteryActive.isNotEmpty) players.add(playerId);
      }
      if (!r.isEmpty) out[playerId] = r;
    }
    state = state.copyWith(research: out);
    // Mastery levels that finished, and the free level of every era entered.
    for (final id in players) {
      state = MasteryRules.advance(state, id, universitiesOf(id));
    }
    for (final id in state.research.keys.toList()) {
      state = MasteryRules.settleGifts(state, id, tree: tree);
    }
    return state;
  }
}

/// The eras unlocked by one set of completed technologies of one tree.
final class _Eras {
  final TechTree tree;
  final Map<int, bool> byEra = {};
  _Eras(this.tree);
}

/// See [ResearchRules.attackBonus]: the sums per [UnitType.index].
final class _Bonuses {
  final List<double?> attack = List<double?>.filled(UnitType.values.length, null);
  final List<double?> defence = List<double?>.filled(UnitType.values.length, null);
}
