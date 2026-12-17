// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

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
      title: 'Training',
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
              title: const Text('Training autopilot', style: TextStyle(color: HudStyle.text)),
              subtitle: Text(
                  '${train.lineCount} ${train.lineCount == 1 ? 'line' : 'lines'} · next round $next '
                  '${next == 1 ? 'unit' : 'units'}. Each city trains its lines on your turn.',
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              value: train.enabled,
              onChanged: train.setEnabled,
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 6),
            child: Text('Cities', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
          if (cities.isEmpty) const Text('You have no city yet.', style: TextStyle(color: HudStyle.muted)),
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
                      Text('${train.linesOf(c.id).length} training lines',
                          style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: HudStyle.muted),
                ]),
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 6),
            child: Text('How it works', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
          const Text(
            '• A line says how many units to train: "3 ×" once, or "Every round". There are no stock targets.\n'
            '• Lines are worked in the order of the list. A line that cannot be paid yet makes the next ones of that '
            'city wait: the store saves up for it.\n'
            '• Each city can train always or only at war, and leaves a share of the store alone.\n'
            '• Only units you have researched can be queued. Open a city\'s plan from its panel ("Build plan") or from here.',
            style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
