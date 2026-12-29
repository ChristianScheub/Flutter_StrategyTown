import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Marengo, 1800: give ground until Desaix arrives, then turn.
final napoleonMarengo = mission(
  age: 3,
  id: 'napoleon_04',
  title: 'Marengo',
  rows: (Sketch(44, 22)
        ..forest(12, 1, 30, 4)
        ..forest(12, 17, 30, 20)
        ..food(3, 13, 5, 15))
      .rows,
  sides: [
    player([
      city(5, 10, level: 2), library(4, 10), barracks(5, 8), farm(3, 13), farm(4, 13), farm(5, 13),
      unit(UnitType.commander, 7, 11, 'army'),
      ...block(UnitType.musketeer, 25, 6, 18, width: 2, tag: 'army'), ...block(UnitType.dragoon, 23, 8, 4, tag: 'army'),
      ...block(UnitType.cannon, 23, 12, 4, tag: 'army'),
      unit(UnitType.cannon, 17, 10, 'army'), unit(UnitType.cannon, 17, 11, 'army'),
    ], techs: powderTechs, stock: stock(wood: 300, stone: 100, iron: 100, food: 5200)),
    directed('desaix', 'Desaix', const [], quietRounds: 0, otherwise: const Assault()),
    directed('austria', 'Austrians', [
      ...block(UnitType.musketeer, 35, 5, 22, width: 2, tag: 'austrians'), ...block(UnitType.dragoon, 38, 8, 7, width: 1, tag: 'austrians'),
      ...block(UnitType.cannon, 39, 8, 4, width: 1, tag: 'austrians'),
    ], quietRounds: 0, otherwise: const Assault()),
    directed('flank', 'Flank column', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'austria']), War([you, 'flank']), War(['desaix', 'austria']), War(['desaix', 'flank'])],
  alliances: const [Alliance([you, 'desaix']), Alliance(['austria', 'flank'])],
  objectives: Objectives(
    places: const [
      NamedPlace('woods_end', 12, 10, stages: {'back'}),
    ],
    stages: const [
      Stage('back', [Goal('back', GroupIn({'army'}, Area(10, 1, 17, 20), min: 10))]),
      Stage('turn', [Goal('turn', GroupBroken({'austrians'}, fewerThan: 18))]),
    ],
    triggers: const [
      Trigger('flank', AllOf([InStage('turn'), ByRound(5)]), [
        Spawn('flank', [(UnitType.musketeer, 31, 19), (UnitType.musketeer, 32, 19), (UnitType.musketeer, 33, 19), (UnitType.musketeer, 34, 19), (UnitType.musketeer, 30, 20), (UnitType.musketeer, 31, 20), (UnitType.musketeer, 32, 20), (UnitType.dragoon, 33, 20), (UnitType.dragoon, 34, 20), (UnitType.dragoon, 35, 20), (UnitType.dragoon, 36, 20)], tag: 'flank'),
      ], warning: 2),
      // He comes when the army has fallen back, and by round 10 in any case.
      Trigger('desaix', AnyOf([InStage('turn'), RoundReached(10)]), [
        Spawn('desaix', [(UnitType.musketeer, 10, 19), (UnitType.musketeer, 11, 19), (UnitType.musketeer, 12, 19), (UnitType.musketeer, 13, 19), (UnitType.musketeer, 14, 19), (UnitType.musketeer, 15, 19), (UnitType.musketeer, 11, 20), (UnitType.musketeer, 12, 20), (UnitType.musketeer, 13, 20), (UnitType.musketeer, 14, 20), (UnitType.musketeer, 15, 20)], tag: 'desaix'),
        Spawn('you', [(UnitType.dragoon, 1, 20), (UnitType.dragoon, 2, 20), (UnitType.dragoon, 3, 20), (UnitType.dragoon, 4, 20), (UnitType.dragoon, 5, 20), (UnitType.dragoon, 6, 20), (UnitType.dragoon, 7, 20), (UnitType.dragoon, 8, 20)], tag: 'army'),
      ], warning: 2),
      // He leads one charge and falls: once his men have been in it and half of them are gone.
      Trigger('falls', GroupBroken({'desaix'}, fewerThan: 6), [Rout({'desaix'})]),
    ],
    // Whoever throws the army away before it has fallen back has nothing left to turn with.
    defeat: const [
      Not(HeldPlace(5, 10)), commanderLost,
      // Only once the horse that joins the army is there: a notice still open must not decide it.
      AllOf([InStage('back'), Fired('desaix'), GroupBroken({'army'}, fewerThan: 10)]),
    ],
    roundLimit: 45,
    stars: const [Goal('line', Units(min: 7)), Goal('fast', ByRound(28))],
    locks: powderAge,
    hints: const [Hint('back', InStage('back'))],
  ),
);
