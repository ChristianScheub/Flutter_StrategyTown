// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/autopilot/rotation_provider.dart';
import '../services/autopilot/rotation_settings.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';

/// The window of the rotation autopilot: wounded fighters heal in the city.
class RotationAutopilotSheet extends ConsumerWidget {
  const RotationAutopilotSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const RotationAutopilotSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(rotationAutopilotProvider);
    final s = runner.settings;
    Widget heading(String t) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text(t, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
        );
    return HudWindow(
      title: 'Rotation',
      icon: Icons.healing_outlined,
      child: ListView(
        key: const ValueKey('rotationAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: s.enabled ? HudStyle.good : HudStyle.muted,
            child: SwitchListTile(
              key: const ValueKey('rotationOn'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Rotation autopilot', style: TextStyle(color: HudStyle.text)),
              subtitle: Text(
                  s.enabled
                      ? '${runner.sent.length} ${runner.sent.length == 1 ? 'fighter is' : 'fighters are'} healing or on the way back.'
                      : 'Wounded fighters walk to a city to heal and go back when they are well.',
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
              heading('Retreat below'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in RotationSettings.retreatChoices)
                  HudPill(
                    key: ValueKey('rotationRetreat-$n'),
                    label: '$n % health',
                    selected: s.retreatBelow == n,
                    onTap: () => runner.update(s.copyWith(retreatBelow: n)),
                  ),
              ]),
              heading('Go back at'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in RotationSettings.returnChoices)
                  HudPill(
                    key: ValueKey('rotationReturn-$n'),
                    label: '$n % health',
                    selected: s.returnAt == n,
                    onTap: () => runner.update(s.copyWith(returnAt: n)),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 8),
          const HudHelp(
            text: '• Fighters recover a fifth of their health a round in or next to one of your cities (soldiers also at a '
                'barracks), half of that on the rest of a city\'s land, a quarter on your other land and nothing on the land of '
                'another player, so a wounded fighter in the field is best brought back.\n'
                '• The rotation sends a wounded fighter to the nearest city and sends it back to where it was when it is well.\n'
                '• Your orders always win: a fighter with an order of yours, or one you move yourself, is left alone and '
                'forgotten by the rotation.\n'
                '• Commanders and workers are not part of it. What it did is in the round report.',
          ),
        ],
      ),
    );
  }
}
