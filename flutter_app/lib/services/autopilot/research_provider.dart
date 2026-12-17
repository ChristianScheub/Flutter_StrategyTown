import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_save.dart';
import 'research_runner.dart';
import 'research_settings.dart';

/// The human player's research autopilot and the runner that carries it out.
final researchAutopilotProvider = ChangeNotifierProvider<ResearchRunner>((ref) {
  final runner = ResearchRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
  );
  AutoHarvestSave.areaToSave['research'] = () => runner.settings == ResearchSettings.off ? null : runner.settings.toJson();
  return runner;
});
