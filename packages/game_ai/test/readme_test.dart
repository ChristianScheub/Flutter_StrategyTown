import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// The code of "How to use it" in the README, run as it stands there.
void main() {
  test('the example of the README runs', () {
    // README
    CentralAi.install();
    final container = ProviderContainer();
    container.read(initGameForGuiServiceProvider).initSinglePlayerGame();
    final notifier = container.read(gameStateProvider.notifier);
    notifier.setAiSetting(const AiSetting(AiDifficulty.hardRules, style: 'turtle'));
    container.read(gameControllerProvider).endTurn();
    // README
    addTearDown(container.dispose);
    expect(container.read(gameStateProvider).turn, greaterThan(1));
    expect(notifier.centralPlayers.ruleAgents, isNotEmpty);
  });

  test('the README shows the code that is run above', () {
    final run = File('test/readme_test.dart').readAsStringSync().split('    // README\n')[1];
    final shown = File('README.md').readAsStringSync().split('```dart\n')[1].split('```').first;
    expect(shown, run.split('\n').map((line) => line.replaceFirst('    ', '')).join('\n'));
  });
}
