import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Borodino, 1812: the redoubts, and their horse round your flank while you storm the last.
final napoleonBorodino = mission(
  age: 3,
  id: 'napoleon_07',
  title: 'Borodino',
  rows: (Sketch(40, 26)
        ..water(1, 23, 38, 24)
        ..forest(14, 1, 30, 4))
      .rows,
  sides: [
    player([
      library(3, 12), house(3, 14), house(4, 13),
      unit(UnitType.commander, 8, 13),
      ...block(UnitType.musketeer, 11, 6, 24, width: 2), ...block(UnitType.soldierTroop, 9, 9, 8),
      ...block(UnitType.dragoon, 10, 17, 6, width: 1), ...block(UnitType.cannon, 14, 9, 6),
      // The men of the redoubts come out now: more foot and horse for the player.
      ...block(UnitType.musketeer, 7, 6, 3, width: 1), ...block(UnitType.dragoon, 7, 16, 3, width: 1),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 10800)),
    directed('redoubts', 'Russian redoubts', [
      tower(24, 8), tower(24, 17), fortress(31, 12),
      ...block(UnitType.musketeer, 25, 6, 6, tag: 'north'), ...block(UnitType.cannon, 26, 9, 2, tag: 'north'),
      ...block(UnitType.musketeer, 25, 15, 6, tag: 'south'), ...block(UnitType.cannon, 26, 18, 2, tag: 'south'),
      ...block(UnitType.musketeer, 32, 9, 6, tag: 'great'), ...block(UnitType.cannon, 33, 14, 2, tag: 'great'),
    ]),
    directed('reserve', 'Russian reserve', [
      ...block(UnitType.musketeer, 35, 7, 15, width: 2, tag: 'reserve'), ...block(UnitType.dragoon, 37, 8, 7, width: 1, tag: 'reserve'),
      // The fresh infantry for a redoubt waits in sight between the two.
      ...block(UnitType.musketeer, 29, 11, 8, width: 2, tag: 'fresh'),
    ]),
    directed('platov', 'Platov and Uvarov', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['redoubts', 'reserve', 'platov']),
  alliances: const [Alliance(['redoubts', 'reserve', 'platov'])],
  objectives: Objectives(
    places: const [
      NamedPlace('redoubt_north', 24, 8, stages: {'fleches'}),
      NamedPlace('redoubt_south', 24, 17, stages: {'fleches'}),
      NamedPlace('great_redoubt', 31, 12, stages: {'redoubt'}),
      NamedPlace('your_camp', 4, 13, stages: {'redoubt'}),
    ],
    stages: const [
      Stage('fleches', [Goal('fleches', AllOf([Not(HeldPlace(24, 8, side: 'redoubts')), Not(HeldPlace(24, 17, side: 'redoubts'))]))]),
      // Their horse makes for the rear: the camp must not be left empty.
      Stage('redoubt', [
        Goal('redoubt', AllOf([StageAge(6), Not(HeldPlace(31, 12, side: 'redoubts'))])),
        Goal('camp', Units(min: 4, area: Area(2, 10, 6, 16)), at: Position(x: 4, y: 13)),
      ], triggers: [
        Trigger('cossacks', StageAge(0), [
          Spawn('platov', [(UnitType.rider, 19, 1), (UnitType.rider, 20, 1), (UnitType.rider, 21, 1), (UnitType.rider, 22, 1), (UnitType.rider, 23, 1), (UnitType.rider, 18, 2), (UnitType.rider, 19, 2), (UnitType.rider, 20, 2), (UnitType.rider, 21, 2), (UnitType.dragoon, 22, 2), (UnitType.dragoon, 23, 2), (UnitType.dragoon, 25, 2)], tag: 'platov'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      // A small redoubt that was taken and left empty gets fresh infantry, once.
      Trigger('freshNorth', AllOf([Not(HeldPlace(24, 8, side: 'redoubts')), Not(Units(area: Area(22, 6, 26, 10)))]), []),
      Trigger('freshSouth', AllOf([Not(Fired('freshNorth')), Not(HeldPlace(24, 17, side: 'redoubts')), Not(Units(area: Area(22, 15, 26, 19)))]), []),
      // Shot at where they wait, the fresh infantry and the reserve come on.
      Trigger('freshStruck', GroupStruck({'fresh'}), []),
      Trigger('reserveStruck', GroupStruck({'reserve'}), []),
      Trigger('counter', AnyOf([Not(HeldPlace(24, 8, side: 'redoubts')), Not(HeldPlace(24, 17, side: 'redoubts'))]), []),
    ],
    orders: [
      // Whoever comes near a redoubt or shoots at it meets its men. No leash: with one, they leave it too far behind.
      // One gap is left: a cannon four tiles to the north, out of the tower's reach, is not answered.
      garrison('redoubts', const Area(24, 6, 26, 11), groups: {'north'}, leash: 0),
      garrison('redoubts', const Area(24, 15, 26, 20), groups: {'south'}, leash: 0),
      garrison('redoubts', const Area(31, 9, 33, 15), groups: {'great'}, leash: 0),
      // Struck comes first: fresh infantry that was called to a redoubt does not stand there to be shot either.
      const Order('reserve', Assault(), groups: {'fresh'}, when: Fired('freshStruck')),
      const Order('reserve', Hold(Area(22, 6, 26, 10)), groups: {'fresh'}, when: Fired('freshNorth')),
      const Order('reserve', Hold(Area(22, 15, 26, 19)), groups: {'fresh'}, when: Fired('freshSouth')),
      const Order('reserve', Assault(), groups: {'reserve'}, when: AnyOf([Fired('counter'), Fired('reserveStruck')])),
    ],
    defeat: const [Not(HeldPlace(3, 12)), Not(Units(min: 12))],
    roundLimit: 60,
    stars: const [Goal('guard', LostAtMost(0, units: {UnitType.soldierTroop})), Goal('army', Units(min: 18))],
    locks: powderAge,
    hints: const [Hint('redoubts', InStage('fleches')), Hint('horse', InStage('redoubt'))],
  ),
);
