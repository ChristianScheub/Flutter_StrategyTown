/// Training opponents with dials that never change: the Adaptive AI with a
/// fixed temper instead of a network. They make games go other ways than the
/// play styles do.
library;

import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';

const Map<String, StrategyKnobs> fixedOpponents = {
  // Attacks early and often, asks nobody for peace: it wins fast or falls fast.
  'berserker': StrategyKnobs(
      aggression: 1,
      caution: -1,
      armySize: 1,
      martialResearch: 1,
      expansion: -0.2,
      pacts: -1,
      alliances: -1,
      eagerness: 1),
  // Sits tight and defends: the learner has to crack it.
  'bunker': StrategyKnobs(
      aggression: -1, caution: 1, armySize: 0.5, expansion: -0.5, pacts: 1, eagerness: -1),
  // Settles first and arms big, starts wars late.
  'tycoon': StrategyKnobs(
      aggression: -0.6, caution: 0.3, expansion: 1, armySize: 1, eagerness: -0.5),
};
