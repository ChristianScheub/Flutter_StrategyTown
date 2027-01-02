import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// The army of Porus by section: what is counted, and what leaves with him when it breaks.
const _front = 'porus.front', _elephants = 'porus.elephants', _wings = 'porus.wings', _general = 'porus.king';
const _guard = 'porus.guard';
const _sections = {_front, _elephants, _wings, _guard};

/// The army breaks below this many of the 60 fighters of its sections: half of them.
const _fleesBelow = 30;

/// The far bank beyond the upper ford.
const _bank = Area(22, 1, 26, 9);

/// The Hydaspes, 326 BC: cross upriver, break the elephants, beat the king until he yields.
final alexanderHydaspes = mission(
  id: 'alexander_10',
  title: 'The Hydaspes',
  rows: (Sketch(46, 30)
        // The river, with one ford far upriver.
        ..water(18, 1, 20, 2)
        ..water(18, 7, 20, 28)
        // The king's tents behind his fortress, open only towards it.
        ..mountain(41, 10, 44, 10)
        ..mountain(41, 18, 44, 18)
        ..mountain(41, 11, 41, 12)
        ..mountain(41, 16, 41, 17)
        ..food(2, 13, 3, 17)
        ..forest(12, 1, 16, 2)
        ..forest(24, 1, 27, 2))
      .rows,
  sides: [
    player([
      city(6, 16, level: 3), library(5, 16), farm(2, 14), farm(2, 15), farm(2, 16),
      unit(UnitType.commander, 11, 6),
      ...block(UnitType.pikeman, 14, 4, 9), ...block(UnitType.pikeman, 15, 4, 9),
      ...block(UnitType.rider, 12, 3, 8), ...block(UnitType.rider, 13, 3, 8), ...block(UnitType.archer, 11, 9, 6),
    ], techs: macedonTechs, stock: stock(wood: 700, stone: 300, iron: 300, food: 12000)),
    // Craterus waits in the camp until the battle has turned.
    directed('craterus', 'Craterus', [...block(UnitType.pikeman, 14, 18, 12, width: 2), ...block(UnitType.soldierTroop, 12, 18, 6), ...block(UnitType.rider, 11, 18, 4)], quietRounds: 0, otherwise: const Stand()),
    // Porus moves only once men stand on his bank, or once he is hit; the guard stays near the king behind the fortress.
    directed('porus', 'King Porus', [
      fortress(40, 14),
      // The king stays behind his fortress; his guard holds the way in.
      unit(UnitType.commander, 44, 14, _general),
      ...block(UnitType.soldierTroop, 41, 13, 3, tag: _guard), ...block(UnitType.soldierTroop, 42, 13, 3, tag: _guard),
      ...block(UnitType.warElephant, 27, 8, 10, tag: _elephants),
      ...block(UnitType.soldierTroop, 29, 6, 14, tag: _front), ...block(UnitType.soldierTroop, 30, 6, 14, tag: _front),
      ...block(UnitType.archer, 31, 9, 8, tag: _wings), ...block(UnitType.rider, 32, 8, 8, tag: _wings),
    ]),
  ],
  wars: const [War([you, 'porus']), War(['craterus', 'porus'])],
  alliances: const [Alliance([you, 'craterus'])],
  objectives: Objectives(
    places: const [
      NamedPlace('upper_ford', 23, 5, stages: {'cross'}),
    ],
    stages: [
      Stage('cross', [Goal('cross', Units(min: 12, area: _bank))]),
      Stage('elephants', [Goal('elephants', AnyOf([GroupBroken({_elephants}, fewerThan: 3), Fired('break')]))]),
      Stage('surrender', [Goal('surrender', Fired('break'))]),
    ],
    triggers: [
      // The army breaks: its king is beaten, or half of its fighters are gone.
      Trigger('break', AnyOf([GroupBeaten(_general), GroupBroken(_sections, fewerThan: _fleesBelow)]), [
        Rout({..._sections, _general}),
      ]),
      // Porus moves only once men stand on his bank.
      Trigger('landed', Units(min: 4, area: _bank), []),
      // Pushing on past the bank into his lines while his elephants stand: it costs a star, nothing else.
      Trigger('forward', AllOf([Not(GroupBroken({_elephants}, fewerThan: 3)), Units(min: 4, area: Area(27, 1, 44, 28))]), []),
    ],
    orders: [
      Order('porus', Assault(), groups: {_elephants}, when: Fired('landed')),
      Order('porus', Assault(), groups: {_front, _wings}, when: InStage('surrender')),
      Order('porus', Assault(), groups: {_wings}, when: Fired('landed')),
      Order('craterus', Assault(), when: InStage('surrender')),
      // The king does not walk out; his guard does.
      Order('porus', Stand(), groups: {_general}),
      garrison('porus', const Area(40, 13, 42, 15), groups: {_guard}, leash: 2),
      Order('porus', Hold(Area(27, 8, 27, 17)), groups: {_elephants}, id: 'elephantsWait',
          until: AnyOf([GroupStruck({_elephants}), Fired('landed')])),
      Order('porus', Hold(Area(29, 6, 30, 19)), groups: {_front}, id: 'frontWaits', until: AnyOf([GroupStruck({_front}), Fired('landed')])),
      Order('porus', Hold(Area(31, 8, 32, 16)), groups: {_wings}, id: 'wingsWait', until: AnyOf([GroupStruck({_wings}), Fired('landed')])),
    ],
    defeat: [Not(HeldPlace(6, 16)), commanderLost, Not(Units(min: 10))],
    roundLimit: 90,
    stars: [Goal('riders', LostAtMost(8, units: {UnitType.rider})), Goal('ford', Not(Fired('forward')))],
    locks: antiquity,
    hints: [Hint('bows', InStage('elephants'))],
    battle: Battle(
      side: 'porus',
      army: _sections,
      general: _general,
      fleesBelow: _fleesBelow,
      breaks: 'break',
      places: {
        'cross': [Position(x: 19, y: 4)],
        'elephants': [Position(x: 27, y: 12)],
        'surrender': [Position(x: 40, y: 14)],
      },
    ),
  ),
);
