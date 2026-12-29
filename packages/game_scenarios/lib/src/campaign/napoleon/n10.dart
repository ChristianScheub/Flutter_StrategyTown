import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// The ground at the inn on the road to France.
const _inn = Area(1, 13, 6, 19);

/// The ground at the mill, from where a rider reaches Grouchy.
const _mill = Area(43, 15, 46, 19);

/// 10. Waterloo, 1815: it cannot be won. Attack, hold your flank, and bring the Emperor and the army away.
final napoleonWaterloo = mission(
  age: 3,
  id: 'napoleon_10',
  title: 'Waterloo',
  rows: (Sketch(48, 32)
        ..forest(30, 1, 36, 3)
        ..food(3, 24, 5, 26))
      .rows,
  sides: [
    player([
      city(14, 25, level: 3), library(13, 25), barracks(14, 27), farm(3, 24), farm(4, 24), farm(5, 24), farm(3, 25),
      house(3, 16), house(3, 17), Piece.building(BuildingType.mill, 45, 17),
      unit(UnitType.commander, 14, 16, 'emperor'),
      ...block(UnitType.musketeer, 20, 6, 10, width: 2, tag: 'army'), ...block(UnitType.musketeer, 20, 13, 10, width: 2, tag: 'army'),
      ...block(UnitType.musketeer, 18, 22, 8, width: 2, tag: 'army'), ...block(UnitType.dragoon, 17, 12, 10, tag: 'army'),
      ...block(UnitType.cannon, 22, 12, 8, tag: 'army'), ...block(UnitType.rider, 16, 5, 4, tag: 'army'),
      unit(UnitType.musketeer, 28, 13, 'army'), unit(UnitType.musketeer, 11, 12, 'army'), unit(UnitType.musketeer, 12, 11, 'army'), unit(UnitType.musketeer, 11, 11, 'army'),
      unit(UnitType.musketeer, 12, 10, 'army'), unit(UnitType.musketeer, 10, 11, 'army'), unit(UnitType.musketeer, 11, 10, 'army'), unit(UnitType.musketeer, 19, 1, 'army'),
      unit(UnitType.musketeer, 10, 10, 'army'), unit(UnitType.musketeer, 11, 9, 'army'), unit(UnitType.musketeer, 10, 9, 'army'), unit(UnitType.dragoon, 9, 10, 'army'),
      unit(UnitType.dragoon, 18, 1, 'army'), unit(UnitType.dragoon, 9, 9, 'army'), unit(UnitType.dragoon, 8, 10, 'army'), unit(UnitType.cannon, 10, 8, 'army'),
      unit(UnitType.cannon, 7, 11, 'army'), unit(UnitType.cannon, 12, 22, 'army'), unit(UnitType.rider, 6, 12, 'army'), unit(UnitType.rider, 5, 13, 'army'),
    ], techs: powderTechs, stock: stock(wood: 600, stone: 300, iron: 300, food: 10000)),
    directed('ney', 'Centre corps', [...block(UnitType.musketeer, 24, 17, 8, width: 2, tag: 'ney'), ...block(UnitType.dragoon, 26, 17, 4, tag: 'ney')]),
    directed('guard', 'Imperial Guard', [...block(UnitType.musketeer, 18, 16, 8, width: 2, tag: 'guard')]),
    directed('oldguard', 'Old Guard', [...block(UnitType.musketeer, 8, 16, 4, width: 2)]),
    directed('wellington', "Wellington's army", [
      house(36, 15), fortress(28, 6), house(33, 17),
      ...block(UnitType.musketeer, 29, 4, 10, width: 2, tag: 'hougoumont'),
      ...block(UnitType.musketeer, 37, 6, 14, width: 1, tag: 'ridge'), ...block(UnitType.musketeer, 38, 6, 14, width: 1, tag: 'ridge'),
      ...block(UnitType.cannon, 36, 8, 6, tag: 'ridge'), ...block(UnitType.dragoon, 41, 10, 6, tag: 'ridge'),
      // The farm of La Haye Sainte is held.
      ...block(UnitType.musketeer, 33, 15, 4, width: 2, tag: 'lahaye'), ...block(UnitType.musketeer, 32, 17, 2, width: 1, tag: 'lahaye'),
      ...block(UnitType.cannon, 34, 17, 2, width: 1, tag: 'lahaye'),
    ]),
    directed('prussians', 'Prussians', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [
    War([you, 'wellington']), War([you, 'prussians']), War(['ney', 'wellington']), War(['ney', 'prussians']),
    War(['guard', 'wellington']), War(['guard', 'prussians']), War(['oldguard', 'wellington']), War(['oldguard', 'prussians']),
  ],
  alliances: const [Alliance([you, 'ney', 'guard', 'oldguard']), Alliance(['wellington', 'prussians'])],
  objectives: Objectives(
    places: const [
      NamedPlace('hougoumont', 28, 6, stages: {'farms'}),
      NamedPlace('lahaye', 33, 17, stages: {'centre'}),
      NamedPlace('inn', 3, 16, stages: {'home'}),
      NamedPlace('mill', 45, 17, stages: {'home'}),
    ],
    cityNames: const [CityName(14, 25, 'Plancenoit')],
    stages: const [
      Stage('farms', [Goal('farms', AllOf([GroupBroken({'hougoumont'}, fewerThan: 4), GroupIn({'army'}, Area(24, 2, 32, 10), min: 8)]))]),
      Stage('centre', [
        Goal('centre', AllOf([
          Not(HeldPlace(33, 17, side: 'wellington')), GroupBroken({'lahaye'}, fewerThan: 3), GroupBroken({'bulow'}, fewerThan: 6),
        ])),
      ], triggers: [
        Trigger('bulow', AnyOf([StageAge(2), RoundReached(12)]), [
          Spawn('prussians', [
            // The horse leads: only they can take the town.
            (UnitType.dragoon, 22, 30), (UnitType.dragoon, 23, 30),
            (UnitType.musketeer, 24, 30), (UnitType.musketeer, 25, 30), (UnitType.musketeer, 26, 30), (UnitType.musketeer, 27, 30),
            (UnitType.musketeer, 28, 30), (UnitType.musketeer, 29, 30), (UnitType.musketeer, 30, 30), (UnitType.musketeer, 31, 30),
            (UnitType.musketeer, 32, 30), (UnitType.musketeer, 33, 30),
            (UnitType.cannon, 36, 30), (UnitType.cannon, 37, 30),
          ], tag: 'bulow'),
        ], warning: 2),
      ]),
      Stage('home', [// The road is not home before the second wave is there. Whoever stands at the inn counts, recruits too.
        Goal('home', AllOf([StageAge(7), GroupIn({'emperor'}, _inn), Units(area: _inn, min: 17)]))], triggers: [
        // The Guard goes up and is thrown back; then the line breaks and part of the army flees.
        Trigger('thrown', StageAge(2), [Rout({'guard'})]),
        Trigger('flees', StageAge(3), [Rout({'ney'})]),
        // With a rider at the mill Grouchy holds back part of them.
        // Set the moment the whole second wave is called: from then on the ride no longer counts.
        Trigger('secondCalled', AllOf([StageAge(4), Not(Fired('grouchy'))]), []),
        Trigger('second', AllOf([StageAge(4), Not(Fired('grouchy'))]), [
          Spawn('prussians', [
            (UnitType.musketeer, 40, 29), (UnitType.musketeer, 41, 29), (UnitType.musketeer, 42, 29), (UnitType.musketeer, 43, 29),
            (UnitType.musketeer, 40, 30), (UnitType.musketeer, 41, 30), (UnitType.musketeer, 42, 30), (UnitType.musketeer, 43, 30),
            (UnitType.dragoon, 44, 29), (UnitType.dragoon, 44, 30), (UnitType.cannon, 45, 29), (UnitType.cannon, 45, 30),
          ], tag: 'blucher'),
        ], warning: 2),
        Trigger('secondSmall', AllOf([StageAge(4), Fired('grouchy'), Not(Fired('secondCalled'))]), [
          Spawn('prussians', [
            (UnitType.musketeer, 40, 29), (UnitType.musketeer, 41, 29), (UnitType.musketeer, 40, 30), (UnitType.musketeer, 41, 30),
            (UnitType.dragoon, 44, 29), (UnitType.cannon, 45, 29),
          ], tag: 'blucher'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      Trigger('grouchy', Units(types: {UnitType.rider}, area: _mill), []),
      // No body of Wellington's army lets itself be shot from afar.
      Trigger('hougoumontStruck', GroupStruck({'hougoumont'}), []),
      Trigger('lahayeStruck', GroupStruck({'lahaye'}), []),
      Trigger('ridgeStruck', GroupStruck({'ridge'}), []),
    ],
    orders: [
      const Order('ney', Advance(Area(31, 16, 34, 19)), when: InStage('centre')),
      const Order('guard', Advance(Area(35, 12, 37, 16)), when: InStage('home')),
      const Order('wellington', Assault(), groups: {'ridge'}, when: InStage('home')),
      ...sally('wellington', 'hougoumont', 'hougoumontStruck', post: const Area(29, 4, 30, 8), near: const Area(23, 1, 35, 13), fromStart: true),
      ...sally('wellington', 'lahaye', 'lahayeStruck', post: const Area(32, 15, 34, 18), near: const Area(27, 10, 39, 23), fromStart: true),
      ...sally('wellington', 'ridge', 'ridgeStruck', post: const Area(36, 6, 42, 19), near: const Area(35, 2, 46, 23), fromStart: true),
      // For the town itself, not for the houses before it.
      const Order('prussians', Advance(Area(14, 25, 14, 25)), when: Not(InStage('home'))),
    ],
    defeat: const [
      Not(Units(types: {UnitType.commander})),
      AllOf([Not(HeldPlace(14, 25)), Not(InStage('home'))]),
      Not(Units(min: 17)),
    ],
    roundLimit: 60,
    stars: const [Goal('saved', Units(min: 26)), Goal('flank', HeldPlace(14, 25))],
    locks: powderAge,
    hints: const [
      Hint('home', InStage('home')),
      Hint('answer', InStage('farms')),
      // Only while the ride still counts: until the second wave is there.
      Hint('grouchy', AllOf([AnyOf([InStage('centre'), InStage('home')]), Not(Fired('secondCalled')), Not(Fired('secondSmall'))]),
          at: Position(x: 45, y: 17), done: Fired('grouchy')),
    ],
    battle: Battle(
      side: 'wellington',
      army: {'hougoumont', 'ridge', 'lahaye'},
      places: {'farms': [Position(x: 28, y: 6)], 'centre': [Position(x: 33, y: 17)], 'home': [Position(x: 3, y: 16)]},
    ),
  ),
);
