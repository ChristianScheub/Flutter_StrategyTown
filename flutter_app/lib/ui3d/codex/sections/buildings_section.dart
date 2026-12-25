// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../codex_art.dart';
import '../codex_section.dart';
import 'places_building_page.dart';

/// The buildings tab.
class BuildingsSection extends CodexSection {
  const BuildingsSection();

  @override
  CodexTab get tab => CodexTab.buildings;

  @override
  IconData get icon => Icons.domain_outlined;

  @override
  List<CodexEntry> entries(CodexContext c) {
    final researched = c.researched;
    return [
      for (final type in BuildingType.values)
        () {
          final need = buildingRequiresTech[type];
          // No status for a building no unit can build: there is nothing to unlock.
          final unlocked = c.state == null || CodexBuildings.builderOf(type) == null
              ? null
              : need == null || researched.contains(need);
          final tech = TechTree.standard.technologies.where((t) => t.id == need).firstOrNull;
          return CodexEntry(
            ref: CodexRef.building(type),
            title: c.strings.buildingName(type),
            subtitle: c.strings.buildingText(type),
            unlocked: unlocked,
            needs: unlocked == false && tech != null ? c.strings.techName(tech) : null,
            closed: unlocked == false && tech != null && ResearchRules.closedByMission(c.state!, c.state!.currentPlayerId, tech),
            text: c.strings.buildingText(type),
            art: (size) => CodexArt.building(type, size: size),
          );
        }(),
    ];
  }

  @override
  Widget page(CodexContext c, CodexEntry entry) =>
      BuildingPage(key: ValueKey(entry.ref), codex: c, entry: entry, type: BuildingType.values.byName(entry.ref.id));
}
