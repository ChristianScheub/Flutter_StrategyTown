import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import 'settler_runner.dart';

/// The human player's settler autopilot (free settlers found cities).
final settlerAutopilotProvider = ChangeNotifierProvider<SettlerRunner>((ref) {
  final harvest = ref.read(autoHarvestProvider);
  final runner = SettlerRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
    hasOrder: (id) => harvest.orderOf(id) != null,
    destinationOf: (id) => harvest.orderOf(id)?.destination,
  );
  AutoHarvestSave.areaToSave['settlers'] = runner.toJson;
  return runner;
});
