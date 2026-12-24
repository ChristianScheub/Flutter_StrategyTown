import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import 'hub_provider.dart';
import 'hub_settings.dart';
import 'settler_runner.dart';

/// The human player's settler autopilot (free settlers found cities).
final ChangeNotifierProvider<SettlerRunner> settlerAutopilotProvider = ChangeNotifierProvider<SettlerRunner>((ref) {
  final harvest = ref.read(autoHarvestProvider);
  final runner = SettlerRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
    hasOrder: (id) => harvest.orderOf(id) != null,
    destinationOf: (id) => harvest.orderOf(id)?.destination,
    computerPlays: () => ref.read(autopilotHubProvider).settings.mode == ControlMode.full,
  );
  AutoHarvestSave.areaToSave['settlers'] = runner.toJson;
  return runner;
});
