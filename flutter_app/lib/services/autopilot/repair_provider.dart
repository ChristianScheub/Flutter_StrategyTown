import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_save.dart';
import 'repair_runner.dart';

/// The human player's repair autopilot.
final repairAutopilotProvider = ChangeNotifierProvider<RepairRunner>((ref) {
  final runner = RepairRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
  );
  AutoHarvestSave.areaToSave['repair'] = runner.toJson;
  return runner;
});
