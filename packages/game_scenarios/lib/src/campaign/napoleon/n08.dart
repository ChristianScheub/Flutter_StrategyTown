import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// The Berezina, 1812: get the carts over while the far bank fills.
final napoleonBerezina = mission(
  age: 3,
  id: 'napoleon_08',
  title: 'The Berezina',
  rows: (Sketch(40, 24)
        ..water(19, 1, 21, 22)
        ..grass(19, 6, 21, 7)
        ..grass(19, 16, 21, 17)
        ..forest(30, 1, 37, 4))
      .rows,
  sides: [
    player([
      library(11, 11), house(11, 13),
      unit(UnitType.commander, 14, 11),
      ...block(UnitType.farmer, 13, 10, 8, width: 1, tag: 'carts'),
      ...block(UnitType.musketeer, 15, 4, 10), ...block(UnitType.musketeer, 8, 6, 10),
      ...block(UnitType.dragoon, 16, 14, 6), ...block(UnitType.cannon, 17, 8, 4),
      unit(UnitType.musketeer, 12, 1), unit(UnitType.musketeer, 11, 2), unit(UnitType.musketeer, 11, 1), unit(UnitType.musketeer, 10, 2),
      unit(UnitType.musketeer, 10, 1),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 5400)),
    directed('wittgenstein', 'Wittgenstein', [
      ...block(UnitType.musketeer, 2, 6, 12, width: 2), ...block(UnitType.rider, 1, 12, 8, width: 2),
    ], quietRounds: 0, otherwise: const Assault()),
    directed('chichagov', 'Chichagov', [
      ...block(UnitType.musketeer, 33, 6, 10, tag: 'far'), ...block(UnitType.dragoon, 35, 8, 4, tag: 'far'),
      ...block(UnitType.cannon, 27, 10, 3), unit(UnitType.cannon, 25, 4, 'more'), unit(UnitType.cannon, 25, 19, 'more'),
    ], otherwise: const Stand()),
    directed('cossacks', 'Cossacks', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['wittgenstein', 'chichagov', 'cossacks']),
  alliances: const [Alliance(['wittgenstein', 'chichagov', 'cossacks'])],
  objectives: Objectives(
    places: const [
      NamedPlace('past_river', 28, 7, stages: {'carts'}),
    ],
    named: {'carts'},
    stages: const [
      Stage('carts', [Goal('carts', GroupIn({'carts'}, Area(26, 1, 38, 22), min: 5))]),
    ],
    triggers: const [
      // The far bank also wakes when it is fired on.
      Trigger('wakes', AnyOf([GroupIn({'carts'}, Area(22, 1, 38, 22)), GroupStruck({'far'})]), []),
      // They do not wait for the carts to cross: they come down on the near bank early.
      Trigger('cossacks', AnyOf([RoundReached(3), GroupIn({'carts'}, Area(19, 1, 38, 22))]), [
        Spawn('cossacks', [
          (UnitType.rider, 1, 20), (UnitType.rider, 2, 20), (UnitType.rider, 3, 20), (UnitType.rider, 1, 21), (UnitType.rider, 2, 21),
          (UnitType.rider, 3, 21), (UnitType.rider, 1, 22), (UnitType.rider, 2, 22), (UnitType.rider, 3, 22), (UnitType.rider, 4, 22),
        ], tag: 'cossacks'),
      ], warning: 2),
    ],
    orders: const [
      Order('chichagov', Assault(), groups: {'far'}, when: Fired('wakes')),
    ],
    defeat: const [GroupBroken({'carts'}, fewerThan: 5), commanderLost],
    roundLimit: 45,
    stars: const [Goal('moreCarts', GroupLeft({'carts'}, min: 8)), Goal('army', Units(min: 10))],
    locks: powderAge,
    hints: const [
      Hint('cossacks', AllOf([RoundReached(3), Not(RoundReached(8))])),
      Hint('clear', Not(RoundReached(3))),
    ],
  ),
);
