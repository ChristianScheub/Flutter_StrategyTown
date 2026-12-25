// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../codex_art.dart';
import '../codex_section.dart';
import 'units_page.dart';

/// The units tab.
class UnitsSection extends CodexSection {
  const UnitsSection();

  @override
  CodexTab get tab => CodexTab.units;

  @override
  IconData get icon => Icons.groups_outlined;

  @override
  List<(String, String)> filters(CodexContext c) =>
      [for (final g in UnitGroup.values) (g.name, c.strings.unitGroup(g))];

  @override
  List<CodexEntry> entries(CodexContext c) {
    final state = c.state;
    CodexEntry entry(UnitType type, UnitGroup group) {
      final s = UnitSpecs.of(type);
      final unlocker = UnitCatalog.unlockerOf(type);
      final unlocked = state == null ? null : ResearchRules.canTrain(state, state.currentPlayerId, type);
      final range = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: '')
              .combatCapability
              ?.attackRange ??
          1;
      final role = s.role == CombatRole.none ? c.strings.unitGroup(group) : c.strings.roleName(s.role);
      return CodexEntry(
        ref: CodexRef.unit(type),
        title: c.strings.unitName(type),
        subtitle: range > 1 ? c.strings.roleWithRange(role, range) : role,
        group: c.strings.unitGroup(group),
        filter: group.name,
        era: UnitCatalog.eraOf(type),
        unlocked: unlocked,
        needs: unlocked == false && unlocker != null ? c.strings.techName(unlocker) : null,
        closed: unlocked == false && unlocker != null && ResearchRules.closedByMission(state!, state.currentPlayerId, unlocker),
        text: c.strings.unitText(type),
        art: (size) => CodexArt.unit(type, size: size),
      );
    }

    return [
      for (final group in UnitGroup.values)
        for (final type in UnitCatalog.inGroup(group)) entry(type, group),
    ];
  }

  @override
  Widget page(CodexContext c, CodexEntry entry) =>
      UnitPage(codex: c, entry: entry, type: UnitType.values.byName(entry.ref.id));
}
