import '../../models/buildings/building.dart';
import '../../models/buildings/building_abilities.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_view.dart';

/// Decides what to train this turn and where. Workers and settlers come from
/// the city center, soldiers from a barracks.
class TrainingModule {
  final AgentSession s;
  final AiPlan plan;

  TrainingModule(this.s, this.plan);

  static const _maxPerTurn = 4;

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
    final keepCivilians = (v.amount(ResourceType.food) >= 200 &&
            civilians + workers.length < 1 + v.myCities.length)
        ? [UnitType.farmer, UnitType.miner][civilians % 2]
        : null;
    if (keepCivilians != null) workers.add(keepCivilians);

    final settler = (plan.phase == AiPhase.expand && v.unitCount(UnitType.settler) == 0)
        ? [UnitType.settler]
        : <UnitType>[];

    final hasBarracks = v.buildingCount(BuildingType.barracks) > 0;
    final wantsArmy = plan.phase == AiPhase.armUp ||
        plan.phase == AiPhase.defend ||
        plan.phase == AiPhase.attack ||
        v.turn >= 15;
    final commander = (v.buildingCount(BuildingType.barracks) < plan.barracksTarget &&
            wantsArmy &&
            v.unitCount(UnitType.commander) == 0)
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

    final architect = (plan.phase == AiPhase.defend &&
            v.buildingCount(BuildingType.defensiveTower) < 2 &&
            v.unitCount(UnitType.architect) == 0)
        ? [UnitType.architect]
        : <UnitType>[];

    return switch (plan.phase) {
      AiPhase.defend => [...military, ...levy, ...architect, ...workers, ...commander],
      AiPhase.attack => [...military, ...workers, ...commander],
      AiPhase.expand => [...settler, ...workers, ...commander, ...military],
      AiPhase.armUp => [...commander, ...military, ...workers],
      _ => [...workers, ...commander, ...military],
    };
  }

  int _need(int n) => n < 0 ? 0 : (n > 2 ? 2 : n);

  UnitType _militaryType(AiView v) {
    final iron = v.amount(ResourceType.iron);
    final soldiers = v.unitCount(UnitType.soldierTroop) + v.unitCount(UnitType.knight);
    final knightsPossible = v.myBuildings.any((b) =>
        b.type == BuildingType.barracks && b is UnitTrainer && (b as UnitTrainer).canTrainUnit(UnitType.knight));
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
      buildings = v.myBuildings.where((b) => b.type == BuildingType.barracks).toList();
    } else {
      // Civilians appear in the least built-up city so new and captured cities
      // get their own workers.
      final anchor = v.myCities.isEmpty ? null : v.myCities.first.position;
      buildings = anchor == null ? const [] : v.citiesNeedingGrowth(anchor);
    }
    for (final candidate in choices ?? [type]) {
      for (final b in buildings) {
        if (s.train(b.id, candidate)) return true;
      }
    }
    return false;
  }
}
