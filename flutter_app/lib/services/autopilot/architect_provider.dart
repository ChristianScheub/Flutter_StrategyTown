import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import '../blueprint/blueprint_runner.dart';
import 'architect_runner.dart';
import 'research_provider.dart';

/// The human player's architect autopilot (settings and build plans).
final ChangeNotifierProvider<ArchitectRunner> architectAutopilotProvider = ChangeNotifierProvider<ArchitectRunner>((ref) {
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
  runner.reserved = (id) => ref.read(blueprintProvider).has(id);
  runner.reservedSites = (me) => ref.read(blueprintProvider).reservedSites(me);
  AutoHarvestSave.areaToSave['architects'] = runner.toJson;
  return runner;
});
