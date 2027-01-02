import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// Gaugamela, 331 BC: hold until the gap opens, ride through it to the tent of the Great King.
final alexanderGaugamela = mission(
  id: 'alexander_06',
  title: 'Gaugamela',
  rows: (Sketch(42, 28)
        ..mountain(1, 1, 8, 2)
        ..mountain(1, 25, 8, 26))
      .rows,
  sides: [
    player([
      library(2, 14),
      unit(UnitType.commander, 8, 14),
      ...block(UnitType.pikeman, 12, 6, 13), ...block(UnitType.pikeman, 13, 6, 13), ...block(UnitType.soldierTroop, 11, 9, 10),
      ...block(UnitType.rider, 10, 10, 8), ...block(UnitType.archer, 9, 11, 10),
    ], techs: macedonTechs, stock: stock(wood: 300, stone: 100, iron: 200, food: 10500)),
    // Parmenion holds his wing and does not ride off.
    directed('parmenion', "Parmenion's wing", [...block(UnitType.soldierTroop, 13, 19, 4, width: 2), ...block(UnitType.soldierTroop, 13, 21, 4, width: 2), ...block(UnitType.rider, 11, 19, 6, width: 2)], quietRounds: 0, otherwise: const Hold(Area(11, 19, 15, 23), leash: 2)),
    // Free but for the centre, which waits for the gap, and the guard at the tent.
    directed('persians', 'Darius', [
      ...block(UnitType.soldierTroop, 25, 6, 12, tag: 'centre'), ...block(UnitType.soldierTroop, 26, 6, 12, tag: 'centre'),
      ...block(UnitType.soldierTroop, 27, 6, 12, tag: 'centre'), ...block(UnitType.archer, 28, 7, 10, tag: 'centre'),
      ...block(UnitType.rider, 25, 19, 10, width: 5, tag: 'left'), ...block(UnitType.rider, 25, 22, 10, width: 5, tag: 'flank'),
      ...block(UnitType.rider, 25, 3, 8, width: 4, tag: 'chariots'), ...block(UnitType.archer, 29, 8, 6, tag: 'centre'),
      fortress(36, 13), unit(UnitType.archer, 35, 10, 'guard'), unit(UnitType.archer, 35, 15, 'guard'), ...block(UnitType.mercenary, 35, 11, 4, tag: 'guard'), ...block(UnitType.mercenary, 37, 11, 4, tag: 'guard'),
    ]),
  ],
  wars: const [War([you, 'persians']), War(['parmenion', 'persians'])],
  alliances: const [Alliance([you, 'parmenion'])],
  objectives: Objectives(
    places: const [
      NamedPlace('royal_tent', 36, 13, stages: {'through', 'tent'}),
    ],
    stages: const [
      Stage('hold', [Goal('wings', AnyOf([Fired('gap'), Fired('break')]))]),
      Stage('through', [Goal('king', Units(min: 4, area: Area(32, 9, 39, 17)))]),
      Stage('tent', [Goal('tent', Not(HeldPlace(36, 13, side: 'persians')))]),
    ],
    triggers: const [
      // The player's own move opens the gap: the Persians follow the riders out to the far side.
      Trigger('gap', Units(types: {UnitType.rider}, min: 4, area: Area(16, 1, 26, 4)), []),
      Trigger('break', GroupBroken({'centre', 'left', 'flank', 'chariots'}, fewerThan: 34), [Rout({'centre', 'left', 'flank', 'chariots'})]),
    ],
    orders: [
      const Order('persians', Assault(), groups: {'chariots'}, when: RoundReached(3)),
      const Order('persians', Advance(Area(12, 18, 18, 24)), groups: {'left'}, when: RoundReached(4)),
      const Order('persians', Assault(), groups: {'flank'}, when: RoundReached(5)),
      // The centre drifts towards the fighting wing: the gap opens.
      const Order('persians', Advance(Area(20, 18, 28, 24)), groups: {'centre'}, when: Fired('gap')),
      // No charge before the gap is there.
      const Order('persians', Hold(Area(25, 6, 29, 17)), groups: {'centre'}, id: 'centreWaits', until: AnyOf([GroupStruck({'centre'}), Fired('gap')])),
      garrison('persians', const Area(35, 11, 37, 14), groups: {'guard'}, leash: 3),
    ],
    defeat: const [commanderLost, AllOf([Not(Units(side: 'parmenion')), Not(Fired('gap'))]), Not(Units(min: 15))],
    roundLimit: 80,
    stars: const [Goal('riders', LostAtMost(4, units: {UnitType.rider})), Goal('fast', ByRound(30))],
    locks: antiquity,
    hints: const [Hint('gap', InStage('hold'))],
  ),
);
