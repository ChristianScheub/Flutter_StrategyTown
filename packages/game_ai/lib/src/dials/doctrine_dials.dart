import 'package:game_core/ai_support.dart';

import 'strategy_knobs.dart';

export 'package:game_core/ai_support.dart' show Doctrine;

/// The dials behind the doctrine names.
extension DoctrineDials on Doctrine {
  StrategyKnobs get knobs => switch (this) {
        Doctrine.balanced => StrategyKnobs.neutral,
        Doctrine.rusher => StrategyKnobs.rusher,
        Doctrine.turtle => StrategyKnobs.turtle,
        Doctrine.boomer => StrategyKnobs.boomer,
        Doctrine.skyAndSea => StrategyKnobs.skyAndSea,
        Doctrine.raider => StrategyKnobs.raider,
      };
}
