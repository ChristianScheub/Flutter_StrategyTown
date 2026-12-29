import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 8. Across the Water: a ruin beyond the sea, and a city there.
final acrossTheWater = mission(
  id: 'foundations_08',
  title: 'Across the Water',
  rows: (Sketch(30, 16)
        ..water(11, 1, 18, 14)
        ..forest(2, 2, 4, 4)
        ..stone(2, 11, 3, 12)
        ..forest(23, 2, 26, 4)
        ..stone(26, 11, 27, 12)..food(7, 4, 9, 4))
      .rows,
  sides: [
    player([
      city(8, 8, level: 3), library(7, 8), farm(6, 7), farm(6, 8), farm(6, 9), const Piece.building(BuildingType.harbour, 10, 8),
      unit(UnitType.settler, 9, 9), unit(UnitType.soldierTroop, 9, 7),
    ], techs: {'tools', 'sawmilling', 'seafaring'}, stock: stock(wood: 700, stone: 300, iron: 200, food: 500)),
    directed('islanders', 'Islanders', [unit(UnitType.soldierTroop, 25, 7)], otherwise: const Stand()),
  ],
  wars: warWith(['islanders']),
  ruins: [(26, 6)],
  objectives: const Objectives(
    places: [
      NamedPlace('ruin', 26, 6, stages: {'search'}),
      NamedPlace('far_island', 23, 8, stages: {'search', 'settle'}),
    ],
    stages: [
      Stage('search', [Goal('ruin', RuinFound(26, 6))]),
      Stage('settle', [Goal('colony', Buildings(BuildingType.cityCenter, area: Area(19, 1, 28, 14)))]),
    ],
    defeat: [
      AllOf([Not(Units(types: {UnitType.settler})), Not(Buildings(BuildingType.cityCenter))]),
    ],
    roundLimit: 120,
    stars: [Goal('ships', LostAtMost(0, units: {UnitType.galley})), Goal('fast', ByRound(30))],
    hints: [Hint('boat', Not(Units(types: {UnitType.galley})))],
  ),
);
