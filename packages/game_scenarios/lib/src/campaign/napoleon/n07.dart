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
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 9400)),
    scripted('redoubts', 'Russian redoubts', SeatRole.guard, [
      tower(24, 8), tower(24, 17), fortress(31, 12),
      ...block(UnitType.musketeer, 25, 6, 6), ...block(UnitType.cannon, 26, 9, 2),
      ...block(UnitType.musketeer, 25, 15, 6), ...block(UnitType.cannon, 26, 18, 2),
      ...block(UnitType.musketeer, 32, 9, 6), ...block(UnitType.cannon, 33, 14, 2),
    ], const {}, hostFood),
    scripted('reserve', 'Russian reserve', SeatRole.guard, [
      ...block(UnitType.musketeer, 35, 7, 15, width: 2, tag: 'reserve'), ...block(UnitType.dragoon, 37, 8, 7, width: 1, tag: 'reserve'),
      // The fresh infantry for a redoubt waits in sight between the two.
      ...block(UnitType.musketeer, 29, 11, 8, width: 2, tag: 'fresh'),
    ], const {}, hostFood),
    scripted('platov', 'Platov and Uvarov', SeatRole.assault, const [], const {}, hostFood),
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
    orders: const [
      // Struck comes first: fresh infantry that was called to a redoubt does not stand there to be shot either.
      Order('reserve', Assault(), groups: {'fresh'}, when: Fired('freshStruck')),
      Order('reserve', Hold(Area(22, 6, 26, 10)), groups: {'fresh'}, when: Fired('freshNorth')),
      Order('reserve', Hold(Area(22, 15, 26, 19)), groups: {'fresh'}, when: Fired('freshSouth')),
      Order('reserve', Assault(), groups: {'reserve'}, when: AnyOf([Fired('counter'), Fired('reserveStruck')])),
    ],
    defeat: const [Not(HeldPlace(3, 12)), Not(Units(min: 12))],
    roundLimit: 60,
    stars: const [Goal('guard', LostAtMost(0, units: {UnitType.soldierTroop})), Goal('army', Units(min: 18))],
    locks: powderAge,
    hints: const [Hint('redoubts', InStage('fleches')), Hint('horse', InStage('redoubt'))],
  ),
);
