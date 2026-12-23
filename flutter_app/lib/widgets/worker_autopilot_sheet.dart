// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/worker_autopilot.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';
import '../l10n/engine_texts.dart';

/// The autopilot of the workers: for each worker type whether a worker
/// without an order harvests by itself, builds the next free site, or waits
/// for the player. A window in the HUD style, opened from the autopilot hub.
class WorkerAutopilotSheet extends ConsumerWidget {
  const WorkerAutopilotSheet({super.key});

  /// Shows the window over the game.
  static Future<void> show(BuildContext context) => HudWindow.show(context, const WorkerAutopilotSheet());

  static const _icons = {
    UnitType.farmer: '🌾',
    UnitType.lumberjack: '🪵',
    UnitType.miner: '⛏️',
  };

  static String _name(BuildContext context, UnitType type) => switch (type) {
        UnitType.farmer => context.t('workerAutopilot:farmers'),
        UnitType.lumberjack => context.t('workerAutopilot:lumberjacks'),
        UnitType.miner => context.t('workerAutopilot:miners'),
        _ => type.nameIn(context, count: 2),
      };

  static String _builds(BuildContext context, UnitType type, String help) => switch (type) {
        UnitType.farmer => context.t('workerAutopilot:buildsFarm', args: {'help': help}),
        UnitType.lumberjack => context.t('workerAutopilot:buildsLumberCamp', args: {'help': help}),
        UnitType.miner => context.t('workerAutopilot:buildsMine', args: {'help': help}),
        _ => help,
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
      title: context.t('workerAutopilot:title'),
      icon: Icons.engineering_outlined,
      child: ListView(
        key: const ValueKey('workerAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          Text(
            context.t('workerAutopilot:intro'),
            style: const TextStyle(color: HudStyle.muted),
          ),
          const SizedBox(height: 12),
          for (final type in WorkerAutopilot.types)
            HudCard(
              accent: pilot.modeOf(type) == WorkerMode.off ? HudStyle.muted : HudStyle.good,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_icons[type]!}  ${_name(context, type)}  ·  ${count(type)}',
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
                Text(pilot.modeOf(type) == WorkerMode.build ? _builds(context, type, pilot.modeOf(type).help) : pilot.modeOf(type).help, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                if (taken(type) > 0) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: Text(context.t('workerAutopilot:takenOver', args: {'count': taken(type)}),
                          style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                    ),
                    TextButton(
                      key: ValueKey('giveBack-${type.name}'),
                      onPressed: () => runner.giveBack(type),
                      child: Text(context.t('workerAutopilot:giveBack')),
                    ),
                  ]),
                ],
              ]),
            ),
HudHelp(text: context.t('workerAutopilot:help')),
        ],
      ),
    );
  }
}
