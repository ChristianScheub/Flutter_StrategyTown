// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/autopilot/repair_provider.dart';
import '../services/autopilot/repair_settings.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';

/// The window of the repair autopilot: which buildings repair themselves.
class RepairAutopilotSheet extends ConsumerWidget {
  const RepairAutopilotSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const RepairAutopilotSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(repairAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final s = runner.settings;
    final (on, all) = runner.counts(state, state.currentPlayerId);
    return HudWindow(
      title: 'Repairs',
      icon: Icons.build_circle_outlined,
      child: ListView(
        key: const ValueKey('repairAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: s.enabled ? HudStyle.good : HudStyle.muted,
            child: SwitchListTile(
              key: const ValueKey('repairOn'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Repair autopilot', style: TextStyle(color: HudStyle.text)),
              subtitle: Text(
                  s.enabled
                      ? '$on of $all buildings in scope repair themselves.'
                      : 'Sets the self-repair of your buildings for you, also for every one you build later.',
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              value: s.enabled,
              onChanged: (v) => runner.update(s.copyWith(enabled: v)),
            ),
          ),
          if (!s.enabled)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Switched off – your settings are kept.', style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          Opacity(
            opacity: s.enabled ? 1 : 0.5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.only(top: 8, bottom: 6),
                child: Text('Which buildings', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
              ),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final sc in RepairScope.values)
                  HudPill(
                    key: ValueKey('repairScope-${sc.name}'),
                    label: sc.label,
                    selected: s.scope == sc,
                    onTap: () => runner.update(s.copyWith(scope: sc)),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(s.scope.help, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(height: 8),
          const HudHelp(
            text: '• It uses the self-repair that every building has: a damaged building gets a tenth of its health back '
                'at the end of each round, for half its cost, if you can pay.\n'
                '• The autopilot only switches that on for you, for every building in the chosen group, and for new ones as '
                'soon as they stand. It pays nothing itself and keeps no reserve.\n'
                '• Switching the autopilot off leaves the buildings as they are; you can still switch a building by hand.\n'
                '• A building you switched off by hand is switched on again at the next turn start while the autopilot is on.',
          ),
        ],
      ),
    );
  }
}
