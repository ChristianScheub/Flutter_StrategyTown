import '../../models/buildings/building.dart';
import '../../models/buildings/building_abilities.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/research_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_threat.dart';
import 'ai_view.dart';

/// Decides what to train this turn and where. Workers and settlers come from
/// the safest, least built-up city; soldiers from a barracks.
class TrainingModule {
  final AgentSession s;
  final AiPlan plan;

  TrainingModule(this.s, this.plan);

  static const _maxPerTurn = 4;

  /// Food that stays in the store when soldiers are trained.
  static const _foodFloor = 120;

  static const _military = {UnitType.archer, UnitType.soldierTroop, UnitType.knight};

  void run() {
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    var trained = 0;
    for (final type in _wishlist(v)) {
      if (trained >= _maxPerTurn) break;
      if (_train(type)) trained++;
    }
  }

  List<UnitType> _wishlist(AiView v) {
    final farmsNeeded = _need(plan.farmsTarget - v.buildingCount(BuildingType.farm) - v.unitCount(UnitType.farmer));
    final lumberNeeded = _need(plan.lumberTarget - v.buildingCount(BuildingType.lumberCamp) - v.unitCount(UnitType.lumberjack));
    final minesNeeded = _need(plan.minesTarget - v.buildingCount(BuildingType.mine) - v.unitCount(UnitType.miner));
    final workers = <UnitType>[
      ...List.filled(farmsNeeded, UnitType.farmer),
      ...List.filled(lumberNeeded, UnitType.lumberjack),
      ...List.filled(minesNeeded, UnitType.miner),
    ];

    // Iron is what soldiers are limited by: keep a few miners harvesting it.
    final ironShort = v.amount(ResourceType.iron) < 80 && (v.turn >= 10);
    final harvesterMiners = ironShort
        ? _need(2 + v.myCities.length - v.unitCount(UnitType.miner) - minesNeeded)
        : 0;
    workers.addAll(List.filled(harvesterMiners, UnitType.miner));

    // Keep a few civilians around at all times (one per city), so the economy
    // can keep growing in long games instead of freezing once the targets are met.
    final civilians = v.unitCount(UnitType.farmer) +
        v.unitCount(UnitType.lumberjack) +
        v.unitCount(UnitType.miner);
    if (v.amount(ResourceType.food) >= 200 && civilians + workers.length < 1 + v.myCities.length) {
      workers.add([UnitType.farmer, UnitType.miner][civilians % 2]);
    }

    final settler = (plan.phase == AiPhase.expand && v.unitCount(UnitType.settler) == 0)
        ? [UnitType.settler]
        : <UnitType>[];

    final barracks = v.buildingCount(BuildingType.barracks);
    final hasBarracks = barracks > 0;
    final wantsArmy = plan.barracksTarget > 0;
    final commander = (barracks < plan.barracksTarget && v.unitCount(UnitType.commander) == 0)
        ? [UnitType.commander]
        : <UnitType>[];

    // Under attack without barracks: levy commanders from the city as defenders.
    final levy = (plan.phase == AiPhase.defend && !hasBarracks)
        ? List.filled(_need(3 - v.unitCount(UnitType.commander)), UnitType.commander)
        : <UnitType>[];

    final shortfall = _need(plan.armyTarget - v.army.length);
    final military = hasBarracks && wantsArmy
        ? List.generate(shortfall.clamp(0, 3), (_) => _militaryType(v))
        : <UnitType>[];

    // An architect builds towers and walls at the front once the AI is wary.
    final architect = (plan.posture != Posture.calm &&
            plan.economyGate &&
            v.amount(ResourceType.stone) >= 100 &&
            v.unitCount(UnitType.architect) == 0)
        ? [UnitType.architect]
        : <UnitType>[];

    return switch (plan.phase) {
      AiPhase.defend => [...military, ...levy, ...architect, ...workers, ...commander],
      AiPhase.attack => [...military, ...workers, ...commander],
      AiPhase.expand => [...settler, ...workers, ...commander, ...military, ...architect],
      AiPhase.armUp => [...commander, ...military, ...architect, ...workers],
      _ => [...workers, ...commander, ...military, ...architect],
    };
  }

  int _need(int n) => n < 0 ? 0 : (n > 2 ? 2 : n);

  UnitType _militaryType(AiView v) {
    final iron = v.amount(ResourceType.iron);
    final soldiers = v.unitCount(UnitType.soldierTroop) + v.unitCount(UnitType.knight);
    final knightsPossible = v.myBuildings.any((b) =>
        b.type == BuildingType.barracks &&
        b is UnitTrainer &&
        (b as UnitTrainer).canTrainUnit(UnitType.knight));
    if (iron >= 90 && v.turn >= 40 && knightsPossible) return UnitType.knight;
    return v.unitCount(UnitType.archer) <= soldiers ? UnitType.archer : UnitType.soldierTroop;
  }

  /// If the wanted soldier is too expensive right now, a cheaper one is better
  /// than nothing (e.g. 115 food buys a soldier but not an archer).
  static const _militaryChoices = {
    UnitType.knight: [UnitType.knight, UnitType.soldierTroop, UnitType.archer],
    UnitType.soldierTroop: [UnitType.soldierTroop, UnitType.archer],
    UnitType.archer: [UnitType.archer, UnitType.soldierTroop],
  };

  bool _train(UnitType type) {
    final v = AiView(s.state, s.playerId);
    final choices = _militaryChoices[type];
    final List<Building> buildings;
    if (choices != null) {
      // A barracks under enemy tower fire only feeds the towers: its soldiers
      // would die the moment they appear.
      buildings = v.myBuildings
          .where((b) => b.type == BuildingType.barracks && !v.underTowerFire(b.position))
          .toList();
    } else {
      // Civilians keep a food reserve for a soldier when the posture asks for
      // one, and appear in the safest, least built-up city.
      if (!_military.contains(type) &&
          v.amount(ResourceType.food) - UnitFactory.getUnitFoodCost(type) < plan.foodReserve) {
        return false;
      }
      // Commanders and architects go to the front city (they build there);
      // the rest stays away from it.
      final anchor = v.myCities.first.position;
      final front = v.frontCity;
      final goesToFront = type == UnitType.commander || type == UnitType.architect;
      buildings = goesToFront && front != null
          ? [front, ...v.economyCities(anchor)]
          : v.economyCities(anchor);
    }
    for (final candidate in choices ?? [type]) {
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
          v.amount(ResourceType.food) - UnitFactory.getUnitFoodCost(candidate) < _foodFloor) {
        continue;
      }
      for (final b in buildings) {
        if (s.train(b.id, candidate)) return true;
      }
    }
    return false;
  }
}
