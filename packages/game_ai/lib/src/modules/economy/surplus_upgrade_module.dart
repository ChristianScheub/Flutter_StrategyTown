import 'package:game_core/ai_support.dart';

import '../../perception/ai_view.dart';
import '../../planning/ai_plan.dart';
import '../ai_module.dart';

/// Upgrades with the surplus, up to level 3: what the players do that do not upgrade by payback (`UpgradeModule`).
base class SurplusUpgradeModule extends AiModule {
  final AiPlan plan;

  SurplusUpgradeModule(super.t) : plan = t.plan!;

  /// What an upgrade must leave behind, so upgrading never starves other plans.
  static const _keep = {
    ResourceType.wood: 150,
    ResourceType.stone: 100,
    ResourceType.iron: 50,
    ResourceType.food: 50,
  };

  /// Upgrades production buildings, judged by what each upgrade really costs.
  /// A mine upgrade costs only wood, so when stone or iron is scarce the mines
  /// come first and are the only thing upgraded: it turns spare wood into more
  /// of the missing mineral and does not touch the scarce resource itself.
  void run() {
    final v = AiView(s.state, s.playerId);
    final mineralScarce = v.amount(ResourceType.stone) < 150 ||
        v.amount(ResourceType.iron) < 100;
    final types = mineralScarce
        ? const [BuildingType.mine]
        : const [BuildingType.mine, BuildingType.farm, BuildingType.lumberCamp];
    final candidates = v.myBuildings
        .where((b) => types.contains(b.type) && b.level < 3)
        .toList()
      ..sortSame((a, b) => a.level != b.level
          ? a.level.compareTo(b.level)
          : types.indexOf(a.type).compareTo(types.indexOf(b.type)));
    var upgraded = 0;
    for (final b in candidates) {
      if (upgraded >= 2) break;
      final cost = b.getUpgradeCost();
      final leavesEnough = cost.entries.every(
          (e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0));
      if (leavesEnough && plan.canSpend(v, cost) && s.upgrade(b.id)) upgraded++;
    }
  }
}
