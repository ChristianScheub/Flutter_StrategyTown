import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import 'architect_runner.dart';
import 'research_provider.dart';

/// The human player's architect autopilot (settings and build plans).
final architectAutopilotProvider = ChangeNotifierProvider<ArchitectRunner>((ref) {
  final harvest = ref.read(autoHarvestProvider);
  final runner = ArchitectRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
    hasOrder: harvest.hasOrder,
    isHandsOff: harvest.isHandsOff,
    assign: harvest.assignBuild,
    endRally: harvest.endRally,
    buildMore: () => ref.read(researchAutopilotProvider).settings.buildMore,
  );
  AutoHarvestSave.areaToSave['architects'] = runner.toJson;
  return runner;
});
