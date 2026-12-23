// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/autopilot/training_provider.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';
import '../ui3d/hud/plan_panel.dart';

/// The window of the training autopilot: the switch and the cities with
/// their training lines (a tap opens the city's plan).
class TrainingAutopilotSheet extends ConsumerWidget {
  const TrainingAutopilotSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const TrainingAutopilotSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final train = ref.watch(trainingAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final area = CityArea.of(state);
    final cities = [
      for (final c in area.cities)
        if (c.ownerID == me) c,
    ];
    final next = train.plan(state, me).length;
    return HudWindow(
      title: context.t('trainingAutopilotSheet:title'),
      icon: Icons.military_tech_outlined,
      child: ListView(
        key: const ValueKey('trainingAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: train.enabled ? HudStyle.good : HudStyle.muted,
            child: SwitchListTile(
              key: const ValueKey('trainingOn'),
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('trainingAutopilotSheet:autopilot'), style: const TextStyle(color: HudStyle.text)),
              subtitle: Text(
                  context.t('trainingAutopilotSheet:summary', args: {
                    'lines': context.t('trainingAutopilotSheet:lineCount', count: train.lineCount),
                    'units': context.t('trainingAutopilotSheet:nextUnits', count: next),
                  }),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              value: train.enabled,
              onChanged: train.setEnabled,
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: 8, bottom: 6),
            child: Text(context.t('trainingAutopilotSheet:cities'), style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
          if (cities.isEmpty) Text(context.t('trainingAutopilotSheet:noCity'), style: const TextStyle(color: HudStyle.muted)),
          for (final c in cities)
            InkWell(
              key: ValueKey('trainingCity-${c.id}'),
              onTap: () => PlanWindow.show(context, c.id),
              child: HudCard(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(area.nameOf(c.id),
                          style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(context.t('trainingAutopilotSheet:cityLines', args: {'n': train.linesOf(c.id).length}),
                          style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: HudStyle.muted),
                ]),
              ),
            ),
          HudHelp(text: context.t('trainingAutopilotSheet:help')),
        ],
      ),
    );
  }
}
