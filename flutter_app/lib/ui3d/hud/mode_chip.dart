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
import '../../services/autopilot/settler_provider.dart';
import '../../services/autopilot/training_provider.dart';
import 'autopilot_hub.dart';
import 'hud_style.dart';
import 'round_digest_sheet.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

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
      ref.watch(settlerAutopilotProvider).enabledFor(ref.watch(gameStateProvider.select((s) => s.currentPlayerId))),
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
      ControlMode.manual => (context.t('modeChip:manual'), HudStyle.muted),
      ControlMode.selective => (n == 0 ? context.t('modeChip:selective') : context.t('modeChip:selectiveOn', args: {'n': n}), HudStyle.gold),
      ControlMode.full => (context.t('modeChip:full', args: {'level': AiDifficulty.byName(hub.full.level)?.nameIn(context) ?? ''}), HudStyle.good),
    };
    return PopupMenuButton<String>(
      key: const ValueKey('modeChip'),
      tooltip: context.t('modeChip:tooltip'),
      color: const Color(0xFF131A24),
      onSelected: (v) {
        switch (v) {
          case 'open':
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
        PopupMenuItem(value: 'open', child: Text(context.t('modeChip:autopilotSettings'), style: TextStyle(color: HudStyle.text))),
        if (hub.mode == ControlMode.full && runner.pending != null)
          PopupMenuItem(value: 'digest', child: Text(context.t('modeChip:showDone'), style: TextStyle(color: HudStyle.text))),
        if (hub.mode == ControlMode.full) ...[
          PopupMenuItem(value: 'manual', child: Text(context.t('modeChip:takeOverManual'), style: TextStyle(color: HudStyle.text))),
          PopupMenuItem(value: 'selective', child: Text(context.t('modeChip:takeOverSelective'), style: TextStyle(color: HudStyle.text))),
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
