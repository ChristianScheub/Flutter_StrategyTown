// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/auto_harvest/auto_harvest_provider.dart';
import '../../services/auto_upgrade/auto_upgrade_provider.dart';
import '../../services/autopilot/architect_provider.dart';
import '../../services/autopilot/hub_provider.dart';
import '../../services/autopilot/hub_settings.dart';
import '../../services/autopilot/mode_provider.dart';
import '../../services/autopilot/repair_provider.dart';
import '../../services/autopilot/research_provider.dart';
import '../../services/autopilot/rotation_provider.dart';
import '../../services/autopilot/combat_provider.dart';
import '../../services/autopilot/training_provider.dart';
import '../../services/first_steps/first_steps.dart';
import 'autopilot_hub.dart';
import 'hud_style.dart';
import 'round_digest_sheet.dart';

/// How many autopilot areas are switched on (the player's choices).
int areasOn(WidgetRef ref) =>
    [
      ref.watch(autoHarvestProvider).autopilot.isOn,
      ref.watch(autoUpgradeProvider).settings.isOn,
      ref.watch(researchAutopilotProvider).settings.enabled,
      ref.watch(architectAutopilotProvider).settings.enabled,
      ref.watch(trainingAutopilotProvider).enabled,
      ref.watch(repairAutopilotProvider).settings.enabled,
      ref.watch(rotationAutopilotProvider).settings.enabled,
      ref.watch(combatAutopilotProvider).enabledFor(ref.watch(gameStateProvider.select((s) => s.currentPlayerId))),
    ].where((on) => on).length;

/// The small pill in the HUD that shows how much the player has handed over
/// (Manual, Selective, Full) and opens a short menu: the autopilot window, the
/// round digest, a direct "Take over".
class ModeChip extends ConsumerWidget {
  const ModeChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(autopilotHubProvider).settings;
    final runner = ref.watch(modeRunnerProvider);
    final n = areasOn(ref);
    final (label, color) = switch (hub.mode) {
      ControlMode.manual => ('Manual', HudStyle.muted),
      ControlMode.selective => (n == 0 ? 'Selective' : 'Selective · $n on', HudStyle.gold),
      ControlMode.full => ('Full · ${AiDifficulty.byName(hub.full.level)?.label ?? ''}', HudStyle.good),
    };
    return PopupMenuButton<String>(
      key: const ValueKey('modeChip'),
      tooltip: 'Control mode',
      color: const Color(0xFF131A24),
      onSelected: (v) {
        switch (v) {
          case 'open':
            ref.read(firstStepsProvider).triedAutopilot();
            AutopilotHub.show(context);
          case 'digest':
            RoundDigestSheet.show(context);
          case 'manual':
            runner.takeOver(ControlMode.manual);
          case 'selective':
            runner.takeOver(ControlMode.selective);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'open', child: Text('Autopilot settings…', style: TextStyle(color: HudStyle.text))),
        if (hub.mode == ControlMode.full && runner.pending != null)
          const PopupMenuItem(value: 'digest', child: Text('Show what was done', style: TextStyle(color: HudStyle.text))),
        if (hub.mode == ControlMode.full) ...[
          const PopupMenuItem(value: 'manual', child: Text('Take over: play by hand', style: TextStyle(color: HudStyle.text))),
          const PopupMenuItem(value: 'selective', child: Text('Take over: choose areas', style: TextStyle(color: HudStyle.text))),
        ],
      ],
      child: Container(
        height: HudStyle.touch,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: HudStyle.panel,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_mode, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: color == HudStyle.muted ? HudStyle.text : color, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
