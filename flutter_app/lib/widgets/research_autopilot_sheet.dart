// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/autopilot/research_planner.dart';
import '../services/autopilot/research_provider.dart';
import '../services/autopilot/research_settings.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';
import '../ui3d/hud/research_tree_model.dart';
import '../l10n/engine_texts.dart';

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
        // (what the mission closes cannot be a goal)
        if (t.implemented && !r.completed.contains(t.id) && !ResearchRules.closedByMission(state, me, t)) t,
    ];
    void set(ResearchSettings v) => runner.update(v);
    // A goal for an era the mission does not reach counts as the recommended one.
    final shown = s.goal == ResearchGoal.era && (ResearchRules.eraCap(state) <= 1 || s.era > ResearchRules.eraCap(state))
        ? ResearchGoal.recommended
        : s.goal;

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
      title: context.t('researchAutopilot:title'),
      icon: Icons.school_outlined,
      child: ListView(
        key: const ValueKey('researchAutopilotSheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          HudCard(
            accent: s.enabled ? HudStyle.good : HudStyle.muted,
            child: toggle(const ValueKey('researchOn'), context.t('researchAutopilot:autopilot'),
                context.t('researchAutopilot:autopilotHelp'), s.enabled,
                (v) => set(s.copyWith(enabled: v))),
          ),
          if (!s.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(context.t('researchAutopilot:switchedOff'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          Opacity(
            opacity: s.enabled ? 1 : 0.5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          heading(context.t('researchAutopilot:whatToResearch')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final g in ResearchGoal.values)
              // (a mission set in antiquity has no further era to aim for)
              if (g != ResearchGoal.era || ResearchRules.eraCap(state) > 1)
              HudPill(
                key: ValueKey('researchGoal-${g.name}'),
                label: g.label,
                selected: shown == g,
                onTap: () => set(s.copyWith(goal: g)),
              ),
          ]),
          const SizedBox(height: 4),
          Text(shown.help, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          if (shown == ResearchGoal.era) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (var e = 2; e <= ResearchRules.eraCap(state); e++)
                HudPill(
                  key: ValueKey('researchEra-$e'),
                  label: context.t('researchAutopilot:era', args: {'era': EraRules.romanOf(e)}),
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
              hint: Text(context.t('researchAutopilot:chooseTech')),
              value: techs.any((t) => t.id == s.techId) ? s.techId : null,
              items: [
                for (final t in techs)
                  DropdownMenuItem(
                      value: t.id,
                      child: Text(context.t('researchAutopilot:techEra',
                          args: {'name': t.nameIn(context), 'era': EraRules.romanOf(t.era)}))),
              ],
              onChanged: (id) => set(s.copyWith(techId: id)),
            ),
          ],
          heading(context.t('researchAutopilot:whenSeveral')),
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
          toggle(const ValueKey('researchRival'), context.t('researchAutopilot:preferRival'),
              context.t('researchAutopilot:preferRivalHelp'), s.preferRival, (v) => set(s.copyWith(preferRival: v))),
          toggle(const ValueKey('researchGift'), context.t('researchAutopilot:pickGift'),
              context.t('researchAutopilot:pickGiftHelp'), s.pickGift, (v) => set(s.copyWith(pickGift: v))),
          toggle(const ValueKey('researchMastery'), context.t('researchAutopilot:mastery'),
              context.t('researchAutopilot:masteryHelp'), s.mastery, (v) => set(s.copyWith(mastery: v))),
          toggle(const ValueKey('researchBuildMore'), context.t('researchAutopilot:buildMore'),
              context.t('researchAutopilot:buildMoreHelp'), s.buildMore, (v) => set(s.copyWith(buildMore: v))),
            ]),
          ),
          heading(context.t('researchAutopilot:now')),
          HudCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  running.isEmpty
                      ? context.t('researchAutopilot:nothingResearched')
                      : context.t('researchAutopilot:researching', args: {'list': running.join(', ')}),
                  key: const ValueKey('researchNow'), style: const TextStyle(color: HudStyle.text)),
              const SizedBox(height: 6),
              if (!ResearchRules.hasLibrary(state, me))
                Text(context.t(ResearchTree.lacksBoth(state, me) ? 'researchAutopilot:needLibraryUniversity' : 'researchAutopilot:needLibrary'),
                    style: const TextStyle(color: HudStyle.bad, fontSize: 12.5))
              else if (next.isEmpty)
                Text(context.t('researchAutopilot:nothingLeft'),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))
              else ...[
                Text(context.t('researchAutopilot:nextUp'),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                for (final p in next)
                  Text('• ${p.tech.nameIn(context)} – ${p.reason}', style: const TextStyle(color: HudStyle.text, fontSize: 13)),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}
