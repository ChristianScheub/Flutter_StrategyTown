// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../hud/hud_style.dart';
import '../codex_section.dart';
import 'places_scenario_page.dart';

/// The scenarios tab.
class ScenariosSection extends CodexSection {
  const ScenariosSection();

  @override
  CodexTab get tab => CodexTab.scenarios;

  @override
  IconData get icon => Icons.map_outlined;

  @override
  List<CodexEntry> entries(CodexContext c) => [
        for (final scenario in ScenarioCatalog.all)
          CodexEntry(
            ref: CodexRef.scenario(scenario.id),
            title: c.strings.scenarioName(scenario),
            subtitle: c.strings.scenarioText(scenario),
            text: c.strings.scenarioText(scenario),
            art: (size) => Icon(Icons.map_outlined, color: HudStyle.gold, size: size * 0.66),
          ),
      ];

  @override
  Widget page(CodexContext c, CodexEntry entry) =>
      ScenarioPage(key: ValueKey(entry.ref), codex: c, entry: entry, scenario: ScenarioCatalog.byId(entry.ref.id)!);
}
