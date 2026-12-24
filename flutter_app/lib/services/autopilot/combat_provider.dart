import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import 'combat_runner.dart';
import 'rotation_provider.dart';

final combatAutopilotProvider = ChangeNotifierProvider<CombatRunner>((ref) {
  final runner = CombatRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
    // (a unit waiting at a rally point is the player's, as one with an order)
    hasOrder: (id) => ref.read(autoHarvestProvider).orderOf(id) != null || ref.read(autoHarvestProvider).isWaitingAtRally(id),
    rotating: () {
      final rotation = ref.read(rotationAutopilotProvider);
      return rotation.settings.enabled
          ? {...rotation.sent.keys, ...rotation.released}
          : <String>{};
    },
  );
  AutoHarvestSave.areaToSave['combat'] = runner.toJson;
  return runner;
});
