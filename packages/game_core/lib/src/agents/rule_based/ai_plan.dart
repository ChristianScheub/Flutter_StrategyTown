import '../../models/buildings/building.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import 'ai_view.dart';

/// What the AI is mainly trying to do this turn. Economy upkeep happens in
/// every phase; the phase decides what extra effort goes where.
enum AiPhase {
  /// No city yet: get the first one founded.
  found,

  /// Build up farms, camps and mines.
  grow,

  /// Economy is healthy: look for new land and settle it.
  expand,

  /// Build barracks and an army.
  armUp,

  /// Enemy fighters are close to my things.
  defend,

  /// The army is strong enough: take enemy cities.
  attack,
}

/// Targets and the current phase, derived from the game state alone.
class AiPlan {
  final AiPhase phase;
  final int farmsTarget;
  final int lumberTarget;
  final int minesTarget;
  final int citiesTarget;
  final int armyTarget;

  /// How many barracks the AI wants (0 until an army is wanted).
  final int barracksTarget;

  /// True while the AI wants an army but has no barracks yet: other spending
  /// must leave enough for one, otherwise it is never affordable.
  final bool savingForBarracks;

  /// The enemy player this AI would attack (the weakest neighbour), if any.
  final String? targetOwner;

  const AiPlan({
    required this.phase,
    required this.farmsTarget,
    required this.lumberTarget,
    required this.minesTarget,
    required this.citiesTarget,
    required this.armyTarget,
    required this.targetOwner,
    required this.savingForBarracks,
    required this.barracksTarget,
  });

  static AiPlan decide(AiView v) {
    final cities = v.myCities.length;
    final turn = v.turn;
    final farms = v.buildingCount(BuildingType.farm);

    final farmsTarget = (2 + 2 * cities + turn ~/ 12).clamp(2, 5 * cities + 2);
    final lumberTarget = (1 + cities + turn ~/ 30).clamp(1, 2 * cities + 1);
    final minesTarget = (1 + cities + turn ~/ 25).clamp(1, 2 * cities + 1);
    final citiesTarget = (2 + turn ~/ 20).clamp(2, 8);
    // Spend surplus food on a bigger army instead of letting it pile up.
    final foodSurplus = ((v.amount(ResourceType.food) - 800) ~/ 200).clamp(0, 12);
    final armyTarget = (2 + turn ~/ 6 + 3 * cities + foodSurplus).clamp(2, 50);
    final targetOwner = v.weakestNeighbour();
    final savingForBarracks = cities > 0 &&
        v.buildingCount(BuildingType.barracks) == 0 &&
        (turn >= 12 || v.threatsNear(radius: 7).isNotEmpty);

    final threats = v.threatsNear(radius: 7);
    final threatStrength = threats.fold(0.0, (sum, u) => sum + AiView.strengthOf(u));
    final attackReady = _attackReady(v, targetOwner);

    final AiPhase phase;
    if (cities == 0) {
      phase = AiPhase.found;
    } else if (threats.isNotEmpty &&
        !(attackReady && v.armyStrength > 2.0 * threatStrength)) {
      // A threat only pins the AI down if its army cannot simply crush it.
      phase = AiPhase.defend;
    } else if (attackReady) {
      phase = AiPhase.attack;
    } else if (turn >= 6 &&
        cities < citiesTarget &&
        farms + v.unitCount(UnitType.farmer) >= 2 &&
        v.amount(ResourceType.food) >= 100) {
      phase = AiPhase.expand;
    } else if (turn >= 10 && v.army.length < armyTarget) {
      phase = AiPhase.armUp;
    } else {
      phase = AiPhase.grow;
    }

    return AiPlan(
      phase: phase,
      farmsTarget: farmsTarget,
      lumberTarget: lumberTarget,
      minesTarget: minesTarget,
      citiesTarget: citiesTarget,
      armyTarget: armyTarget,
      targetOwner: targetOwner,
      savingForBarracks: savingForBarracks,
      barracksTarget: _wantsArmy(phase, turn) ? 1 + cities ~/ 2 : 0,
    );
  }

  static bool _wantsArmy(AiPhase phase, int turn) =>
      phase == AiPhase.armUp ||
      phase == AiPhase.defend ||
      phase == AiPhase.attack ||
      turn >= 15;

  /// Whether [cost] can be paid without eating into the barracks reserve.
  bool canSpend(AiView v, Map<ResourceType, int> cost) {
    if (!v.canAfford(cost)) return false;
    if (!savingForBarracks) return true;
    final reserve = baseBuildingCosts[BuildingType.barracks] ?? const {};
    for (final e in reserve.entries) {
      if (v.amount(e.key) - (cost[e.key] ?? 0) < e.value) return false;
    }
    return true;
  }

  static bool _attackReady(AiView v, String? target) {
    if (target == null || v.turn < 20) return false;
    final mine = v.army;
    if (mine.length >= 3 && v.armySizeOf(target) == 0) return true;
    return mine.length >= 6 && v.armyStrength > 1.3 * v.defenceOf(target);
  }
}
