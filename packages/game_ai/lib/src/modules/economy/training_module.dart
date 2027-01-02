import 'dart:math' show max, min;

import 'package:game_core/ai_support.dart';

import '../../analysis/counter_picker.dart';
import '../../analysis/event_outlook.dart';
import '../../analysis/work_sites.dart';
import '../../dials/ai_profile.dart';
import '../../dials/fort_dials.dart';
import '../../perception/ai_view.dart';
import '../../planning/ai_plan.dart';
import '../../planning/ai_threat.dart';
import '../../planning/idle_army.dart';
import '../ai_module.dart';

/// Decides what to train this turn and where. Workers and settlers come from
/// the safest, least built-up city; soldiers from a barracks.
base class TrainingModule extends AiModule {
  final AiPlan plan;

  TrainingModule(super.t) : plan = t.plan;

  static const _maxPerTurn = 4;

  // Without fog of war the training moves no enemy and builds it no tower, so
  // what is read from them is worked out once a turn instead of after every new
  // soldier. One thing can change: a recruit next to a concealed enemy unit
  // finds it, and then the army is read again (the number concealed drops).
  late final bool _enemyFixed = !s.state.fogOfWar;
  EnemyMix? _keptEnemy;
  int _keptHidden = 0;
  final Map<Position, bool> _keptFire = {};

  /// The enemy army [v] has in sight, [v] being a view of the session's state
  /// (kept between recruits; public for its test).
  EnemyMix enemy(AiView v) {
    if (!_enemyFixed) return EnemyMix(v.enemyArmy);
    final hidden = s.real.units.length - s.state.units.length;
    if (hidden != _keptHidden) {
      _keptEnemy = null;
      _keptHidden = hidden;
    }
    return _keptEnemy ??= EnemyMix(v.enemyArmy);
  }

  bool _underFire(AiView v, Position p) =>
      _enemyFixed ? _keptFire[p] ??= v.underTowerFire(p) : v.underTowerFire(p);

  /// A player with a strategic army can train more per round.
  int get _perTurn => (plan.strategicArmy ? 10 : _maxPerTurn) + _levyOfTheRich;

  /// Food in store for each soldier a rich player trains on top.
  static const foodPerExtraRecruit = 10000;

  /// A player that plays to win turns hoarded food into soldiers: the rules
  /// allow any number a round, and with a handful a round a war was lost as
  /// fast as it was fed, for hundreds of rounds.
  late final int _levyOfTheRich = () {
    if (!plan.playsToWin || !AiExperiment.on('massArmy') || AiExperiment.oldWar.contains(s.playerId)) return 0;
    final food = s.state.getPlayerResources(s.playerId).getAmount(ResourceType.food);
    return min(food ~/ foodPerExtraRecruit, AiExperiment.maxExtraRecruits);
  }();

  /// Food that stays in the store when soldiers are trained.
  static const _foodFloor = 120;

  /// Fighters that are trained at barracks and fortresses (the units of the
  /// table, plus the three classic ones), not commanders.
  static bool _isMilitary(UnitType t) =>
      t != UnitType.commander && UnitFactory.isCombatUnit(t) && UnitSpecs.of(t).domain == UnitDomain.land;

  void run() {
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    var trained = 0;
    if (plan.profile.arsenal.wantsDetectors && mem.sawStealthRecently(v.turn) &&
        v.unitCount(UnitType.mobileRadar) == 0 && ResearchRules.canTrain(s.state, s.playerId, UnitType.mobileRadar) &&
        _train(UnitType.mobileRadar)) {
      trained++;
    }
    if (plan.profile.arsenal.atLeast(ArsenalSkill.basic) &&
        mem.air.airSeen(v) && v.unitCount(UnitType.samLauncher) < mem.air.samLaunchersWanted &&
        ResearchRules.canTrain(s.state, s.playerId, UnitType.samLauncher) &&
        _train(UnitType.samLauncher, exact: true)) {
      trained++;
    }
    if (plan.profile.arsenal.atLeast(ArsenalSkill.basic) &&
        v.roleCount(CombatRole.fighter) == 0 &&
        v.unitCount(UnitType.mobileFlak) == 0 && v.enemyDronesSeen &&
        ResearchRules.canTrain(s.state, s.playerId, UnitType.mobileFlak) &&
        _train(UnitType.mobileFlak, exact: true)) {
      trained++;
    }
    // Before the wish list: under attack the workers must not eat what the defenders cost.
    var hired = 0;
    while (trained < _perTurn && hired < _hiredPerTurn && _hire()) {
      hired++;
      trained++;
    }
    for (final type in _wishlist(hired == 0 ? v : AiView(s.state, s.playerId), levies: hired == 0)) {
      if (trained >= _perTurn) break;
      if (_train(type)) trained++;
    }
  }

  /// The infantry a city of mine hires without a barracks: the newest kind, or null when none may be hired.
  UnitType? _hired(CityCenter city) => CityCenter.hired
      .where((t) => UnitUpgradeRules.offeredIn(s.state, s.playerId, city, t) && ResearchRules.canTrainAt(s.state, s.playerId, city, t))
      .firstOrNull;

  /// Infantry the cities hire in a round: the barracks still have to be built beside it.
  static const _hiredPerTurn = 3;

  /// Under attack without a barracks (a fortress alone trains nobody, see [_wishlist]), the city nearest the enemy hires one infantryman. Dearer than
  /// at a barracks, so only then, and no more of them than the army lacks.
  bool _hire() {
    if (!plan.profile.arsenal.upgradesUnits || plan.phase != AiPhase.defend) return false;
    final v = AiView(s.state, s.playerId);
    if (v.buildingCount(BuildingType.barracks) > 0 || v.army.length >= max(plan.armyTarget, 2 * v.myCities.length)) return false;
    final threats = v.threatsNear();
    int far(Building c) => [for (final e in threats) e.position.manhattanDistance(c.position)].fold(1 << 20, min);
    final cities = v.myCities.whereType<CityCenter>().toList()..sortSame((a, b) => far(a).compareTo(far(b)));
    for (final city in cities) {
      if (_underFire(v, city.position)) continue;
      final type = _hired(city);
      if (type == null) continue;
      final net = UpkeepRules.netFood(s.state, s.playerId) -
          (UnitSpecs.of(type).upkeep * ResearchRules.upkeepFactor(s.state, s.playerId)).ceil();
      if (net < 0 && v.amount(ResourceType.food) < -net * 25) continue;
      if (!plan.canHire(v, ResearchRules.trainingCost(s.state, s.playerId, city, type))) continue;
      if (s.train(city.id, type)) return true;
    }
    return false;
  }

  /// [levies]: whether commanders may be called up as defenders, as nobody was hired.
  List<UnitType> _wishlist(AiView v, {required bool levies}) {
    // No more farmers than there are fields for: the others would only eat.
    final farmers = v.unitCount(UnitType.farmer);
    var farmsNeeded = _need(plan.farmsTarget - v.buildingCount(BuildingType.farm) - farmers);
    if (farmsNeeded > 0) farmsNeeded = max(0, min(farmsNeeded, WorkSites.fields(v, farmers + farmsNeeded) - farmers));
    // The same for lumberjacks and miners.
    final lumberNeeded = _withWork(v, UnitType.lumberjack,
        _need(plan.lumberTarget - v.buildingCount(BuildingType.lumberCamp) - v.unitCount(UnitType.lumberjack)));
    final minesNeeded = _withWork(v, UnitType.miner,
        _need(plan.minesTarget - v.buildingCount(BuildingType.mine) - v.unitCount(UnitType.miner)));
    final workers = <UnitType>[
      ...List.filled(farmsNeeded, UnitType.farmer),
      ...List.filled(lumberNeeded, UnitType.lumberjack),
      ...List.filled(minesNeeded, UnitType.miner),
    ];

    // Iron is what soldiers are limited by: keep a few miners harvesting it.
    final ironShort = v.amount(ResourceType.iron) < 80 && (v.turn >= 10);
    final harvesterMiners = ironShort
        ? _withWork(v, UnitType.miner, _need(2 + v.myCities.length - v.unitCount(UnitType.miner) - minesNeeded),
            planned: minesNeeded)
        : 0;
    workers.addAll(List.filled(harvesterMiners, UnitType.miner));

    // Keep a few civilians around at all times (one per city), so the economy
    // can keep growing in long games instead of freezing once the targets are met.
    final civilians = v.unitCount(UnitType.farmer) +
        v.unitCount(UnitType.lumberjack) +
        v.unitCount(UnitType.miner);
    if (v.amount(ResourceType.food) >= 200 && civilians + workers.length < 1 + v.myCities.length) {
      // Only if there is still work for one; nobody takes the place otherwise.
      if (civilians.isOdd) {
        if (_withWork(v, UnitType.miner, 1, planned: minesNeeded + harvesterMiners) > 0) workers.add(UnitType.miner);
      } else if (WorkSites.fields(v, farmers + farmsNeeded + 1) > farmers + farmsNeeded) {
        workers.add(UnitType.farmer);
      }
    }

    // Settling goes on beside the arming: an army of a hundred and two cities
    // is not a strong empire. Only a fight at the doorstep stops it.
    // Next logic: enemies at a farm or a tower in the field are no fight at the
    // doorstep; a long war along the border used to stop the settling for
    // hundreds of rounds while the stores overflowed.
    final settler = (plan.wantsExpansion &&
            (plan.phase != AiPhase.defend || !plan.doorstep) &&
            v.unitCount(UnitType.settler) < _settlersAtOnce(v))
        ? [UnitType.settler]
        : <UnitType>[];

    final barracks = v.buildingCount(BuildingType.barracks);
    final hasBarracks = barracks > 0;
    final wantsArmy = plan.barracksTarget > 0;
    final commander = (barracks < plan.barracksTarget && v.unitCount(UnitType.commander) == 0)
        ? [UnitType.commander]
        : <UnitType>[];

    // Under attack without barracks: levy commanders from the city as defenders.
    final levy = (plan.phase == AiPhase.defend && !hasBarracks && levies)
        ? List.filled(_need(3 - v.unitCount(UnitType.commander)), UnitType.commander)
        : <UnitType>[];

    // (_need keeps a round's wishes small; a strategic player may wish for more.)
    // Events: food a drought would spoil, or a rich harvest brings, becomes soldiers.
    final extra = EventOutlook.extraSoldiers(s.state, s.playerId);
    // No enemy in reach and soldiers enough for every border: no more of them.
    final enough = hasBarracks && wantsArmy && IdleArmy.enoughSoldiers(v, mem, plan.profile, plan.posture);
    final shortfall = (enough
            ? 0
            : plan.strategicArmy
                ? (plan.armyTarget - v.army.length).clamp(0, 99)
                : _need(plan.armyTarget - v.army.length)) +
        extra;
    final siegeType = hasBarracks && wantsArmy && !enough ? _siegeType(v) : null;
    final military = hasBarracks && wantsArmy
        ? [
            if (siegeType != null) siegeType,
            ...List.generate(shortfall.clamp(0, (plan.strategicArmy ? 8 : 3) + (enough ? 0 : _levyOfTheRich) + extra),
                (_) => _militaryType(v)),
          ]
        : <UnitType>[];

    // An architect builds towers and walls at the front once the AI is wary.
    final architect = (((plan.posture != Posture.calm || plan.wantsResearch) &&
                plan.economyGate &&
                v.amount(ResourceType.stone) >= 100 &&
                v.unitCount(UnitType.architect) < _architectsWanted(v)) ||
            // Events: an architect for a dam against the flood.
            EventOutlook.wantsArchitect(s.state, s.playerId))
        ? [UnitType.architect]
        : <UnitType>[];

    return switch (plan.phase) {
      AiPhase.defend => [...settler, ...military, ...levy, ...architect, ...workers, ...commander],
      AiPhase.attack => [...settler, ...military, ...workers, ...commander, if (_siegeCrew) ...architect],
      AiPhase.expand => [...settler, ...workers, ...commander, ...military, ...architect],
      AiPhase.armUp => [...settler, ...commander, ...military, ...architect, ...workers],
      _ => [...settler, ...workers, ...commander, ...military, ...architect],
    };
  }

  /// How many of [wanted] more lumberjacks or miners find work, beside those there are and the [planned] ones: a tile
  /// to harvest or a site to build on for each. Where that is, is kept for [_train] (see [WorkSites.openings]).
  int _withWork(AiView v, UnitType worker, int wanted, {int planned = 0}) {
    if (wanted <= 0 || v.myCities.isEmpty) return 0;
    final type = worker == UnitType.lumberjack ? BuildingType.lumberCamp : BuildingType.mine;
    final target = worker == UnitType.lumberjack ? plan.lumberTarget : plan.minesTarget;
    final cost = baseBuildingCosts[type] ?? const {};
    // A site is work only if the building can be paid for, and the economy builds up to twice the target.
    var sites = plan.canSpend(v, cost) ? 2 * target - v.buildingCount(type) : 0;
    for (final e in cost.entries) {
      sites = min(sites, v.amount(e.key) ~/ e.value);
    }
    final open = WorkSites.openings(v, worker, v.unitCount(worker) + planned + wanted,
        cities: v.economyCities(v.myCities.first.position),
        harvest: [
          for (final e in WorkSites.harvestPerTurn(worker).entries)
            if (!_leftToBuildings(e.key, e.value)) e.key,
        ],
        sites: sites);
    if (open.length > (_openings[worker]?.length ?? 0)) _openings[worker] = open;
    return (open.length - planned).clamp(0, wanted);
  }

  /// The cities where a lumberjack or miner wished for finds work, one for each.
  final Map<UnitType, List<Position>> _openings = {};

  bool _leftToBuildings(ResourceType resource, int perTurn) =>
      plan.playsToWin &&
      AiExperiment.onFor('leaveHarvest', s.playerId) &&
      WorkSites.leftToBuildings(_income, resource, perTurn);

  /// What the buildings bring a round, looked up once a turn when first asked.
  late final ResourcesCollection _income =
      s.state.collectResourcesForPlayer(s.playerId, ResourcesCollection.empty());

  /// Improved logic: a war needs more architects for the siege towers.
  bool get _siegeCrew => plan.allFronts && AiExperiment.on('siegeCrew') && plan.targetOwner != null;

  int _architectsWanted(AiView v) =>
      (_siegeCrew ? _crewExtra : 0) + _architectsBase(v) + (mem.fort.job.isEmpty ? 0 : FortDials.extraArchitects);

  /// Settlers on the way at once: one, and with the improved logic ('expandMax')
  /// two once the stores are full (the land goes to whoever gets there first).
  int _settlersAtOnce(AiView v) =>
      plan.playsToWin && AiExperiment.on('expandMax') && v.amount(ResourceType.food) >= 1000000 ? 2 : 1;

  /// Two more for a siege crew, three for the bigger one.
  int get _crewExtra => AiExperiment.on('siegeMore') ? 3 : 2;

  /// One architect; a player that plays strategically (Medium) keeps one more
  /// for every three cities (at most three), to build towers beside the research.
  /// The improved logic has more to build (towers and walls by the library,
  /// more universities): two more, at most five.
  int _architectsBase(AiView v) => !plan.strategicArmy
      ? 1
      : plan.playsToWin && AiExperiment.on('architects')
          ? (2 + v.myCities.length ~/ 3).clamp(2, 5)
          : (1 + v.myCities.length ~/ 3).clamp(1, 3);

  int _need(int n) => n < 0 ? 0 : (n > 2 ? 2 : n);

  /// The land fighters the AI can train right now, strongest first. New units
  /// show up here as soon as their technology is researched. Siege units are
  /// listed separately.
  List<UnitType> _fighters(AiView v, {required bool siege}) {
    // Asked again and again while nothing changes (once per soldier wished): kept for the last state, with the ids the
    // question draws, which a repeated question draws as well.
    final kept = siege ? _keptSiege : _keptLine;
    if (kept != null && identical(kept.$1, v.state)) {
      for (var i = 0; i < kept.$3; i++) {
        GameRng.skipId();
      }
      return kept.$2;
    }
    final drawn = GameRng.idCalls;
    final list = _fightersNow(v, siege: siege);
    final entry = (v.state, list, GameRng.idCalls - drawn);
    siege ? _keptSiege = entry : _keptLine = entry;
    return list;
  }

  (GameState, List<UnitType>, int)? _keptLine, _keptSiege;

  /// The roster before the Arsenal and its later generations.
  static final Set<UnitType> _classic = {
    for (final t in UnitType.values.take(UnitType.virtualTower.index))
      for (UnitType? next = t; next != null; next = UnitSpecs.of(next).successor) next,
  };

  List<UnitType> _fightersNow(AiView v, {required bool siege}) {
    final trainers = _trainers(v);
    final options = <UnitType, double>{};
    Position? at; // the first city, looked up once when first needed
    for (final trainer in trainers) {
      for (final t in trainer.trainableUnits) {
        // The pre-Arsenal roster ends at virtualTower. Sorting the expanded
        // list by strength alone made elephants displace Easy's infantry.
        // What follows a unit of that roster belongs to it: the older one is no longer offered.
        if (plan.profile.arsenal == ArsenalSkill.none && !_classic.contains(t)) continue;
        if (UnitUpgradeRules.replacedIn(s.state, s.playerId, trainer, t)) continue;
        if (!_isMilitary(t) || !ResearchRules.canTrain(s.state, s.playerId, t)) continue;
        // A partisan cannot capture. Only an army that plans covert moves recruits one.
        if (t == UnitType.partisan && !plan.profile.arsenal.crossesCovertly) continue;
        if (t == UnitType.gasArtillery && (!plan.profile.arsenal.usesGas || v.opponents.isEmpty)) continue;
        final facts = _factsOf(t, at ??= v.myCities.first.position);
        if (facts.siege != siege) continue;
        // Knights stay a late, iron-rich choice as before.
        if (t == UnitType.knight && !(v.amount(ResourceType.iron) >= 90 && v.turn >= 40)) continue;
        options[t] = facts.strength;
      }
    }
    final byStrength = options.keys.toList()..sortSame((a, b) => options[b]!.compareTo(options[a]!));
    // The arsenal concept (stage 1, 6.5): the picker orders the candidates of this class by how well they meet the enemy army that
    // is in sight; at `ArsenalSkill.none` (Very easy and Easy) it returns the list as it is, strongest first, as before.
    return CounterPicker.rankLand(v, plan.profile, byStrength,
        strengthOf: (t) => options[t]!, costOf: (t) => _priceOf(t, trainers), enemy: () => enemy(v));
  }

  /// What a unit of [type] costs at the first of [trainers] that trains it (the sum of the amounts of the price).
  static double _priceOf(UnitType type, List<UnitTrainer> trainers) {
    for (final trainer in trainers) {
      if (trainer.canTrainUnit(type)) return trainer.getTrainingCost(type).values.fold(0, (a, b) => a + b).toDouble();
    }
    return UnitSpecs.of(type).foodCost.toDouble();
  }

  /// What the table says of a unit of each type, found from a unit made once.
  /// Making one draws an id: a later question draws that id too (without the
  /// text), so the ids of the units made after it are the same.
  static final List<_UnitFacts?> _facts = List.filled(UnitType.values.length, null);

  _UnitFacts _factsOf(UnitType t, Position at) {
    final known = _facts[t.index];
    if (known != null) {
      GameRng.skipId();
      return known;
    }
    final before = GameRng.idCalls;
    final unit = UnitFactory.createUnit(t, at, ownerID: s.playerId);
    // A type that draws other than one id is not kept (made anew each time).
    final facts = _UnitFacts(unit.isSiege, AiView.strengthOf(unit), unit.combatCapability?.attackRange ?? 1);
    if (GameRng.idCalls - before == 1) _facts[t.index] = facts;
    return facts;
  }

  /// My barracks and fortresses that are not under enemy tower fire; the
  /// same for every view of one state, so kept for the last one.
  List<UnitTrainer> _trainers(AiView v) {
    final last = _lastTrainers;
    if (last != null && identical(last.$1, v.state)) return last.$2;
    final buildings = v.myBuildings, trainers = <UnitTrainer>[];
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      if ((b.type == BuildingType.barracks || b.type == BuildingType.fortress) &&
          b is UnitTrainer &&
          !_underFire(v, b.position)) {
        trainers.add(b as UnitTrainer);
      }
    }
    _lastTrainers = (v.state, trainers);
    return trainers;
  }

  (GameState, List<UnitTrainer>)? _lastTrainers;

  /// The soldier to train next: the best of the line (ranged or close combat)
  /// the army has fewer of.
  UnitType _militaryType(AiView v) {
    final options = _fighters(v, siege: false);
    if (options.isEmpty) return UnitType.soldierTroop;
    bool ranged(UnitType t) => _factsOf(t, v.myCities.first.position).range > 1;
    final army = v.army;
    final rangedCount = army.where((u) => (u.combatCapability?.attackRange ?? 1) > 1).length;
    // The dial moves the wished share of ranged soldiers (0.5 as always).
    final wantRanged = army.isEmpty || rangedCount < army.length * mem.knobs.rangedShare;
    final line = options.where((t) => ranged(t) == wantRanged).toList();
    return (line.isEmpty ? options : line).first;
  }

  /// A siege unit when the enemy sits behind towers or walls and the army
  /// has too few of them.
  UnitType? _siegeType(AiView v) {
    // City centres fall by damage too: with enemy cities to take, siege units are wanted.
    if (v.knownEnemyTowers.isEmpty && plan.breachId == null && v.enemyCities.isEmpty) return null;
    final options = _fighters(v, siege: true);
    if (options.isEmpty) return null;
    final have = v.army.where((u) => u.isSiege).length;
    var wanted = ((v.army.length ~/ 6) * mem.knobs.siegeFactor).round().clamp(2, 12);
    // Towers fall by damage: enough siege units to bring the toughest tower
    // that stands at the target into breach within a few rounds, repair
    // counted (at most 24; more than that is no use against a tower that tall).
    if (plan.allFronts && AiExperiment.on('breachSiege')) {
      final owner = plan.targetOwner;
      var need = 0;
      for (final t in [...v.knownEnemyTowers, ...v.enemyCities]) {
        if (owner != null && t.ownerID != owner) continue;
        final n = v.siegeUnitsFor(t, options.first);
        if (n < 30 && n > need) need = n;
      }
      wanted = max(wanted, min(need, 24));
    }
    return have < wanted ? options.first : null;
  }

  /// If the wanted soldier is too expensive right now, another one is better
  /// than nothing (e.g. 115 food buys a soldier but not an archer).
  List<UnitType> _choicesFor(UnitType type, AiView v) {
    final siege = UnitSpecs.of(type).buildingDamage > 0;
    final others = _fighters(v, siege: siege).where((t) => t != type).toList();
    return [type, ...others];
  }

  bool _train(UnitType type, {bool exact = false}) {
    final v = AiView(s.state, s.playerId);
    final choices = exact || type == UnitType.mobileRadar ? [type] : _isMilitary(type) ? _choicesFor(type, v) : null;
    final List<Building> buildings;
    if (choices != null) {
      // A barracks under enemy tower fire only feeds the towers: its soldiers
      // would die the moment they appear.
      buildings = v.myBuildings
          .where((b) =>
              (b.type == BuildingType.barracks || b.type == BuildingType.fortress) &&
              !_underFire(v, b.position))
          .toList();
    } else {
      // Civilians keep a food reserve for a soldier when the posture asks for
      // one, and appear in the safest, least built-up city.
      if (!_isMilitary(type) &&
          v.amount(ResourceType.food) - UnitFactory.getUnitFoodCost(type) < plan.foodReserve) {
        return false;
      }
      // Commanders and architects go to the front city (they build there);
      // the rest stays away from it.
      final anchor = v.myCities.first.position;
      final front = v.frontCity;
      final goesToFront = type == UnitType.commander || type == UnitType.architect;
      final work = _openings[type];
      buildings = goesToFront && front != null
          ? [front, ...v.economyCities(anchor)]
          : work != null
              // A lumberjack or miner is trained where there is work for it.
              ? [for (final p in work) ...v.myCities.where((c) => c.position == p)]
              : v.economyCities(anchor);
    }
    // Events: food that a drought would spoil anyway may go below the floor.
    final floor = choices != null && EventOutlook.spendFood(s.state, s.playerId) ? 0 : _foodFloor;
    for (final candidate in choices ?? [type]) {
      // The air force is saving iron for an aircraft.
      if (choices != null &&
          plan.phase != AiPhase.defend &&
          mem.reserveIron > 0 &&
          v.amount(ResourceType.iron) < mem.reserveIron + 60) {
        continue;
      }
      // A unit that the farms cannot feed would only starve the army: allow it
      // when income covers it, or when the stock lasts a good while.
      final extra = (UnitSpecs.of(candidate).upkeep *
              ResearchRules.upkeepFactor(s.state, s.playerId))
          .ceil();
      final net = UpkeepRules.netFood(s.state, s.playerId) - extra;
      if (net < 0 && v.amount(ResourceType.food) < -net * 25) continue;
      // Do not spend the last food on soldiers (unless defending): farms,
      // civilians and the next round need some.
      if (choices != null &&
          plan.phase != AiPhase.defend &&
          v.amount(ResourceType.food) - UnitFactory.getUnitFoodCost(candidate) < floor) {
        continue;
      }
      for (final b in buildings) {
        if (b is UnitTrainer && UnitUpgradeRules.replacedIn(s.state, s.playerId, b as UnitTrainer, candidate)) continue;
        if (s.train(b.id, candidate)) {
          _openings[candidate]?.remove(b.position);
          return true;
        }
      }
    }
    return false;
  }
}

/// What the unit table says of a unit type (see [TrainingModule._factsOf]).
final class _UnitFacts {
  final bool siege;
  final double strength;
  final int range;
  const _UnitFacts(this.siege, this.strength, this.range);
}
