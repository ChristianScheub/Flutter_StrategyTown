// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/autopilot/architect_provider.dart';
import '../services/autopilot/architect_settings.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';
import '../ui3d/hud/plan_panel.dart';

/// The window of the architect autopilot: the switch, how much of the store is
/// left alone, war and architect rules, and the cities with their plans.
class ArchitectAutopilotSheet extends ConsumerWidget {
  const ArchitectAutopilotSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const ArchitectAutopilotSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(architectAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final s = runner.settings;
    final area = CityArea.of(state);
    final cities = [
      for (final c in area.cities)
        if (c.ownerID == me) c,
    ];
    final architects = state.units.where((u) => u.ownerID == me && u.type == UnitType.architect).length;
    void set(ArchitectSettings v) => runner.update(v);

    Widget heading(String t) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text(t, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
        );
    Widget toggle(Key key, String title, String help, bool value, ValueChanged<bool> on) => SwitchListTile(
          key: key,
          contentPadding: EdgeInsets.zero,
          title: Text(title, style: const TextStyle(color: HudStyle.text)),
          subtitle: Text(help, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          value: value,
          onChanged: on,
        );

    return HudWindow(
      title: 'Architects',
      icon: Icons.architecture,
      child: ListView(
        key: const ValueKey('architectAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: s.enabled ? HudStyle.good : HudStyle.muted,
            child: toggle(
                const ValueKey('architectsOn'),
                'Architect autopilot',
                '${runner.jobCount} planned ${runner.jobCount == 1 ? 'job' : 'jobs'} · $architects '
                    '${architects == 1 ? 'architect' : 'architects'}. Free architects build the plans of your cities.',
                s.enabled,
                (v) => set(s.copyWith(enabled: v))),
          ),
          if (!s.enabled)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Switched off – your settings are kept.', style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          Opacity(
            opacity: s.enabled ? 1 : 0.5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          heading('Keep in reserve'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in ArchitectSettings.reserveChoices)
              HudPill(
                key: ValueKey('architectReserve-$n'),
                label: '$n %',
                selected: s.reserve == n,
                onTap: () => set(s.copyWith(reserve: n)),
              ),
          ]),
          const SizedBox(height: 8),
          toggle(const ValueKey('architectDefence'), 'At war: defence first',
              'Towers and walls go first while someone is at war with you.', s.defenceFirst,
              (v) => set(s.copyWith(defenceFirst: v))),
          toggle(const ValueKey('architectTrain'), 'Train architects when none is free',
              'One new architect for the next job.', s.trainArchitect, (v) => set(s.copyWith(trainArchitect: v))),
            ]),
          ),
          heading('Cities'),
          if (cities.isEmpty) const Text('You have no city yet.', style: TextStyle(color: HudStyle.muted)),
          for (final c in cities)
            InkWell(
              key: ValueKey('architectCity-${c.id}'),
              onTap: () => PlanWindow.show(context, c.id),
              child: HudCard(
                accent: s.offCities.contains(c.id) ? HudStyle.muted : HudStyle.gold,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(area.nameOf(c.id),
                          style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('${runner.jobsOf(c.id).length} planned',
                          style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                    ]),
                  ),
                  Switch(
                    key: ValueKey('architectCityOn-${c.id}'),
                    value: !s.offCities.contains(c.id),
                    onChanged: (v) => set(s.copyWith(
                        offCities: v ? ({...s.offCities}..remove(c.id)) : {...s.offCities, c.id})),
                  ),
                  const Icon(Icons.chevron_right, color: HudStyle.muted),
                ]),
              ),
            ),
          heading('How it works'),
          const Text(
            '• Each city builds one thing at a time: the first line of its plan. A free architect walks to its place, '
            'waits there if you cannot pay yet, and builds as soon as you can.\n'
            '• You choose where a building goes on the map, or let the architect pick. Planned buildings show '
            'see-through on the map.\n'
            '• Only new jobs are built: nothing is added unless you queue it (or the Research autopilot asks for '
            'libraries and universities).\n'
            '• Open a city\'s plan from its panel ("Build plan") or from the list above.',
            style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
