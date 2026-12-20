import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../ui3d/hud/faction_view.dart';

/// The scenarios of the game, in the order of the menu. A test overrides it with its own list (a fixture scenario).
final scenarioCatalogProvider = Provider<List<Scenario>>((ref) => ScenarioCatalog.all);

/// The scenario of the running game (null: a free game). It watches the id only, so a round or a command does not
/// rebuild what depends on it.
final activeScenarioProvider = Provider<Scenario?>((ref) {
  final id = ref.watch(gameStateProvider.select((s) => s.scenario?.id));
  if (id == null) return null;
  for (final s in ref.watch(scenarioCatalogProvider)) {
    if (s.id == id) return s;
  }
  return null;
});

/// What the display knows of the factions of a scenario that never changes while it is played (who owns which tile, the
/// colours, where the names are written), made once for each scenario on each region layer that is played (the key is the
/// scenario id and the id of the layer the game names). Nothing for a scenario that is not in the catalog or a layer that
/// is not loaded.
final factionTablesProvider = Provider.family<FactionTables?, (String, String)>((ref, key) {
  final (scenarioId, regions) = key;
  final scenario = ref.watch(scenarioCatalogProvider).where((s) => s.id == scenarioId).firstOrNull;
  if (scenario == null || scenario.start is! SiteStart) return null;
  try {
    return FactionTables.of(scenario, Maps.layerOf(regions));
  } on MapNotLoadedError {
    return null;
  }
});

/// The factions of the running game as the display shows them (null: a game without a scenario). It changes when a
/// count does (the cities of a faction, who is out), not with every command.
final factionViewProvider = Provider<FactionView?>((ref) {
  final scenario = ref.watch(activeScenarioProvider);
  final regions = ref.watch(gameStateProvider.select((s) => s.scenario?.regions));
  if (scenario == null || regions == null) return null;
  return FactionView.of(ref.watch(gameStateProvider), ref.watch(factionTablesProvider((scenario.id, regions))));
});
