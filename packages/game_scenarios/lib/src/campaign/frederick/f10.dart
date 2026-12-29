import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// The Austrian army by section, and the general with the guard that stays round him.
const _left = 'austria.left', _centre = 'austria.centre', _right = 'austria.right', _horse = 'austria.horse';
const _guard = 'austria.guard', _general = 'austria.general', _reserve = 'austria.reserve';
const _sections = {_left, _centre, _right, _horse, _guard};

/// The army breaks below this many of the 66 fighters of its sections: half of them.
const _fleesBelow = 33;

/// The general's fall alone breaks it only once it is shaken: no ride past the army ends the battle.
const _shaken = 45;

/// The villages the battle is named by.
const _nippern = Position(x: 36, y: 5), _leuthen = Position(x: 36, y: 17), _sagschuetz = Position(x: 36, y: 29);

/// 10. Leuthen, 1757: show the army at one end of their line, march it behind the hills to the other.
final frederickLeuthen = mission(
  age: 3,
  id: 'frederick_10',
  title: 'Leuthen',
  rows: (Sketch(46, 34)
        ..mountain(24, 9, 25, 14)
        ..mountain(24, 19, 25, 25)
        ..food(3, 24, 5, 26))
      .rows,
  sides: [
    player([
      city(6, 17, level: 3), library(5, 17), barracks(6, 15), farm(3, 24), farm(4, 24), farm(5, 24), farm(3, 25), farm(4, 25),
      unit(UnitType.commander, 10, 17, 'army'),
      ...block(UnitType.musketeer, 14, 11, 26, width: 2, tag: 'army'), ...block(UnitType.dragoon, 17, 12, 10, tag: 'army'),
      ...block(UnitType.rider, 18, 8, 4, tag: 'army'), ...block(UnitType.cannon, 12, 14, 5, tag: 'army'),
    ], techs: powderTechs, stock: stock(wood: 600, stone: 300, iron: 300, food: 10300)),
    directed('zieten', 'Zieten', [
      ...block(UnitType.dragoon, 18, 28, 5, width: 5, tag: 'zieten'), ...block(UnitType.rider, 18, 29, 4, width: 4, tag: 'zieten'),
    ]),
    directed('driesen', 'Driesen', [...block(UnitType.dragoon, 18, 3, 5, width: 5, tag: 'driesen')]),
    directed('austria', 'Austrians', [
      house(_nippern.x, _nippern.y), house(_leuthen.x, _leuthen.y), house(_sagschuetz.x, _sagschuetz.y),
      ...block(UnitType.musketeer, 33, 25, 12, width: 3, tag: _left), ...block(UnitType.cannon, 34, 31, 3, width: 3, tag: _left),
      ...block(UnitType.musketeer, 33, 13, 14, width: 2, tag: _centre), ...block(UnitType.cannon, 35, 15, 3, tag: _centre),
      ...block(UnitType.musketeer, 33, 3, 10, width: 2, tag: _right), ...block(UnitType.dragoon, 35, 3, 6, width: 2, tag: _right),
      ...block(UnitType.dragoon, 41, 6, 10, width: 2, tag: _horse),
      unit(UnitType.commander, 42, 17, _general), ...block(UnitType.musketeer, 41, 16, 8, width: 1, tag: _guard),
    ]),
  ],
  wars: const [War([you, 'austria']), War(['zieten', 'austria']), War(['driesen', 'austria'])],
  alliances: const [Alliance([you, 'zieten', 'driesen'])],
  objectives: Objectives(
    places: const [
      NamedPlace('before_nippern', 29, 5, stages: {'feint'}),
      NamedPlace('at_sagschuetz', 29, 29, stages: {'march'}),
      NamedPlace('leuthen', 36, 17, stages: {'village'}),
    ],
    stages: const [
      Stage('feint', [Goal('feint', AnyOf([GroupIn({'army'}, Area(27, 1, 31, 10), min: 6), Fired('break')]))]),
      Stage('march', [Goal('march', AnyOf([GroupIn({'army'}, Area(27, 25, 31, 32), min: 20), Fired('break')]))]),
      Stage('village', [Goal('village', AllOf([Fired('break'), Not(HeldPlace(36, 17, side: 'austria'))]))]),
    ],
    triggers: [
      Trigger('leftStruck', GroupStruck({_left}), []),
      Trigger('centreStruck', GroupStruck({_centre}), []),
      Trigger('rightStruck', GroupStruck({_right}), []),
      Trigger('horseStruck', GroupStruck({_horse}), []),
      // The general's fall counts once the last act has begun and the army is shaken.
      Trigger('break', AnyOf([
        AllOf([InStage('village'), GroupBeaten(_general), GroupBroken(_sections, fewerThan: _shaken)]), GroupBroken(_sections, fewerThan: _fleesBelow),
      ]), [
        Rout({..._sections, _general, _reserve}),
      ]),
      // Head-on, without the march behind the hills: their whole line falls on you.
      // In front of the hills is head-on too: behind them means west of them.
      Trigger('headOn', AllOf([Not(InStage('village')), GroupIn({'army'}, Area(26, 11, 40, 24), min: 6)]), []),
      // Who comes head-on meets their reserve as well.
      Trigger('reserve', Fired('headOn'), [
        Spawn('austria', [
          for (var i = 0; i < 24; i++) (UnitType.dragoon, 43 + i ~/ 12, 11 + i % 12),
        ], tag: _reserve),
      ], warning: 2),
      Trigger('strike', AnyOf([InStage('village'), RoundReached(30), Fired('headOn')]), []),
    ],
    orders: [
      const Order('austria', Protect(_general), groups: {_guard}),
      const Order('austria', Assault(), groups: {_left, _centre, _right, _reserve}, when: Fired('headOn')),
      const Order('austria', Assault(), groups: {_horse}, when: Fired('strike')),
      const Order('austria', Advance(Area(33, 15, 36, 20)), groups: {_right, _centre}, when: Fired('strike')),
      const Order('austria', Advance(Area(29, 3, 32, 9)), groups: {_right}, when: InStage('march')),
      const Order('zieten', Assault(), when: AnyOf([InStage('village'), AllOf([Fired('strike'), Not(Fired('headOn'))])])),
      const Order('driesen', Assault(), when: AllOf([Fired('strike'), Not(Fired('headOn'))])),
      const Order('austria', Hold(Area(33, 25, 35, 31)), groups: {_left}, id: 'leftStays', until: Fired('leftStruck')),
      const Order('austria', Hold(Area(33, 13, 35, 20)), groups: {_centre}, id: 'centreStays', until: Fired('centreStruck')),
      const Order('austria', Hold(Area(33, 3, 36, 8)), groups: {_right}, id: 'rightStays', until: Fired('rightStruck')),
      const Order('austria', Hold(Area(41, 6, 42, 11)), groups: {_horse}, id: 'horseStays', until: Fired('horseStruck')),
    ],
    defeat: const [commanderLost, Not(Units(min: 14))],
    roundLimit: 60,
    stars: const [Goal('army', Units(min: 27)), Goal('fast', ByRound(34))],
    locks: powderAge,
    hints: const [Hint('feint', InStage('feint')), Hint('march', InStage('march'))],
    battle: Battle(
      side: 'austria',
      army: _sections,
      general: _general,
      generalFrom: 'village',
      generalBelow: _shaken,
      fleesBelow: _fleesBelow,
      breaks: 'break',
      places: {
        'feint': const [_nippern],
        'march': const [_sagschuetz],
        'village': const [_leuthen],
      },
    ),
  ),
);
