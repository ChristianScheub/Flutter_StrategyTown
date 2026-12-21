import 'package:game_core/game_core.dart';
import 'package:game_core/src/scenario/start/setup_options.dart';
import 'package:test/test.dart';

void main() {
  test('only free games may disable the research victory', () {
    const off = GameSetup(researchVictory: false);
    expect(const GameSetup().toJson().containsKey('researchVictory'), isFalse);
    expect(GameSetup.fromJson(off.toJson()).researchVictory, isFalse);
    final free = SetupOptions.apply(GameState.empty(), off);
    expect(free.researchVictory, isFalse);
    final scenario = free.copyWith(scenario: const ScenarioState(id: 'test', regions: 'test'));
    expect(SetupOptions.apply(scenario, off).researchVictory, isTrue);
  });
}
