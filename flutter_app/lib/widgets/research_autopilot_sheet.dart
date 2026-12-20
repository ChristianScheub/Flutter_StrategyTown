// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../services/autopilot/research_planner.dart';
import '../services/autopilot/research_provider.dart';
import '../services/autopilot/research_settings.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';

/// The window of the research autopilot: what to research, how ties are
/// broken, the era gift and mastery, and a preview of what comes next.
class ResearchAutopilotSheet extends ConsumerWidget {
  const ResearchAutopilotSheet({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const ResearchAutopilotSheet());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(researchAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final s = runner.settings;
    final me = state.currentPlayerId;
    final r = state.researchOf(me);
    final running = [
      for (final e in r.active.entries)
        if (TechTree.standard.byId(e.value.techId) != null) '${TechTree.standard.byId(e.value.techId)!.name} (${e.value.turnsLeft})',
    ];
    final next = ResearchPlanner.ranked(state, me, s).take(3).toList();
    final techs = [
      for (final t in TechTree.standard.technologies)
        if (t.implemented && !r.completed.contains(t.id)) t,
    ];
    void set(ResearchSettings v) => runner.update(v);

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
      title: 'Research',
      icon: Icons.school_outlined,
      child: ListView(
        key: const ValueKey('researchAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: s.enabled ? HudStyle.good : HudStyle.muted,
            child: toggle(const ValueKey('researchOn'), 'Research autopilot',
                'Every free university starts the next technology by itself, on your turn.', s.enabled,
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
          heading('What to research'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final g in ResearchGoal.values)
              HudPill(
                key: ValueKey('researchGoal-${g.name}'),
                label: g.label,
                selected: s.goal == g,
                onTap: () => set(s.copyWith(goal: g)),
              ),
          ]),
          const SizedBox(height: 4),
          Text(s.goal.help, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          if (s.goal == ResearchGoal.era) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (var e = 2; e <= TechTree.standard.maxEra; e++)
                HudPill(
                  key: ValueKey('researchEra-$e'),
                  label: 'Era ${_roman(e)}',
                  selected: s.era == e,
                  onTap: () => set(s.copyWith(era: e)),
                ),
            ]),
          ],
          if (s.goal == ResearchGoal.tech) ...[
            const SizedBox(height: 8),
            DropdownButton<String>(
              key: const ValueKey('researchTech'),
              isExpanded: true,
              hint: const Text('Choose a technology'),
              value: techs.any((t) => t.id == s.techId) ? s.techId : null,
              items: [
                for (final t in techs) DropdownMenuItem(value: t.id, child: Text('${t.name} · era ${_roman(t.era)}')),
              ],
              onChanged: (id) => set(s.copyWith(techId: id)),
            ),
          ],
          heading('When several fit, prefer'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in ResearchPreference.values)
              HudPill(
                key: ValueKey('researchPref-${p.name}'),
                label: p.label,
                selected: s.preference == p,
                onTap: () => set(s.copyWith(preference: p)),
              ),
          ]),
          const SizedBox(height: 8),
          toggle(const ValueKey('researchRival'), 'Prefer what rivals or allies know',
              'These are cheaper to research (catch-up).', s.preferRival, (v) => set(s.copyWith(preferRival: v))),
          toggle(const ValueKey('researchGift'), 'Pick the free era gift for me',
              'Off: you are asked. On: the line with the most units.', s.pickGift, (v) => set(s.copyWith(pickGift: v))),
          toggle(const ValueKey('researchMastery'), 'Buy mastery levels',
              'Only with a university that would be idle. It competes with technologies, so it is off by default.',
              s.mastery, (v) => set(s.copyWith(mastery: v))),
          toggle(const ValueKey('researchBuildMore'), 'Build more libraries and universities',
              'Done by the architects (needs the Architects autopilot).', s.buildMore, (v) => set(s.copyWith(buildMore: v))),
            ]),
          ),
          heading('Now'),
          HudCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(running.isEmpty ? 'Nothing is being researched.' : 'Researching: ${running.join(', ')}',
                  key: const ValueKey('researchNow'), style: const TextStyle(color: HudStyle.text)),
              const SizedBox(height: 6),
              if (!ResearchRules.hasLibrary(state, me))
                const Text('You need a library before anything can be researched.',
                    style: TextStyle(color: HudStyle.bad, fontSize: 12.5))
              else if (next.isEmpty)
                const Text('Nothing left for this goal.', style: TextStyle(color: HudStyle.muted, fontSize: 12.5))
              else ...[
                const Text('Next up (preview, can change):', style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                for (final p in next)
                  Text('• ${p.tech.name} – ${p.reason}', style: const TextStyle(color: HudStyle.text, fontSize: 13)),
              ],
            ]),
          ),
        ],
      ),
    );
  }

  static String _roman(int e) => const ['', 'I', 'II', 'III', 'IV', 'V'][e.clamp(0, 5)];
}
