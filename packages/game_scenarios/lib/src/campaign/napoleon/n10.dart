import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Where the Prussians break in, round the houses before Plancenoit, and the ground at the inn on the road to France.
const _plancenoit = Area(16, 22, 24, 28), _inn = Area(1, 13, 6, 19);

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
    ], techs: powderTechs, stock: stock(wood: 600, stone: 300, iron: 300, food: 10000)),
    scripted('ney', 'Centre corps', SeatRole.guard, [...block(UnitType.musketeer, 24, 17, 8, width: 2, tag: 'ney'), ...block(UnitType.dragoon, 26, 17, 4, tag: 'ney')], const {}, hostFood),
    scripted('guard', 'Imperial Guard', SeatRole.guard, [...block(UnitType.musketeer, 18, 16, 8, width: 2, tag: 'guard')], const {}, hostFood),
    scripted('oldguard', 'Old Guard', SeatRole.guard, [...block(UnitType.musketeer, 8, 16, 4, width: 2)], const {}, hostFood),
    scripted('wellington', "Wellington's army", SeatRole.guard, [
      house(36, 15), fortress(28, 6), house(33, 17),
      ...block(UnitType.musketeer, 29, 4, 10, width: 2, tag: 'hougoumont'),
      ...block(UnitType.musketeer, 37, 6, 14, width: 1, tag: 'ridge'), ...block(UnitType.musketeer, 38, 6, 14, width: 1, tag: 'ridge'),
      ...block(UnitType.cannon, 36, 8, 6, tag: 'ridge'), ...block(UnitType.dragoon, 41, 10, 6, tag: 'ridge'),
    ], const {}, hostFood),
    scripted('prussians', 'Prussians', SeatRole.assault, const [], const {}, hostFood),
  ],
  wars: const [
    War([you, 'wellington']), War([you, 'prussians']), War(['ney', 'wellington']), War(['ney', 'prussians']),
    War(['guard', 'wellington']), War(['guard', 'prussians']), War(['oldguard', 'wellington']), War(['oldguard', 'prussians']),
  ],
  alliances: const [Alliance([you, 'ney', 'guard', 'oldguard']), Alliance(['wellington', 'prussians'])],
  objectives: Objectives(
    stages: const [
      Stage('farms', [Goal('farms', GroupIn({'army'}, Area(24, 2, 32, 10), min: 8))]),
      Stage('centre', [Goal('centre', AllOf([Not(HeldPlace(33, 17, side: 'wellington')), GroupBroken({'bulow'}, fewerThan: 6)]))], triggers: [
        Trigger('bulow', AnyOf([StageAge(2), RoundReached(12)]), [
          Spawn('prussians', [
            (UnitType.musketeer, 24, 30), (UnitType.musketeer, 25, 30), (UnitType.musketeer, 26, 30), (UnitType.musketeer, 27, 30),
            (UnitType.musketeer, 28, 30), (UnitType.musketeer, 29, 30), (UnitType.musketeer, 30, 30), (UnitType.musketeer, 31, 30),
            (UnitType.musketeer, 32, 30), (UnitType.musketeer, 33, 30), (UnitType.dragoon, 34, 30), (UnitType.dragoon, 35, 30),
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
    ],
    orders: const [
      Order('ney', Advance(Area(31, 16, 34, 19)), when: InStage('centre')),
      Order('guard', Advance(Area(35, 12, 37, 16)), when: InStage('home')),
      Order('wellington', Assault(), groups: {'ridge'}, when: InStage('home')),
      Order('prussians', Advance(_plancenoit), when: Not(InStage('home'))),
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
      // Only while the ride still counts: until the second wave is there.
      Hint('grouchy', AllOf([AnyOf([InStage('centre'), InStage('home')]), Not(Fired('secondCalled')), Not(Fired('secondSmall'))]),
          at: Position(x: 45, y: 17), done: Fired('grouchy')),
    ],
    battle: Battle(
      side: 'wellington',
      army: {'hougoumont', 'ridge'},
      places: {'farms': [Position(x: 28, y: 6)], 'centre': [Position(x: 33, y: 17)], 'home': [Position(x: 3, y: 16)]},
    ),
  ),
);
