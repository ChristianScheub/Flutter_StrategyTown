import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import 'rotation_runner.dart';

/// The human player's rotation autopilot (wounded fighters heal in the city).
final rotationAutopilotProvider = ChangeNotifierProvider<RotationRunner>((ref) {
  final harvest = ref.read(autoHarvestProvider);
  final runner = RotationRunner(
    read: () => ref.read(gameStateProvider),
    orderOf: (id) {
      final o = harvest.orderOf(id);
      return o == null ? null : AutoOrderInfo(o.auto);
    },
    assign: (id, to) => harvest.assignTravel(id, to),
  );
  AutoHarvestSave.areaToSave['rotation'] = runner.toJson;
  return runner;
});
