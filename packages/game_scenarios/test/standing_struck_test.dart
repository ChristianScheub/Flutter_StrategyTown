import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/struck.dart';

/// Troops that wait for their cue do not let themselves be shot from afar.
void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  ridesWhenStruck('frederick_06', 'reserve', 'reserveStruck');
  ridesWhenStruck('napoleon_03', 'charge2', 'struck2');
  ridesWhenStruck('napoleon_03', 'charge3', 'struck3');
  ridesWhenStruck('napoleon_05', 'russian', 'guardStruck');
  ridesWhenStruck('napoleon_07', 'fresh', 'freshStruck');
}
