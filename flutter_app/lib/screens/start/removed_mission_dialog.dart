// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/save_game_service.dart';
import '../../ui3d/hud/hud_style.dart';
import 'campaign_common.dart';
import 'campaign_screen.dart';
import 'start_flow.dart';

/// A save of a mission that was rebuilt does not load: says so, with one way on, to the list of missions.
abstract final class RemovedMissionDialog {
  /// True when the player chose "Back to the list".
  static Future<bool> ask(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => HudStyle.themed(
          dialogContext,
          AlertDialog(
            key: const ValueKey('removedMission'),
            scrollable: true,
            // (a dialog's own padding shrinks with large text)
            content: Padding(padding: const EdgeInsets.all(8), child: Text(dialogContext.t('saveGame:removedMission'))),
            actions: [
              FilledButton(
                key: const ValueKey('removedMissionBack'),
                style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(dialogContext.t('campaign:backToList')),
              ),
            ],
          ),
        ),
      ) ??
      false;

  /// The same while a game is on the screen: the list opens over it, and a mission chosen there takes its place (the
  /// running game is autosaved first). True when the player went to the list and started a mission.
  static Future<bool> showInGame(BuildContext context, WidgetRef ref) async {
    if (!await ask(context) || !context.mounted) return false;
    final mission = await Navigator.of(context).push<Scenario>(campaignRoute(context, (_) => const CampaignScreen()));
    if (mission == null || !context.mounted) return false;
    final running = ref.read(gameStateProvider);
    if (!running.isGameOver) await SaveGameService.autoSave(running);
    return context.mounted && await StartFlow.startMission(context, ref, mission);
  }
}
