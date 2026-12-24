import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 7. Three Neighbours: words first.
final threeNeighbours = mission(
  id: 'foundations_07',
  title: 'Three Neighbours',
  rows: (Sketch(34, 24)..forest(8, 3, 11, 5)..forest(22, 18, 25, 20)..mountain(17, 1, 17, 6)..stone(6, 11, 7, 12)..stone(27, 11, 28, 12)..iron(16, 20, 17, 21)..food(22, 11, 22, 13)..food(4, 2, 6, 2)..food(27, 2, 29, 2)..food(4, 18, 4, 20)).rows,
  sides: [
    player([
      city(17, 12, level: 5), house(16, 12), house(18, 12), farm(14, 12), farm(14, 13), farm(20, 12), farm(20, 13),
      barracks(17, 14), tower(17, 10),
      unit(UnitType.soldierTroop, 16, 14), unit(UnitType.soldierTroop, 18, 14), unit(UnitType.soldierTroop, 16, 15),
      unit(UnitType.soldierTroop, 18, 15), unit(UnitType.archer, 17, 15), unit(UnitType.archer, 17, 16),
    ], stock: stock(wood: 600, stone: 400, iron: 200, food: 800)),
    rival('millers', 'The Millers', 'easy', [city(5, 5, level: 2), farm(3, 5), farm(3, 6), unit(UnitType.soldierTroop, 6, 6)], style: 'turtle'),
    rival('traders', 'The Traders', 'easy', [city(28, 5, level: 2), farm(30, 5), farm(30, 6), unit(UnitType.soldierTroop, 27, 6)], style: 'balanced'),
    rival('wolves', 'The Wolves', 'medium',
        [city(8, 19, level: 3), farm(6, 19), farm(6, 20), barracks(10, 19), unit(UnitType.soldierTroop, 10, 18)], style: 'rusher'),
  ],
  objectives: const Objectives(
    stages: [
      Stage('talk', [
        Goal('ally', AnyOf([RelationIs('millers', DiplomaticStatus.alliance), RelationIs('traders', DiplomaticStatus.alliance)])),
        Goal('wolves', AnyOf([RelationIs('wolves', DiplomaticStatus.peace), RelationIs('wolves', DiplomaticStatus.pact)])),
        Goal('time', RoundReached(8)),
      ]),
    ],
    defeat: [Not(Buildings(BuildingType.cityCenter))],
    roundLimit: 60,
    stars: [Goal('soon', ByRound(20)), Goal('peaceful', Not(Happened(Counter.warDeclared)))],
    hints: [Hint('talk', Not(AnyOf([RelationIs('millers', DiplomaticStatus.alliance), RelationIs('traders', DiplomaticStatus.alliance)])))],
  ),
);
