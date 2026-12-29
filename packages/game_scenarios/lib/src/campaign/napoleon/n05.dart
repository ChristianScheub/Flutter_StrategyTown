import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// The enemy by section, and the general with the guard that stays round him.
const _columns = 'allies.columns', _centre = 'allies.centre', _guard = 'allies.guard', _general = 'allies.general';
const _sections = {_columns, _centre, _guard};

/// The army breaks below this many of the 46 fighters of its sections: half of them.
const _fleesBelow = 23;

const _heights = Area(20, 8, 27, 18);

/// Where the right wing stands, and from how many units on it no longer looks weak.
const _rightWing = Area(17, 20, 27, 25);
const _tooStrong = 16;

/// 5. Austerlitz, 1805: give up the Pratzen heights, let them come down on your right, and take the heights back.
final napoleonAusterlitz = mission(
  age: 3,
  id: 'napoleon_05',
  title: 'Austerlitz',
  rows: (Sketch(46, 30)
        ..water(16, 1, 16, 28)
        ..grass(16, 8, 16, 10)
        ..grass(16, 16, 16, 18)
        ..grass(16, 24, 16, 25)
        ..water(24, 26, 36, 28)
        ..food(3, 6, 5, 7))
      .rows,
  sides: [
    player([
      library(4, 13), house(4, 15),
      unit(UnitType.commander, 10, 13, 'army'),
      ...block(UnitType.musketeer, 21, 9, 14, width: 2, tag: 'centre'), ...block(UnitType.cannon, 20, 11, 4, tag: 'centre'),
      ...block(UnitType.dragoon, 20, 16, 2, width: 2, tag: 'centre'),
      ...block(UnitType.musketeer, 19, 22, 10, width: 5, tag: 'wing'), ...block(UnitType.dragoon, 12, 20, 6, width: 2, tag: 'army'),
      unit(UnitType.musketeer, 15, 15, 'centre'), unit(UnitType.musketeer, 14, 15, 'centre'), unit(UnitType.musketeer, 25, 18, 'centre'), unit(UnitType.musketeer, 26, 17, 'centre'),
      unit(UnitType.musketeer, 27, 16, 'centre'), unit(UnitType.musketeer, 26, 18, 'centre'), unit(UnitType.cannon, 27, 17, 'centre'), unit(UnitType.dragoon, 28, 16, 'centre'),
      unit(UnitType.dragoon, 28, 15, 'centre'),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 8700)),
    directed('davout', 'Davout', const []),
    directed('allies', 'Russians and Austrians', [
      ...block(UnitType.musketeer, 34, 14, 18, width: 3, tag: _columns), ...block(UnitType.dragoon, 37, 14, 4, width: 1, tag: _columns),
      ...block(UnitType.cannon, 38, 14, 2, width: 1, tag: _columns),
      ...block(UnitType.musketeer, 34, 6, 12, width: 2, tag: _centre), ...block(UnitType.cannon, 36, 6, 2, width: 1, tag: _centre),
      unit(UnitType.commander, 42, 10, _general), ...block(UnitType.musketeer, 41, 8, 8, width: 1, tag: _guard),
    ]),
    // Behind their lines from the start; it marches in the last act.
    directed('russian', 'Russian Guard', [
      ...block(UnitType.dragoon, 18, 1, 8, width: 4, tag: 'russian'), ...block(UnitType.musketeer, 22, 1, 6, width: 3, tag: 'russian'),
    ]),
  ],
  wars: const [War([you, 'allies']), War([you, 'russian']), War(['davout', 'allies']), War(['davout', 'russian'])],
  alliances: const [Alliance([you, 'davout']), Alliance(['allies', 'russian'])],
  objectives: Objectives(
    places: const [
      NamedPlace('behind_stream', 12, 13, stages: {'leave'}),
      NamedPlace('pratzen', 23, 13, stages: {'leave', 'heights'}),
    ],
    stages: [
      const Stage('leave', [Goal('leave', AnyOf([AllOf([GroupIn({'centre'}, Area(1, 1, 15, 28), min: 12), Not(Units(area: _heights, min: 4))]), Fired('break')]))]),
      const Stage('heights', [Goal('heights', AnyOf([Units(area: _heights, min: 10), Fired('break')]))]),
      const Stage('army', [Goal('army', Fired('break'))]),
    ],
    triggers: const [
      // The general's fall counts once the heights are yours again: no ride past the army ends the battle.
      Trigger('break', AnyOf([AllOf([InStage('army'), GroupBeaten(_general)]), GroupBroken(_sections, fewerThan: _fleesBelow)]), [
        Rout({..._sections, _general, 'russian'}),
      ]),
      // The bait: they come down once your centre has left the heights and your right wing looks weak. Whoever never
      // leaves the heights is attacked there.
      Trigger('down', AnyOf([
        AllOf([Not(InStage('leave')), Not(GroupIn({'wing', 'centre', 'army'}, _rightWing, min: _tooStrong))]),
        AllOf([InStage('leave'), RoundReached(8)]),
      ]), []),
      Trigger('uphill', AllOf([InStage('leave'), RoundReached(6)]), [
        Spawn('russian', [
          (UnitType.dragoon, 8, 1), (UnitType.dragoon, 9, 1), (UnitType.dragoon, 10, 1), (UnitType.dragoon, 11, 1),
          (UnitType.dragoon, 8, 2), (UnitType.dragoon, 9, 2), (UnitType.dragoon, 10, 2), (UnitType.dragoon, 11, 2),
          (UnitType.musketeer, 12, 1), (UnitType.musketeer, 13, 1), (UnitType.musketeer, 14, 1), (UnitType.musketeer, 15, 1),
          (UnitType.musketeer, 12, 2), (UnitType.musketeer, 13, 2), (UnitType.musketeer, 14, 2), (UnitType.musketeer, 15, 2),
        ], tag: 'uphill'),
      ], warning: 2),
      // Shot at before the last act, the Guard does not stand and take it.
      Trigger('guardStruck', GroupStruck({'russian'}), []),
      // Nor do the others wait to be shot down.
      Trigger('columnsStruck', GroupStruck({_columns}), []),
      Trigger('centreStruck', GroupStruck({_centre}), []),
      Trigger('headquartersStruck', GroupStruck({_guard, _general}), []),
      Trigger('davout', GroupBroken({'wing'}, fewerThan: 6), [
        Spawn('davout', [
          (UnitType.musketeer, 17, 26), (UnitType.musketeer, 18, 26), (UnitType.musketeer, 19, 26), (UnitType.musketeer, 20, 26),
          (UnitType.musketeer, 17, 27), (UnitType.musketeer, 18, 27), (UnitType.musketeer, 19, 27), (UnitType.musketeer, 20, 27),
          (UnitType.musketeer, 21, 26), (UnitType.musketeer, 21, 27), (UnitType.musketeer, 22, 26), (UnitType.musketeer, 22, 27),
          (UnitType.dragoon, 17, 28), (UnitType.dragoon, 18, 28), (UnitType.dragoon, 19, 28), (UnitType.dragoon, 20, 28),
        ], tag: 'davout'),
      ], warning: 2),
    ],
    orders: const [
      Order('allies', Assault(), groups: {_guard}, when: AllOf([Fired('headquartersStruck'), Units(area: Area(35, 3, 45, 17))])),
      Order('allies', Protect(_general), groups: {_guard}),
      Order('russian', Assault(), groups: {'russian'}, when: AnyOf([InStage('army'), Fired('guardStruck')])),
      Order('russian', Assault(), groups: {'uphill'}),
      Order('allies', Assault(), groups: {_columns}, when: AnyOf([Fired('down'), Fired('columnsStruck')])),
      Order('allies', Assault(), groups: {_centre}, when: Fired('centreStruck')),
      Order('allies', Advance(_heights), groups: {_centre}, when: Fired('down')),
    ],
    defeat: const [AllOf([GroupBeaten('wing'), Not(InStage('army'))]), commanderLost],
    roundLimit: 60,
    stars: const [Goal('fast', ByRound(33)), Goal('keepArmy', Units(min: 9))],
    locks: powderAge,
    hints: const [Hint('leave', InStage('leave')), Hint('bait', Not(Fired('down'))), Hint('heights', InStage('heights'))],
    battle: Battle(
      side: 'allies',
      army: _sections,
      general: _general,
      generalFrom: 'army',
      fleesBelow: _fleesBelow,
      breaks: 'break',
      places: {
        'leave': const [Position(x: 12, y: 13)],
        'heights': const [Position(x: 23, y: 13)],
        'army': const [Position(x: 42, y: 10)],
      },
    ),
  ),
);
