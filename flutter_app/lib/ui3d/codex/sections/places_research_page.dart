// The page of one technology.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../l10n/app_texts.dart';
import '../../hud/hud_style.dart';
import '../codex_art.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';
import 'places_widgets.dart';

class ResearchPage extends StatelessWidget {
  final CodexContext codex;
  final CodexEntry entry;
  final Technology tech;

  const ResearchPage({super.key, required this.codex, required this.entry, required this.tech});

  @override
  Widget build(BuildContext context) {
    final s = codex.strings;
    final facts = CodexTechs.of(tech);
    final state = codex.state;
    final done = codex.researched;

    final (IconData, Color, String)? status;
    if (state == null) {
      status = null;
    } else if (done.contains(tech.id)) {
      status = (Icons.check_circle, HudStyle.good, context.t('codexResearch:researched'));
    } else if (ResearchRules.closedByMission(state, state.currentPlayerId, tech)) {
      status = (Icons.lock_outline, HudStyle.gold, s.closedInMission);
    } else if (!ResearchRules.eraUnlocked(state, state.currentPlayerId, tech.era)) {
      status = (Icons.lock_outline, HudStyle.gold, context.t('codexResearch:eraClosed'));
    } else if (!tech.requires.every(done.contains)) {
      status = (Icons.lock_outline, HudStyle.gold, context.t('codexResearch:needsFirst'));
    } else {
      status = (Icons.play_circle_outline, HudStyle.good, context.t('codexResearch:canResearch'));
    }

    // The rounds it would take the player now (faster with some buildings,
    // technologies, or a rival who knows it).
    final own = state == null || done.contains(tech.id)
        ? null
        : ResearchRules.turnsFor(state, state.currentPlayerId, tech);

    Widget link(Technology t) => CodexLink(
      key: ValueKey('codex-tech-${t.id}'),
      art: Icon(
        done.contains(t.id) ? Icons.check_circle : Icons.science_outlined,
        color: done.contains(t.id) ? HudStyle.gold : HudStyle.muted,
        size: 20,
      ),
      kicker: s.era(t.era),
      title: s.techName(t),
      onTap: () => codex.open(CodexRef.tech(t.id)),
    );

    final cost = CodexBlock(
      context.t('codexResearch:cost'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CodexCost(facts.cost),
          const SizedBox(height: 8),
          PlacesFact(Icons.hourglass_bottom, context.t('codexResearch:rounds', count: facts.turns)),
          if (own != null && own != facts.turns)
            PlacesText(context.t('codexResearch:yourRounds', count: own), muted: true),
        ],
      ),
    );
    final keyTech = facts.opensEra != null && facts.opensEra! <= TechTree.standard.maxEra
        ? CodexBlock(
            context.t('codexResearch:keyTitle'),
            child: PlacesText(
              context.t(
                'codexResearch:key',
                args: {'era': s.era(facts.opensEra!), 'share': (TechTree.eraProgress * 100).round()},
              ),
            ),
          )
        : null;
    final unlocks = facts.units.isNotEmpty || facts.buildings.isNotEmpty
        ? CodexBlock(
            context.t('codexResearch:unlocks'),
            child: Column(
              children: [
                for (final unit in facts.units)
                  CodexLink(
                    key: ValueKey('codex-unlocks-${unit.name}'),
                    art: CodexArt.unit(unit, size: 32),
                    kicker: context.t('codexResearch:unit'),
                    title: s.unitName(unit),
                    onTap: () => codex.open(CodexRef.unit(unit)),
                  ),
                for (final building in facts.buildings)
                  CodexLink(
                    key: ValueKey('codex-unlocks-${building.name}'),
                    art: CodexArt.building(building, size: 34),
                    kicker: context.t('codexResearch:building'),
                    title: s.buildingName(building),
                    onTap: () => codex.open(CodexRef.building(building)),
                  ),
              ],
            ),
          )
        : null;
    final needs = facts.needs.isNotEmpty
        ? CodexBlock(context.t('codexResearch:needs'), child: Column(children: [for (final t in facts.needs) link(t)]))
        : null;
    final leads = facts.leadsTo.isNotEmpty
        ? CodexBlock(
            context.t('codexResearch:leadsTo'),
            child: Column(children: [for (final t in facts.leadsTo) link(t)]),
          )
        : null;

    return PlacesPage(
      wide: codex.wide,
      head: CodexHero(
        wide: codex.wide,
        art: (size) => Icon(Icons.science_outlined, color: HudStyle.gold, size: size * 0.6),
        title: entry.title,
        pills: [CodexPill(s.era(tech.era)), CodexPill(context.t('codexResearch:branch.${tech.branch.name}'))],
        status: status,
        text: entry.text,
      ),
      main: [?needs, ?leads],
      side: [cost, ?unlocks, ?keyTech],
      // On a phone the price and what it brings come first.
      narrow: [
        cost,
        ?unlocks,
        ?needs,
        ?leads,
        ?keyTech,
      ],
    );
  }
}
