// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_texts.dart';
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
      title: context.t('rotation:title'),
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
              title: Text(context.t('rotation:autopilot'), style: const TextStyle(color: HudStyle.text)),
              subtitle: Text(
                  s.enabled
                      ? context.t('rotation:healing', count: runner.sent.length)
                      : context.t('rotation:intro'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              value: s.enabled,
              onChanged: (v) => runner.update(s.copyWith(enabled: v)),
            ),
          ),
          if (!s.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(context.t('rotation:switchedOff'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          Opacity(
            opacity: s.enabled ? 1 : 0.5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              heading(context.t('rotation:retreatBelow')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in RotationSettings.retreatChoices)
                  HudPill(
                    key: ValueKey('rotationRetreat-$n'),
                    label: context.t('rotation:percentHealth', args: {'n': n}),
                    selected: s.retreatBelow == n,
                    onTap: () => runner.update(s.copyWith(retreatBelow: n)),
                  ),
              ]),
              heading(context.t('rotation:goBackAt')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in RotationSettings.returnChoices)
                  HudPill(
                    key: ValueKey('rotationReturn-$n'),
                    label: context.t('rotation:percentHealth', args: {'n': n}),
                    selected: s.returnAt == n,
                    onTap: () => runner.update(s.copyWith(returnAt: n)),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 8),
          HudHelp(text: context.t('rotation:help')),
        ],
      ),
    );
  }
}
