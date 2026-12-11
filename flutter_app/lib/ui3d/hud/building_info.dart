import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'hud_style.dart';
import 'model_icon.dart';

/// What one of my buildings does, in a line under its name, and for farms,
/// lumber camps and mines what they bring each round.
class BuildingInfo extends StatelessWidget {
  final GameState state;
  final Building building;

  const BuildingInfo({super.key, required this.state, required this.building});

  /// What [type] does for its owner, in a few words.
  static String role(BuildingType type) => switch (type) {
        BuildingType.cityCenter => 'The heart of your city: trains units',
        BuildingType.farm => 'Brings food every round',
        BuildingType.lumberCamp => 'Brings wood every round',
        BuildingType.mine => 'Brings stone and iron every round',
        BuildingType.barracks => 'Trains soldiers, cheaper with each level',
        BuildingType.defensiveTower => 'Shoots at enemies in range each round',
        BuildingType.flakTower => 'Shoots down aircraft in range',
        BuildingType.fortress => 'Strong defence; trains troops',
        BuildingType.wall => 'Blocks the way for enemies',
        BuildingType.library => 'Keeps your research. Up to 3: it is lost only when the last one is gone',
        BuildingType.university => 'Researches one technology at a time',
        BuildingType.market => 'Trades one resource for another',
        BuildingType.harbour => 'Builds boats',
        BuildingType.airfield => 'Builds and refuels aircraft',
        BuildingType.dam => 'Lets land units cross the water',
        BuildingType.warehouse => 'Stores goods',
        BuildingType.sawmill => 'Raises the wood your lumber camps bring',
        BuildingType.mill => 'Raises the food your farms bring',
        BuildingType.masonsLodge => 'Raises the stone and iron your mines bring',
      };

  /// What [b] brings its owner each round, research and bonus buildings
  /// included (empty for buildings that bring nothing).
  static Map<ResourceType, int> yieldOf(GameState state, Building b) {
    int times(int v, YieldKind k) => (v * ResearchRules.yieldMultiplier(state, b.ownerID, k)).round();
    return switch (b) {
      Farm f => {ResourceType.food: times(f.foodPerTurn, YieldKind.food)},
      LumberCamp c => {ResourceType.wood: times(c.woodPerTurn, YieldKind.wood)},
      Mine m => {
          if (m.stonePerTurn > 0) ResourceType.stone: times(m.stonePerTurn, YieldKind.minerals),
          if (m.ironPerTurn > 0) ResourceType.iron: times(m.ironPerTurn, YieldKind.minerals),
        },
      _ => const {},
    };
  }

  @override
  Widget build(BuildContext context) {
    final yields = yieldOf(state, building);
    return Container(
      key: const ValueKey('buildingInfo'),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: const Color(0x10FFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: HudStyle.rim.withValues(alpha: 0.6)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        const Icon(Icons.info_outline_rounded, size: 16, color: HudStyle.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(role(building.type),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5, height: 1.3)),
        ),
        for (final e in yields.entries) ...[
          const SizedBox(width: 10),
          Container(
            key: ValueKey('yield-${e.key.name}'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: HudStyle.good.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ResourceIcon(e.key, size: 14),
              const SizedBox(width: 4),
              Text('+${e.value}',
                  style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w700)),
              const Text(' /round', style: TextStyle(color: HudStyle.muted, fontSize: 11)),
            ]),
          ),
        ],
      ]),
    );
  }
}
