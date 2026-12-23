// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/autopilot/combat_provider.dart';
import '../services/autopilot/hub_provider.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';
import '../l10n/engine_texts.dart';

class CombatAutopilotSheet extends ConsumerStatefulWidget {
  const CombatAutopilotSheet({super.key});

  static Future<void> show(BuildContext context) =>
      HudWindow.show(context, const CombatAutopilotSheet());

  @override
  ConsumerState<CombatAutopilotSheet> createState() => _CombatSheetState();
}

class _CombatSheetState extends ConsumerState<CombatAutopilotSheet> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final paused = ref.watch(autopilotHubProvider).paused;
    final runner = ref.watch(combatAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final ready = !ref.watch(turnRunningProvider) && !state.isGameOver && state.isHumanPlayer(me);
    final units = state.units
        .where((u) => u.ownerID == me && CombatSession.supports(u))
        .toList();
    String location(Unit u) => '${u.position.x}, ${u.position.y}';
    final shown = units
        .where(
          (u) => '${u.type.nameIn(context)} ${location(u)} ${u.id}'.toLowerCase().contains(
            query,
          ),
        )
        .toList();
    final count = units.where((u) => runner.excluded(u.id)).length;
    return HudWindow(
      title: context.t('combatAutopilotSheet:title'),
      icon: Icons.shield_outlined,
      child: ListView.builder(
        key: const ValueKey('combatSheet'),
        padding: const EdgeInsets.all(14),
        itemCount: shown.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const ValueKey('combatOn'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.t('combatAutopilotSheet:hardTactics'),
                    style: TextStyle(color: HudStyle.text),
                  ),
                  subtitle: Text(
                    context.t('combatAutopilotSheet:hardTacticsHelp'),
                    style: TextStyle(color: HudStyle.muted),
                  ),
                  value: runner.enabled,
                  onChanged: ready ? runner.enable : null,
                ),
                Text(
                  context.t('combatAutopilotSheet:includes'),
                  style: TextStyle(color: HudStyle.muted),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const ValueKey('combatRun'),
                  onPressed: !paused && runner.enabled && ready
                      ? () => runner.startTurn(me)
                      : null,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(context.t('combatAutopilotSheet:runNow')),
                ),
                if (paused || runner.report != null)
                  Text(
                    paused ? context.t('combatAutopilotSheet:paused') : runner.report!,
                    style: const TextStyle(color: HudStyle.gold),
                  ),
                const SizedBox(height: 16),
                Text(
                  context.t('combatAutopilotSheet:keepManual', args: {'count': count, 'total': units.length}),
                  style: const TextStyle(
                    color: HudStyle.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (units.isEmpty)
                  Text(
                    context.t('combatAutopilotSheet:noUnits'),
                    style: TextStyle(color: HudStyle.muted),
                  )
                else
                  TextField(
                    style: const TextStyle(color: HudStyle.text),
                    decoration: InputDecoration(
                      hintText: context.t('combatAutopilotSheet:search'),
                      hintStyle: TextStyle(color: HudStyle.muted),
                    ),
                    onChanged: (s) =>
                        setState(() => query = s.trim().toLowerCase()),
                  ),
              ],
            );
          }
          final u = shown[index - 1];
          return CheckboxListTile(
            key: ValueKey('combatExclude-${u.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${u.type.nameIn(context)} · ${location(u)}',
              style: const TextStyle(color: HudStyle.text),
            ),
            subtitle: Text(
              context.t('combatAutopilotSheet:hp', args: {'current': u.currentHealth, 'max': u.maxHealth, 'id': u.id}),
              style: const TextStyle(color: HudStyle.muted),
            ),
            value: runner.excluded(u.id),
            onChanged: (v) => runner.exclude(u.id, v == true),
          );
        },
      ),
    );
  }
}
