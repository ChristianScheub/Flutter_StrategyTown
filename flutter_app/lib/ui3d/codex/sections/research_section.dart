// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../hud/hud_style.dart';
import '../codex_section.dart';
import 'places_research_page.dart';

/// The research tab: every technology, by era.
class ResearchSection extends CodexSection {
  const ResearchSection();

  @override
  CodexTab get tab => CodexTab.research;

  @override
  IconData get icon => Icons.science_outlined;

  @override
  List<CodexEntry> entries(CodexContext c) {
    final researched = c.researched;
    return [
      for (final era in EraRules.eras)
        for (final tech in TechTree.standard.technologies.where((t) => t.era == era.number))
          CodexEntry(
            ref: CodexRef.tech(tech.id),
            title: c.strings.techName(tech),
            subtitle: c.strings.techText(tech),
            group: c.strings.era(era.number),
            era: era.number,
            unlocked: c.state == null ? null : researched.contains(tech.id),
            text: c.strings.techText(tech),
            art: (size) => Icon(
              researched.contains(tech.id) ? Icons.check : Icons.science_outlined,
              color: researched.contains(tech.id) ? HudStyle.gold : HudStyle.muted,
              size: size * 0.6,
            ),
          ),
    ];
  }

  @override
  Widget page(CodexContext c, CodexEntry entry) =>
      ResearchPage(key: ValueKey(entry.ref), codex: c, entry: entry, tech: TechTree.standard.byId(entry.ref.id)!);
}
