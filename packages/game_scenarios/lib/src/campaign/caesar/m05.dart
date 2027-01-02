import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// Where the two gaps of the inner ring are, each beside a tower.
const _gaps = [(29, 11), (29, 18)];

/// The relief army by section, and everything that leaves with it when it breaks.
const _front = 'relief.front', _upper = 'relief.upper', _lower = 'relief.lower', _general = 'relief.general';

/// The men who stay round the general, wherever he goes; they are counted with the sections.
const _guard = 'relief.guard';
const _sections = {_front, _upper, _lower, _guard};

/// Walls the player may lose for the bonus star.
const _wallsForStar = 5;

/// The army breaks below this many of the 62 fighters of its sections: half of them.
const _fleesBelow = 31;

/// 5. Alesia, 52 BC: close the inner ring round the town, beat the army that comes to free it, then take the town.
///
/// The player stands between two rings: the inner one (walls with two gaps) closes the height of Alesia, the outer one
/// (walls and mountains) keeps the relief army out. The relief waits outside until the alarm, then storms section by
/// section; the town sallies into the back. When the relief has fled, Vercingetorix throws everything he has at the
/// ring town, and the German riders follow into his back.
final alesia = mission(
  id: 'caesar_05',
  title: 'Alesia',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~..............ffff..........................~',
    '~............................................~',
    '~.........................................ff.~',
    '~.........................................ff.~',
    '~.........................................ff.~',
    '~ff..................^^^^^^^^^^...........ff.~',
    '~ff...........................^..............~',
    '~ff...........................^^^^^^^^^^^....~',
    '~.......................................^....~',
    '~.......................................^....~',
    '~.......................................^....~',
    '~................ww.....................^....~',
    '~................ww.....................^....~',
    '~................ww.....................^....~',
    '~................ww.....................^....~',
    '~................ww.....................^....~',
    '~................ww.....................^....~',
    '~.......................................^....~',
    '~.......................................^....~',
    '~.......................................^....~',
    '~ff...........................^^^^^^^^^^^....~',
    '~ff...........................^..............~',
    '~ff..................^^^^^^^^^^...........ff.~',
    '~.........................................ff.~',
    '~.........................................ff.~',
    '~.........................................ff.~',
    '~............................................~',
    '~..............ffff..........................~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(20, 15, level: 4), library(20, 14),
      farm(18, 12), farm(18, 13), farm(18, 14), farm(18, 15), farm(18, 16), farm(18, 17),
      // The outer ring and its towers.
      for (var y = 6; y <= 23; y++) wall(10, y),
      for (var x = 11; x <= 20; x++) ...[wall(x, 6), wall(x, 23)],
      tower(11, 9), tower(11, 14), tower(11, 20), tower(17, 7), tower(17, 22),
      // The inner ring, open at two places.
      for (var y = 8; y <= 21; y++)
        if (y != 11 && y != 18) wall(29, y),
      tower(28, 12), tower(28, 17),
      for (var y = 10; y <= 19; y++) legion(12, y),
      for (var x = 13; x <= 17; x++) ...[legion(x, 8), legion(x, 21)],
      legion(26, 11), legion(26, 12), legion(26, 17), legion(26, 18),
      bowman(11, 11), bowman(11, 12), bowman(11, 17), bowman(11, 18), bowman(14, 7), bowman(14, 22),
      unit(UnitType.rider, 14, 13), unit(UnitType.rider, 14, 14), unit(UnitType.rider, 14, 15), unit(UnitType.rider, 14, 16),
      unit(UnitType.architect, 22, 12), unit(UnitType.architect, 22, 17),
      unit(UnitType.commander, 22, 15),
    ], techs: {...romanTechs, 'quarrying', 'masonry'}.difference({'writing', 'mathematics'}), stock: stock(wood: 900, stone: 900, iron: 500, food: 8000)),
    // The German riders wait until the alarm and fight with the player.
    directed('germans', 'German riders', [
      for (final x in const [24, 25, 26]) ...[unit(UnitType.rider, x, 1), unit(UnitType.rider, x, 2), unit(UnitType.rider, x, 3), unit(UnitType.rider, x, 4)],
    ], quietRounds: 0, otherwise: const Hold(Area(24, 1, 26, 4), leash: 2)),
    // The town has its garrison; what comes out of it has an order.
    // (near: 4, as the player's ring stands that close to the town from the start.)
    directed('alesia', 'Vercingetorix', [
      city(36, 14, level: 3), tower(33, 13), tower(33, 16),
      troop(35, 13, 'town'), troop(35, 15, 'town'), bowman(37, 13, 'town'), bowman(37, 15, 'town'), bowman(36, 12, 'town'), bowman(36, 16, 'town'),
      for (final y in const [11, 12, 17, 18]) ...[troop(31, y, 'sally'), troop(32, y, 'sally')],
      // What Vercingetorix leads out once the relief is gone: himself, foot and horse.
      unit(UnitType.commander, 38, 14, 'last'),
      for (final y in const [10, 11, 12, 17, 18]) ...[troop(37, y, 'last'), troop(38, y, 'last')],
      unit(UnitType.rider, 39, 12, 'last'), unit(UnitType.rider, 39, 16, 'last'),
    ], near: 4),
    // Each part waits until its time or until it is hit; the general stays at the back with his guard.
    // (near: 3, as its camps stand that close to the outer ring from the start.)
    directed('relief', 'The relief army', [
      unit(UnitType.commander, 1, 14, _general),
      for (var y = 12; y <= 18; y++) ...[troop(5, y, _front), troop(6, y, _front)],
      // His guard: foot round him.
      for (final (x, y) in const [(1, 12), (2, 12), (2, 13), (2, 14), (2, 15), (2, 16)]) troop(x, y, _guard),
      for (final y in const [11, 13, 16, 18]) bowman(4, y, _front),
      unit(UnitType.ram, 7, 12, _front), unit(UnitType.ram, 7, 17, _front),
      for (var x = 8; x <= 12; x++) ...[troop(x, 2, _upper), troop(x, 3, _upper)],
      for (var x = 10; x <= 12; x++) troop(x, 4, _upper),
      bowman(7, 2, _upper), bowman(7, 3, _upper),
      for (final y in const [1, 2, 3]) unit(UnitType.rider, 5, y, _upper),
      for (var x = 8; x <= 12; x++) ...[troop(x, 26, _lower), troop(x, 27, _lower)],
      for (var x = 10; x <= 12; x++) troop(x, 25, _lower),
      bowman(7, 26, _lower), bowman(7, 27, _lower),
      for (final y in const [26, 27, 28]) unit(UnitType.rider, 5, y, _lower),
    ], near: 3),
  ],
  wars: const [War([you, 'alesia']), War([you, 'relief']), War(['germans', 'alesia']), War(['germans', 'relief'])],
  alliances: const [Alliance([you, 'germans']), Alliance(['alesia', 'relief'])],
  objectives: Objectives(
    places: const [
      NamedPlace('gap_north', 29, 11, stages: {'ring'}),
      NamedPlace('gap_south', 29, 18, stages: {'ring'}),
    ],
    cityNames: const [CityName(36, 14, 'Alesia')],
    stages: [
      Stage('ring', [Goal('ring', AllOf([for (final (x, y) in _gaps) HeldPlace(x, y)]))]),
      const Stage('relief', [Goal('relief', Fired('break'))]),
      const Stage('town', [Goal('take', Not(HeldPlace(36, 14, side: 'alesia')))]),
    ],
    triggers: [
      // The army breaks: its general is beaten, or half of its fighters are gone.
      const Trigger('break', AnyOf([GroupBeaten(_general), GroupBroken(_sections, fewerThan: _fleesBelow)]), [
        Rout({..._sections, _general}),
      ]),
      // The relief does not wait for ever: the ring closed, or round 10.
      const Trigger('alarm', AnyOf([Not(InStage('ring')), RoundReached(10)]), []),
      const Trigger('wings', AnyOf([AllOf([InStage('relief'), StageAge(1)]), RoundReached(14)]), []),
      const Trigger('sally', AnyOf([AllOf([InStage('relief'), StageAge(1)]), RoundReached(16)]), []),
      // The decision: with the relief gone the town stakes everything on one last sally.
      const Trigger('lastSally', InStage('town'), []),
    ],
    orders: [
      // The general stays at the back, where his army was drawn up, and his guard with him: an order to follow the
      // front would walk him out of it.
      const Order('relief', Protect(_general), groups: {_guard}),
      const Order('relief', Assault(), groups: {_front}, when: Fired('alarm')),
      const Order('relief', Assault(), groups: {_upper, _lower}, when: Fired('wings')),
      const Order('relief', Hold(Area(4, 11, 7, 18)), groups: {_front}, id: 'frontWaits', until: AnyOf([GroupStruck({_front}), Fired('alarm')])),
      const Order('relief', Hold(Area(5, 1, 12, 4)), groups: {_upper}, id: 'upperWaits', until: AnyOf([GroupStruck({_upper}), Fired('wings')])),
      const Order('relief', Hold(Area(5, 25, 12, 28)), groups: {_lower}, id: 'lowerWaits', until: AnyOf([GroupStruck({_lower}), Fired('wings')])),
      const Order('relief', Stand(), groups: {_general}),
      const Order('alesia', Assault(), groups: {'sally'}, when: Fired('sally')),
      const Order('alesia', Assault(), when: Fired('lastSally')),
      // The men of the town come out a short way and go back.
      garrison('alesia', const Area(31, 11, 33, 18), groups: {'sally'}, leash: 1),
      garrison('alesia', const Area(37, 10, 39, 18), groups: {'last'}, leash: 2),
      garrison('alesia', const Area(33, 12, 37, 16), groups: {'town'}, leash: 2),
      const Order('germans', Assault(), when: Fired('lastSally')),
      const Order('germans', Advance(Area(12, 2, 16, 4)), when: Fired('alarm')),
    ],
    defeat: const [Not(HeldPlace(20, 15)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 90,
    stars: const [Goal('walls', LostAtMost(_wallsForStar, buildings: {BuildingType.wall})), Goal('fast', ByRound(40))],
    locks: antiquity,
    hints: const [Hint('relief', Not(InStage('town')))],
    battle: Battle(
      side: 'relief',
      army: _sections,
      general: _general,
      fleesBelow: _fleesBelow,
      breaks: 'break',
      places: {
        'ring': [for (final (x, y) in _gaps) Position(x: x, y: y)],
        'relief': const [Position(x: 10, y: 14)],
        'take': const [Position(x: 36, y: 14)],
      },
    ),
  ),
);
