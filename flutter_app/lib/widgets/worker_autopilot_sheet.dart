// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/worker_autopilot.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';

/// The autopilot of the workers: for each worker type whether a worker
/// without an order harvests by itself, builds the next free site, or waits
/// for the player. A window in the HUD style, opened from the autopilot hub.
class WorkerAutopilotSheet extends ConsumerWidget {
  const WorkerAutopilotSheet({super.key});

  /// Shows the window over the game.
  static Future<void> show(BuildContext context) => HudWindow.show(context, const WorkerAutopilotSheet());

  static const _rows = {
    UnitType.farmer: ('Farmers', '🌾', 'farm'),
    UnitType.lumberjack: ('Lumberjacks', '🪵', 'lumber camp'),
    UnitType.miner: ('Miners', '⛏️', 'mine'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(autoHarvestProvider);
    final state = ref.watch(gameStateProvider);
    final pilot = runner.autopilot;
    final me = state.currentPlayerId;
    int count(UnitType t) => state.units.where((u) => u.ownerID == me && u.type == t).length;
    int taken(UnitType t) =>
        state.units.where((u) => u.ownerID == me && u.type == t && runner.isHandsOff(u.id)).length;
    return HudWindow(
      title: 'Workers',
      icon: Icons.engineering_outlined,
      child: ListView(
        key: const ValueKey('workerAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          const Text(
            'Workers without an order take their type\'s autopilot: the ones you have now and every one you train later.',
            style: TextStyle(color: HudStyle.muted),
          ),
          const SizedBox(height: 12),
          for (final type in WorkerAutopilot.types)
            HudCard(
              accent: pilot.modeOf(type) == WorkerMode.off ? HudStyle.muted : HudStyle.good,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_rows[type]!.$2}  ${_rows[type]!.$1}  ·  ${count(type)}',
                    style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final mode in WorkerMode.values)
                    HudPill(
                      key: ValueKey('workerMode-${type.name}-${mode.name}'),
                      label: mode.label,
                      selected: pilot.modeOf(type) == mode,
                      onTap: () => runner.setAutopilot(pilot.withMode(type, mode)),
                    ),
                ]),
                const SizedBox(height: 6),
                Text(pilot.modeOf(type) == WorkerMode.build ? 'Builds a ${_rows[type]!.$3}: ${pilot.modeOf(type).help}' : pilot.modeOf(type).help, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                if (taken(type) > 0) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: Text('Taken over by you: ${taken(type)}',
                          style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                    ),
                    TextButton(
                      key: ValueKey('giveBack-${type.name}'),
                      onPressed: () => runner.giveBack(type),
                      child: const Text('Give back'),
                    ),
                  ]),
                ],
              ]),
            ),
          const SizedBox(height: 4),
          const Text('How it works',
              style: TextStyle(color: HudStyle.gold, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text(
            '• Harvest: the workers spread over the fields. A field takes only as many workers as its stock '
            'feeds in a round.\n'
            '• Build: the worker walks to the nearest free site and builds there; the worker becomes the building. '
            'If it cannot be paid for yet, the worker waits at the site and builds when it can. There is no limit.\n'
            '• Miners take stone only; iron has no autopilot.\n'
            '• A worker you move or give an order by hand is left alone until you give it back. Select a worker to '
            'change only that one.\n'
            '• It only acts for you, on your turn. What it did is in the round report. It is saved with the game '
            'and off in a new game.',
            style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
