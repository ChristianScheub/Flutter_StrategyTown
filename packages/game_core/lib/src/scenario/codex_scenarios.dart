/// What the scenario pages of the encyclopedia show. It stands with the scenario
/// kit: the engine below never imports it.
library;

import 'package:game_world/game_world.dart' show RegionLayer, RegionSite;

import 'faction.dart';
import 'scenario.dart';

/// One side of a scenario as it starts.
class FactionStart {
  final Faction faction;

  /// Cities at the start, the capital included.
  final int cities;

  /// The places of its cities on the map, the capital first. A start may move a city that cannot stand exactly there.
  final List<RegionSite> sites;

  const FactionStart(this.faction, this.cities, this.sites);
}

abstract final class CodexScenarios {
  /// The sides of [start] on [layer], in the order of the scenario.
  static List<FactionStart> factionsOf(SiteStart start, RegionLayer layer) => [
        for (final f in start.factionsOn(layer))
          () {
            final cities = 1 + start.citiesBesideCapital(f, layer);
            final sites = [
              for (final id in f.regions)
                if (layer.indexOf(id) >= 0) ...layer.regions[layer.indexOf(id)].sites,
            ];
            return FactionStart(f, cities, sites.take(cities).toList());
          }(),
      ];

  /// The era the factions start in that have none of their own.
  static int startEra(Scenario scenario) => scenario.profile.era ?? 1;
}
