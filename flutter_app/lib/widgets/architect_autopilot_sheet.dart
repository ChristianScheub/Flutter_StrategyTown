// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/autopilot/architect_provider.dart';
import '../services/autopilot/architect_settings.dart';
import '../ui3d/hud/city_template_window.dart';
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
      title: context.t('architectAutopilot:title'),
      icon: Icons.architecture,
      child: ListView(
        key: const ValueKey('architectAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: s.enabled ? HudStyle.good : HudStyle.muted,
            child: toggle(
                const ValueKey('architectsOn'),
                context.t('architectAutopilot:autopilot'),
                context.t('architectAutopilot:summary', args: {
                  'jobs': context.t('architectAutopilot:plannedJobs', count: runner.jobCount),
                  'architects': context.t('architectAutopilot:architectCount', count: architects),
                }),
                s.enabled,
                (v) => set(s.copyWith(enabled: v))),
          ),
          if (!s.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(context.t('architectAutopilot:switchedOff'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          Opacity(
            opacity: s.enabled ? 1 : 0.5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          heading(context.t('architectAutopilot:keepInReserve')),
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
          toggle(const ValueKey('architectDefence'), context.t('architectAutopilot:defence'),
              context.t('architectAutopilot:defenceHelp'), s.defenceFirst,
              (v) => set(s.copyWith(defenceFirst: v))),
          toggle(const ValueKey('architectTrain'), context.t('architectAutopilot:train'),
              context.t('architectAutopilot:trainHelp'), s.trainArchitect, (v) => set(s.copyWith(trainArchitect: v))),
            ]),
          ),
          heading(context.t('cityTemplate:newCities')),
          TemplateChoice(
              keyPrefix: 'newCityTemplate',
              selected: s.newCityTemplate,
              onChanged: (t) => set(t == null ? s.copyWith(clearNewCityTemplate: true) : s.copyWith(newCityTemplate: t))),
          const SizedBox(height: 6),
          Text(context.t('cityTemplate:newCitiesHelp'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          heading(context.t('architectAutopilot:cities')),
          if (cities.isEmpty)
            Text(context.t('architectAutopilot:noCity'), style: const TextStyle(color: HudStyle.muted)),
          for (final c in cities)
            InkWell(
              key: ValueKey('architectCity-${c.id}'),
              onTap: () => PlanWindow.show(context, c.id),
              child: HudCard(
                accent: s.offCities.contains(c.id) ? HudStyle.muted : HudStyle.gold,
                child: Column(children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(area.nameOf(c.id),
                          style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(context.t('architectAutopilot:cityPlanned', args: {'count': runner.jobsOf(c.id).length}),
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
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: HudPill(
                    key: ValueKey('architectTemplate-${c.id}'),
                    label: context.t('cityTemplate:cityRow', args: {'name': templateName(context, s.templates[c.id])}),
                    selected: s.templates.containsKey(c.id),
                    onTap: () => CityTemplateWindow.show(context, c.id),
                  ),
                ),
                ]),
              ),
            ),
HudHelp(text: context.t('architectAutopilot:help')),
        ],
      ),
    );
  }
}
