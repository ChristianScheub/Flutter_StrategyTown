import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _fields = [(15, 10), (15, 14)];

/// 7. The air war, spring 1944: blind the coast, and keep your own base while their fast boats come for it.
final airWar = mission(
  id: 'ike_07',
  title: 'The Air War',
  rows: (Sketch(32, 24)
        ..water(10, 1, 13, 22)
        ..water(1, 1, 30, 2)
        ..water(1, 21, 30, 22)
        ..food(2, 8, 3, 16))
      .rows,
  sides: [
    player([
      city(5, 12, level: 3), library(4, 12), barracks(5, 10), Piece.building(BuildingType.airfield, 7, 12, level: 7),
      Piece.building(BuildingType.harbour, 9, 16), farm(2, 9), farm(2, 12), farm(2, 15),
      unit(UnitType.commander, 6, 12, 'army'),
      ...block(UnitType.fighter, 8, 6, 8, wide: 2, tag: 'air'),
      ...block(UnitType.bomber, 8, 17, 6, wide: 2, tag: 'air'),
      ...block(UnitType.mobileFlak, 8, 11, 3, wide: 1),
      ...block(UnitType.soldierTroop, 6, 17, 4, wide: 2),
      Piece.unit(UnitType.destroyer, 11, 5), Piece.unit(UnitType.destroyer, 11, 12), Piece.unit(UnitType.destroyer, 11, 18),
      Piece.unit(UnitType.warship, 12, 8), Piece.unit(UnitType.warship, 12, 15),
    ], techs: ww2Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 9000)),
    // Fighters and flak stay by their fields.
    directed('coast', 'Coast fighters', [
      for (final (x, y) in _fields) ...[
        Piece.building(BuildingType.airfield, x, y),
        Piece.building(BuildingType.flakTower, x + 2, y, level: 6),
        ...block(UnitType.fighter, x, y - 1, 1, tag: 'coast$y'), ...block(UnitType.fighter, x, y + 1, 1, tag: 'coast$y'),
        ...block(UnitType.fighter, x + 1, y < 12 ? y - 1 : y + 1, 2, wide: 2, tag: 'coast$y'),
        // The flak stays by its field.
        ...block(UnitType.mobileFlak, x + 1, y, 1, tag: 'flak$y'), ...block(UnitType.mobileFlak, x + 4, y < 12 ? y - 1 : y, 2, wide: 1, tag: 'flak$y'),
      ],
    ], techs: ww2Techs, otherwise: const Stand(), near: 3),
    // The battery never moves.
    directed('battery', 'Coastal battery', [
      ...block(UnitType.howitzer, 17, 11, 6, wide: 2, tag: 'battery'),
      for (final (x, y) in const [(15, 12), (16, 12), (19, 11), (19, 12)]) Piece.unit(UnitType.machineGunTeam, x, y),
    ], techs: ww2Techs, otherwise: const Stand(), near: 3),
    // The boats attack as soon as they are there.
    directed('boats', 'Fast boats', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['coast', 'battery', 'boats']),
  objectives: Objectives(
    places: const [
      NamedPlace('airfield_north', 15, 10, stages: {'fields'}),
      NamedPlace('airfield_south', 15, 14, stages: {'fields'}),
      NamedPlace('coast_battery', 17, 12, stages: {'battery'}),
      NamedPlace('your_harbour', 9, 16, stages: {'fields', 'battery'}),
      NamedPlace('your_airfield', 7, 12, stages: {'fields', 'battery'}),
    ],
    stages: [
      Stage('fields', [Goal('fields', AllOf([for (final (x, y) in _fields) Not(HeldPlace(x, y, side: 'coast'))]))]),
      const Stage('battery', [Goal('battery', GroupBeaten('battery'))]),
    ],
    triggers: [
      Trigger('raid', AnyOf([for (final (x, y) in _fields) Not(HeldPlace(x, y, side: 'coast'))]), [
        // From both ends of the strait, a turn's sail and more from the harbour.
        Spawn('boats', [
          ...wave(UnitType.warship, 10, 1, 4), ...wave(UnitType.submarine, 11, 2, 2),
          ...wave(UnitType.warship, 10, 22, 4), ...wave(UnitType.submarine, 11, 21, 2),
        ], tag: 'raid'),
      ], warning: 2),
    ],
    orders: [
      const Order('boats', Advance(Area(10, 14, 11, 18))),
      const Order('coast', Assault(), groups: {'coast10'}, when: GroupStruck({'coast10'})),
      const Order('coast', Assault(), groups: {'coast14'}, when: GroupStruck({'coast14'})),
      // The crews go up to whoever comes to their field, never off it.
      garrison('coast', const Area(15, 9, 19, 11), groups: {'flak10'}, leash: 0),
      garrison('coast', const Area(15, 13, 19, 15), groups: {'flak14'}, leash: 0),
    ],
    defeat: const [Not(HeldPlace(9, 16)), Not(HeldPlace(7, 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 70,
    stars: const [
      Goal('air', LostAtMost(8, units: [UnitType.fighter, UnitType.bomber])),
      Goal('harbour', LostAtMost(2, units: [UnitType.warship, UnitType.destroyer])),
    ],
    locks: ww2Locks,
    hints: const [Hint('fighters', InStage('fields'))],
  ),
);
