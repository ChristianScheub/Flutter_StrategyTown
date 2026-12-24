// The page of one scenario.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../l10n/app_texts.dart';
import '../../../l10n/engine_texts.dart';
import '../../../services/map_assets.dart';
import '../../hud/hud_style.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';
import 'places_map.dart';
import 'places_widgets.dart';

class ScenarioPage extends StatelessWidget {
  final CodexContext codex;
  final CodexEntry entry;
  final Scenario scenario;

  const ScenarioPage({super.key, required this.codex, required this.entry, required this.scenario});

  /// How many sides [start] has (0 while its layer is not loaded).
  int _sides(SiteStart start) =>
      start.factions?.length ??
      (Maps.isBuiltInLayer(start.regions) ? Maps.layerOf(start.regions).regions.length : 0);

  @override
  Widget build(BuildContext context) {
    final start = scenario.start;
    if (start is! SiteStart) return CodexEntryPage(context: codex, entry: entry);
    final head = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(entry.title,
          style: TextStyle(color: HudStyle.gold, fontSize: codex.wide ? 26 : 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      PlacesText(entry.text),
      const SizedBox(height: 12),
      ScenarioMap(start: start, height: codex.wide ? 340 : 240),
      const SizedBox(height: 4),
      PlacesText(
          context.t(_sides(start) > mapMostSidesWithCities
              ? 'codexScenarios:mapHintCapitals'
              : 'codexScenarios:mapHint'),
          muted: true),
    ]);
    // A built-in layer is there at once; one from a file once the map above
    // has loaded it.
    return FutureBuilder<void>(
      future: Maps.ensureLoaded(start.mapId, layerId: start.regions, loader: loadMapAsset),
      builder: (context, loaded) {
        if (loaded.connectionState != ConnectionState.done || loaded.hasError) return head;
        return _page(context, head, start, Maps.layerOf(start.regions));
      },
    );
  }

  Widget _page(BuildContext context, Widget head, SiteStart start, RegionLayer layer) {
    final factions = CodexScenarios.factionsOf(start, layer);
    final era = CodexScenarios.startEra(scenario);
    final counts = [for (final f in factions) f.cities]..sort();
    final names = {for (final f in factions) f.faction.id: scenario.factionNameIn(context, f.faction)};
    String list(List<String> ids, String separator) => ids.map((id) => names[id] ?? id).join(separator);
    final ahead = [for (final f in factions) if (f.faction.profile.era != null && f.faction.profile.era != era) f.faction];
    final nouns = scenario.factionNounIn(context, factions.length);

    return PlacesPage(
      wide: codex.wide,
      head: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        const SizedBox(height: 10),
        CodexStatGrid(columns: 3, stats: [
          (Icons.flag_outlined, '${factions.length}', nouns[0].toUpperCase() + nouns.substring(1)),
          (
            Icons.location_city_outlined,
            counts.first == counts.last ? '${counts.first}' : '${counts.first}–${counts.last}',
            context.t('codexScenarios:citiesEach'),
          ),
          (Icons.history_edu_outlined, EraRules.romanOf(era), context.t('codexScenarios:startEra')),
        ]),
      ]),
      main: [
        CodexBlock(
          context.t('codexScenarios:sides'),
          child: LayoutBuilder(builder: (context, box) {
            final columns = box.maxWidth >= 330 ? 2 : 1;
            final width = (box.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(spacing: 10, runSpacing: 8, children: [
              for (final (i, f) in factions.indexed)
                SizedBox(
                  width: width,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(top: 3),
                      decoration:
                          BoxDecoration(color: factionColour(f.faction, i), borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(names[f.faction.id]!,
                            style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
                        Text(context.t('codexScenarios:cities', count: f.cities),
                            style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
                      ]),
                    ),
                  ]),
                ),
            ]);
          }),
        ),
      ],
      side: [
        if (scenario.alliances.isNotEmpty || scenario.wars.isNotEmpty || ahead.isNotEmpty)
          CodexBlock(
            context.t('codexScenarios:atStart'),
            child: Column(children: [
              for (final a in scenario.alliances)
                PlacesFact(Icons.handshake_outlined, context.t('codexScenarios:alliance', args: {'names': list(a.members, context.t('codexScenarios:listSeparator'))}),
                    tone: HudStyle.good),
              for (final w in scenario.wars)
                PlacesFact(Icons.local_fire_department_outlined,
                    context.t('codexScenarios:war', args: {'names': list(w.members, ' ${context.t('codexScenarios:against')} ')}),
                    tone: HudStyle.bad),
              for (final f in ahead)
                PlacesFact(
                    Icons.history_edu_outlined,
                    context.t('codexScenarios:otherEra',
                        args: {'name': names[f.id]!, 'era': codex.strings.era(f.profile.era!)})),
            ]),
          ),
      ],
    );
  }
}
