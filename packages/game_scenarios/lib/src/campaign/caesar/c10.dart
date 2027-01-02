import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// The Pompeian army with everything that leaves with it when it breaks, and the place of its general.
const _army = {'line', 'guard'}, _general = 'general';

/// Half of the 86 fighters of the army.
const _fleesBelow = 43;

/// Munda, 45 BC: cross the stream, break the line on the plateau, take the camp.
final caesarMunda = mission(
  id: 'caesar_10',
  title: 'Munda',
  rows: (Sketch(46, 30)
        ..water(15, 1, 16, 8)
        ..water(15, 11, 16, 18)
        ..water(15, 21, 16, 28)
        ..mountain(22, 1, 23, 6)
        ..mountain(22, 12, 23, 14)
        ..mountain(22, 23, 23, 28)
        // The general's tents behind the camp, open only towards it.
        ..mountain(41, 11, 44, 11)
        ..mountain(41, 19, 44, 19)
        ..mountain(41, 12, 41, 13)
        ..mountain(41, 17, 41, 18)
        ..food(2, 12, 4, 14)
        ..forest(34, 24, 38, 27))
      .rows,
  sides: [
    player([
      city(6, 15, level: 3), library(5, 15), farm(2, 12), farm(2, 13), farm(2, 14),
      unit(UnitType.commander, 8, 14),
      ...block(UnitType.legionary, 10, 6, 14), ...block(UnitType.legionary, 11, 6, 14), ...block(UnitType.legionary, 12, 6, 14),
      ...block(UnitType.archer, 9, 7, 8), ...block(UnitType.rider, 8, 18, 4, width: 2), ...block(UnitType.rider, 8, 20, 4, width: 2),
    ], techs: {...romanTechs, 'ironworking', 'drill'}, stock: stock(wood: 700, stone: 400, iron: 400, food: 14500)),
    // Free but for their orders; the camp and the general have their guard.
    directed('pompeians', 'Gnaeus Pompey', [
      ...block(UnitType.legionary, 27, 7, 16, width: 1, tag: 'line'), ...block(UnitType.legionary, 28, 7, 16, width: 1, tag: 'line'),
      ...block(UnitType.legionary, 29, 7, 16, width: 1, tag: 'line'), ...block(UnitType.soldierTroop, 30, 10, 10, tag: 'line'),
      ...block(UnitType.archer, 31, 10, 8, tag: 'line'), ...block(UnitType.rider, 32, 12, 6, tag: 'line'),
      // Auxiliaries at both ends of the line.
      ...block(UnitType.soldierTroop, 30, 7, 3, tag: 'line'), ...block(UnitType.soldierTroop, 30, 20, 3, tag: 'line'),
      // Gnaeus stays behind his camp; his guard holds the way in.
      unit(UnitType.commander, 44, 15, _general),
      ...block(UnitType.soldierTroop, 41, 14, 3, tag: 'guard'), ...block(UnitType.soldierTroop, 42, 14, 3, tag: 'guard'), unit(UnitType.archer, 43, 14, 'guard'), unit(UnitType.archer, 43, 16, 'guard'),
      fortress(40, 15), wall(38, 13), wall(38, 14), wall(38, 16), wall(38, 17),
      library(44, 26),
    ], techs: {...romanTechs, 'ironworking', 'drill'}),
    // Bogud keeps to the place his order names.
    directed('bogud', 'King Bogud', [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'pompeians']), War(['bogud', 'pompeians'])],
  alliances: const [Alliance([you, 'bogud'])],
  objectives: Objectives(
    places: const [
      NamedPlace('across_stream', 18, 10, stages: {'stream'}),
      NamedPlace('heights', 27, 15, stages: {'line'}),
      NamedPlace('pompeian_camp', 40, 15, stages: {'camp'}),
    ],
    stages: const [
      Stage('stream', [Goal('stream', AnyOf([Units(min: 10, area: Area(17, 1, 25, 28)), Fired('break')]))]),
      Stage('line', [Goal('line', AnyOf([GroupBroken({'line'}, fewerThan: 60), Fired('break')]))]),
      Stage('camp', [Goal('camp', Not(HeldPlace(40, 15, side: 'pompeians')))]),
    ],
    triggers: const [
      Trigger('bogud', AnyOf([RoundReached(8), Units(min: 6, area: Area(24, 1, 33, 28))]), [
        Spawn('bogud', [(UnitType.rider, 44, 22), (UnitType.rider, 44, 23), (UnitType.rider, 44, 24), (UnitType.rider, 44, 25),
          (UnitType.rider, 43, 22), (UnitType.rider, 43, 23), (UnitType.rider, 43, 24), (UnitType.rider, 43, 25)], tag: 'bogud'),
      ], warning: 2),
      Trigger('rush', AllOf([Not(RoundReached(10)), Units(min: 6, area: Area(26, 1, 33, 28))]), []),
      // Nobody sits in the camp unchallenged.
      Trigger('camp', Units(min: 4, area: Area(40, 8, 44, 22)), []),
      // The army breaks: its general is beaten, or half of its fighters are gone.
      Trigger('break', AnyOf([GroupBeaten(_general), GroupBroken(_army, fewerThan: _fleesBelow)]), [
        Rout({..._army, _general}),
      ]),
    ],
    orders: [
      const Order('pompeians', Assault(), groups: {'line'}, when: AnyOf([Fired('rush'), Fired('camp')])),
      // Men go back to the camp when Bogud strikes it.
      // Bogud raids the rear and stays there: the camp is the player's to take.
      const Order('bogud', Hold(Area(34, 20, 38, 24))),
      // Gnaeus does not walk out; his guard does.
      const Order('pompeians', Stand(), groups: {_general}),
      garrison('pompeians', const Area(40, 14, 43, 16), groups: {'guard'}),
      // (room enough for those who fall back: crowded into the camp itself they were cut down there)
      const Order('pompeians', Hold(Area(30, 10, 40, 20), leash: 3), groups: {'line'}, when: AllOf([Fired('bogud'), Not(InStage('camp'))])),
    ],
    defeat: const [commanderLost, Not(Units(min: 15))],
    roundLimit: 90,
    stars: const [Goal('legions', LostAtMost(8, units: {UnitType.legionary})), Goal('fast', ByRound(40))],
    locks: antiquity,
    hints: const [Hint('bogud', Not(Fired('bogud')))],
    battle: Battle(
      side: 'pompeians',
      army: _army,
      general: _general,
      fleesBelow: _fleesBelow,
      breaks: 'break',
      places: {
        'stream': const [Position(x: 16, y: 9), Position(x: 16, y: 20)],
        'line': const [Position(x: 27, y: 15)],
        'camp': const [Position(x: 40, y: 15)],
      },
    ),
  ),
);
