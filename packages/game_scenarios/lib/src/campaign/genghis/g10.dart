import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// The army of Jalal al-Din by section; [_guard] is the bodyguard that stays round him.
const _centre = 'khwarazm.centre', _wings = 'khwarazm.wings', _guard = 'khwarazm.guard', _general = 'khwarazm.general';
const _sections = {_centre, _wings, _guard};

/// The army breaks below this many of the 72 fighters of its sections: half of them.
const _fleesBelow = 36;

/// The charge of the centre is broken below this many of its 28.
const _chargeBroken = 14;

/// The lone tree and the rocks between which the army draws up, and the ways to them.
const _tree = Position(x: 15, y: 9), _rocks = Position(x: 15, y: 23);

/// Food of the computer sides: they never starve before the round limit.
const _food = 99999;

/// 10. The Indus, 1221: draw up between the tree and the rocks, break the charge of their centre, then come over the
/// mountain path and break the army with the river at its back.
final genghisIndus = mission(
  age: 2,
  id: 'genghis_10',
  title: 'The Indus',
  rows: (Sketch(46, 30)
        ..water(40, 1, 44, 28)
        ..mountain(10, 1, 36, 6)
        ..grass(9, 3, 36, 3)
        ..grass(12, 4, 12, 6)
        ..grass(36, 4, 36, 6)
        ..forest(_tree.x, _tree.y)
        ..stone(_rocks.x, _rocks.y)
        ..food(3, 18, 5, 21))
      .rows,
  sides: [
    player([
      city(5, 14, level: 3), library(4, 14), barracks(5, 12), farm(3, 18), farm(4, 18), farm(5, 18), farm(3, 19), farm(4, 19),
      unit(UnitType.commander, 6, 15),
      ...block(UnitType.rider, 8, 9, 20, width: 2, tag: 'horde'), ...block(UnitType.archer, 11, 11, 20, width: 2, tag: 'horde'),
      ...block(UnitType.knight, 9, 20, 11, width: 2, tag: 'horde'),
    ], techs: siegeTechs, stock: stock(wood: 600, stone: 300, iron: 300, food: 13000)),
    scripted('detachment', 'Mountain riders', SeatRole.guard, [
      ...block(UnitType.rider, 4, 2, 8, width: 4, tag: 'detachment'), ...block(UnitType.knight, 4, 4, 4, width: 4, tag: 'detachment'),
    ], const {}, _food),
    scripted('khwarazm', 'Jalal al-Din', SeatRole.guard, [
      house(38, 15),
      ...block(UnitType.knight, 28, 10, 12, width: 1, tag: _centre), ...block(UnitType.soldierTroop, 29, 9, 16, width: 1, tag: _centre),
      ...block(UnitType.archer, 33, 8, 10, width: 5, tag: _wings), ...block(UnitType.soldierTroop, 33, 10, 6, width: 3, tag: _wings),
      ...block(UnitType.archer, 33, 24, 10, width: 5, tag: _wings), ...block(UnitType.soldierTroop, 33, 22, 6, width: 3, tag: _wings),
      unit(UnitType.commander, 37, 15, _general), ...block(UnitType.knight, 35, 13, 12, width: 2, tag: _guard),
    ], const {}, _food),
    scripted('late', 'Khwarazm riders', SeatRole.assault, const [], const {}, _food),
  ],
  wars: const [
    War([you, 'khwarazm']), War([you, 'late']), War(['detachment', 'khwarazm']), War(['detachment', 'late']),
  ],
  alliances: const [Alliance([you, 'detachment']), Alliance(['khwarazm', 'late'])],
  objectives: Objectives(
    places: const [
      NamedPlace('lone_tree', 15, 9, stages: {'lineup'}),
      NamedPlace('rocks', 15, 23, stages: {'lineup'}),
      NamedPlace('mountain_path', 12, 5, stages: {'charge'}),
    ],
    stages: const [
      Stage('lineup', [
        Goal('tree', AnyOf([Units(min: 6, area: Area(13, 7, 17, 11)), Fired('break')])),
        Goal('rocks', AnyOf([Units(min: 6, area: Area(13, 21, 17, 25)), Fired('break')])),
      ]),
      Stage('charge', [Goal('charge', AnyOf([GroupBroken({_centre}, fewerThan: _chargeBroken), Fired('break')]))]),
      Stage('decide', [Goal('break', Fired('break'))], triggers: [
        // While the detachment is still under way, riders fall on the camp.
        Trigger('camp', AllOf([StageAge(0), Not(Fired('break'))]), [
          Spawn('late', [
            (UnitType.rider, 1, 25), (UnitType.rider, 2, 25), (UnitType.rider, 3, 25), (UnitType.rider, 4, 25),
            (UnitType.rider, 1, 26), (UnitType.rider, 2, 26), (UnitType.rider, 3, 26),
          ], tag: 'late'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      // The army breaks: half of his fighters are gone, or Jalal al-Din falls once the last act has begun. No ride past
      // the army ends the battle.
      Trigger('break', AnyOf([AllOf([InStage('decide'), GroupBeaten(_general)]), GroupBroken(_sections, fewerThan: _fleesBelow)]), [
        Rout({..._sections, _general, 'late'}),
      ]),
      // Kept for the star: six of yours have stood on the river bank behind the line.
      Trigger('bank', Units(min: 6, area: Area(36, 1, 39, 28)), []),
      // Their centre does not wait for ever, nor stand under arrows: the line stands, round 12, or you come near.
      Trigger('alarm', AnyOf([Not(InStage('lineup')), RoundReached(12), Units(area: Area(21, 3, 39, 27))]), []),
      // Come at them as one mass before your line stands, and their wings close on it too.
      Trigger('wings', AllOf([InStage('lineup'), Units(min: 20, area: Area(21, 3, 39, 27))]), []),
      // A rider at the foot of the path sends the detachment over the mountain; the last act does so anyway.
      Trigger('path', AnyOf([Units(area: Area(9, 7, 12, 8)), InStage('decide')]), []),
      Trigger('over', AllOf([Fired('path'), GroupIn({'detachment'}, Area(33, 3, 39, 9), min: 4)]), []),
    ],
    orders: const [
      Order('khwarazm', Assault(), groups: {_centre}, when: Fired('alarm')),
      Order('khwarazm', Assault(), groups: {_wings}, when: Fired('wings')),
      Order('khwarazm', Protect(_general), groups: {_guard}),
      Order('detachment', Assault(), when: Fired('over')),
      Order('detachment', Advance(Area(35, 4, 37, 8)), when: Fired('path')),
    ],
    defeat: const [commanderLost, Not(Units(min: 15))],
    roundLimit: 80,
    stars: const [
      Goal('bank', Fired('bank')),
      Goal('keep', Units(min: 35)),
    ],
    locks: steppeAge,
    hints: const [
      Hint('lineup', InStage('lineup')),
      Hint('charge', InStage('charge')),
    ],
    battle: Battle(
      side: 'khwarazm',
      army: _sections,
      general: _general,
      generalFrom: 'decide',
      fleesBelow: _fleesBelow,
      breaks: 'break',
      places: {
        'tree': const [_tree],
        'rocks': const [_rocks],
        'charge': const [Position(x: 28, y: 15)],
        'break': const [Position(x: 37, y: 15)],
      },
    ),
  ),
);
