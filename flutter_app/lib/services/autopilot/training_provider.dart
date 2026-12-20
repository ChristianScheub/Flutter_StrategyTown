import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_save.dart';
import 'training_runner.dart';

/// The human player's training queues and the runner that carries them out.
final trainingAutopilotProvider = ChangeNotifierProvider<TrainingRunner>((ref) {
  final runner = TrainingRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
  );
  AutoHarvestSave.areaToSave['training'] = runner.toJson;
  return runner;
});
