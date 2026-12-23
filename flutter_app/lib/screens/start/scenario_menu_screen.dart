// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../providers/scenario_providers.dart';
import '../../ui3d/hud/hud_style.dart';
import 'start_backdrop.dart';

/// The scenario menu: one card per scenario of the catalog, under the heading of its group. Pops with the chosen [Scenario].
class ScenarioMenuScreen extends ConsumerWidget {
  const ScenarioMenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scenarios = ref.watch(scenarioCatalogProvider);
    final groups = <String>{for (final s in scenarios) s.group}.toList(); // in the order of the catalog
    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF101826),
        body: Stack(children: [
          const Positioned.fill(child: StartBackdrop()),
          Positioned.fill(child: Container(color: const Color(0x80080C13))),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(children: [
                  OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: Text(context.t('common:back'))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.t('start:scenarioGame'), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
                ]),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(padding: const EdgeInsets.all(16), children: [
                      for (final group in groups) ...[
                        // A heading only when the scenarios are grouped (a scenario without a group has none).
                        if (group.isNotEmpty && groups.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 4, bottom: 8),
                            child: Text(scenarios.firstWhere((o) => o.group == group).groupIn(context).toUpperCase(), style: const TextStyle(fontSize: 13, color: HudStyle.muted, letterSpacing: .8)),
                          ),
                        for (final s in scenarios.where((o) => o.group == group)) _ScenarioCard(scenario: s, onTap: () => Navigator.pop(context, s)),
                      ],
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ScenarioCard extends StatelessWidget {
  final Scenario scenario;
  final VoidCallback onTap;
  const _ScenarioCard({required this.scenario, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          key: ValueKey('scenario-${scenario.id}'),
          borderRadius: BorderRadius.circular(HudStyle.radius),
          onTap: onTap,
          child: Container(
            decoration: HudStyle.box(),
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(scenario.titleIn(context), style: const TextStyle(color: HudStyle.gold, fontSize: 22, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(scenario.blurbIn(context), style: const TextStyle(color: HudStyle.muted, fontSize: 15)),
                ]),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.chevron_right, color: HudStyle.gold),
            ]),
          ),
        ),
      );
}
