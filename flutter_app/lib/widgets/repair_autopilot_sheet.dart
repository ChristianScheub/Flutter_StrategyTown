// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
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
      title: context.t('repairAutopilotSheet:title'),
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
              title: Text(context.t('repairAutopilotSheet:autopilot'), style: const TextStyle(color: HudStyle.text)),
              subtitle: Text(
                  s.enabled
                      ? context.t('repairAutopilotSheet:counts', args: {'on': on, 'all': all})
                      : context.t('repairAutopilotSheet:intro'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              value: s.enabled,
              onChanged: (v) => runner.update(s.copyWith(enabled: v)),
            ),
          ),
          if (!s.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(context.t('repairAutopilotSheet:switchedOff'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          Opacity(
            opacity: s.enabled ? 1 : 0.5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 6),
                child: Text(context.t('repairAutopilotSheet:which'), style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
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
          HudHelp(text: context.t('repairAutopilotSheet:help')),
        ],
      ),
    );
  }
}
