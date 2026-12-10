import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/game/type_counts.dart';
import '../models/research/player_research.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import '../models/buildings/building_abilities.dart';
import '../models/buildings/wall.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'rule_helpers.dart';

/// Research: a library stores the knowledge, a university does the work (one
/// research at a time per university). A player may have up to three
/// libraries; only when the last one is gone is everything that was
/// researched forgotten.
class ResearchRules {
  ResearchRules._();

  static bool hasLibrary(GameState state, String playerId) => state.buildings
      .any((b) => b.ownerID == playerId && b.type == BuildingType.library);

  /// Extra attack of [type] units of [playerId] (e.g. 0.15 = +15%).
  static double attackBonus(GameState state, String playerId, UnitType type,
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

  /// What [unit] costs when trained in [trainer] after research discounts
  /// (barracks units get cheaper with a standing army).
  static Map<ResourceType, int> trainingCost(
      GameState state, String playerId, UnitTrainer trainer, UnitType unit,
      {TechTree tree = TechTree.standard}) {
    final base = trainer.getTrainingCost(unit);
    if (trainer is! Building || (trainer as Building).type != BuildingType.barracks) return base;
    final discount =
        _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + t.trainDiscount).clamp(0.0, 0.8);
    return base.map((k, v) => MapEntry(k, (v * (1 - discount)).round()));
  }

  /// Whether wounded units of [playerId] recover a little everywhere.
  static bool healsAnywhere(GameState state, String playerId,
          {TechTree tree = TechTree.standard}) =>
      _done0(state, playerId, tree).any((t) => t.healAnywhere);

  /// What share of the nominal upkeep [playerId] pays (1.0 = all of it).
  static double upkeepFactor(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    final saved = _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + t.upkeepDiscount);
    return (1 - saved).clamp(0.2, 1.0);
  }

  /// Extra maximum health of [type] units of [playerId].
  static double healthBonus(GameState state, String playerId, UnitType type,
          {TechTree tree = TechTree.standard}) =>
      _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + (t.healthBonus[type] ?? 0));

  /// A newly trained [unit] of [playerId] gets the health bonuses researched so far.
  static Unit shapeNewUnit(GameState state, String playerId, Unit unit,
      {TechTree tree = TechTree.standard}) {
    final cap = unit.combatCapability;
    final bonus = healthBonus(state, playerId, unit.type, tree: tree);
    if (cap == null || bonus <= 0) return unit;
    final max = (cap.maxHealth * (1 + bonus)).round();
    return unit.copyWith(combatCapability: cap.copyWith(maxHealth: max, currentHealth: max));
  }

  /// Range added to the player's towers.
  static int towerRangeBonus(GameState state, String playerId,
          {TechTree tree = TechTree.standard}) {
    final done = _done0(state, playerId, tree);
    return _towerRangeOf[done] ??= done.fold<int>(0, (sum, t) => sum + t.towerRange);
  }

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
    if (building is! Wall) return building;
    final bonus = _done0(state, playerId, tree).fold(0.0, (sum, t) => sum + t.wallHealthBonus);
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
    if (unlockers.isEmpty) return true;
    final done = state.researchOf(playerId).completed;
    return unlockers.any((t) => done.contains(t.id));
  }

  /// The technologies of the standard tree that unlock each unit, in tree
  /// order (the tree is a constant).
  static final Map<UnitType, List<Technology>> _standardUnlockers = {};

  /// Whether the technologies of [era] are open to [playerId]: the previous
  /// era must be researched to 60% including its key technology.
  static bool eraUnlocked(GameState state, String playerId, int era,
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
    var m = 1.0;
    for (final t in done) {
      m += t.yieldBonus[kind] ?? 0;
    }
    final building = switch (kind) {
      YieldKind.food => BuildingType.mill,
      YieldKind.wood => BuildingType.sawmill,
      YieldKind.minerals => BuildingType.masonsLodge,
    };
    var perBuilding = bonusPerBuilding;
    for (final t in done) {
      perBuilding += t.bonusBuildingBoost[kind] ?? 0;
    }
    return m + bonusBuildingsShare(state, playerId, building, perBuilding);
  }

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
    final levels = <int>[
      for (final b in state.buildings)
        if (b.ownerID == playerId && b.type == type) b.effectiveLevel,
    ]..sort((a, b) => b.compareTo(a));
    var share = 0.0;
    for (final level in levels.take(bonusBuildingsCounted)) {
      share += perBuilding + bonusPerLevel * (level - 1);
    }
    return share;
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
  static int turnsFor(GameState state, String playerId, Technology tech,
      {TechTree tree = TechTree.standard}) {
    var saved = 0;
    for (final id in state.researchOf(playerId).completed) {
      saved += tree.byId(id)?.researchTurnsSaved ?? 0;
    }
    final floor = tech.turns < 2 ? tech.turns : 2;
    final turns = tech.turns - saved;
    return turns < floor ? floor : turns;
  }

  /// Technologies [playerId] could start right now (known, not researched, not
  /// running, prerequisites done).
  static List<Technology> available(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    final running = r.active.values.map((a) => a.techId).toSet();
    return tree.technologies
        .where((t) =>
            t.implemented &&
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
    if (!eraUnlocked(state, playerId, tech.era, tree: tree)) {
      return ActionResult.fail(state, ActionError.eraLocked);
    }

    final r = state.researchOf(playerId);
    if (r.active.containsKey(universityId)) {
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
    final next = r.copyWith(active: {...r.active, universityId: ActiveResearch(techId, turnsFor(state, playerId, tech, tree: tree))});
    return ActionResult.ok(paid.copyWith(research: {...paid.research, playerId: next}));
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

  /// End of a round: forget everything without a library, otherwise let every
  /// running research move on and finish what is done.
  static GameState advance(GameState state, {TechTree tree = TechTree.standard}) {
    if (state.research.isEmpty) return state;
    final out = <String, PlayerResearch>{};
    for (final e in state.research.entries) {
      final playerId = e.key;
      var r = e.value;
      if (!hasLibrary(state, playerId)) {
        r = PlayerResearch.none;
      } else {
        final universities = state.buildings
            .where((b) => b.ownerID == playerId && b.type == BuildingType.university)
            .map((b) => b.id)
            .toSet();
        final completed = {...r.completed};
        final active = <String, ActiveResearch>{};
        for (final a in r.active.entries) {
          if (!universities.contains(a.key)) continue; // university lost: work lost
          final ticked = a.value.ticked();
          if (ticked.turnsLeft <= 0) {
            completed.add(ticked.techId);
          } else {
            active[a.key] = ticked;
          }
        }
        r = PlayerResearch(completed: completed, active: active);
        // Health bonuses of freshly finished technologies reach existing units.
        for (final id in completed.difference(e.value.completed)) {
          final t = tree.byId(id);
          if (t == null || t.healthBonus.isEmpty) continue;
          state = _upgradeUnits(state, playerId, t);
        }
      }
      if (!r.isEmpty) out[playerId] = r;
    }
    return state.copyWith(research: out);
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
