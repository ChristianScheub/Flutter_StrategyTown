import 'package:flutter_city_frontend/providers/scenario_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// The providers that tell the display which scenario runs and how its factions look.
void main() {
  setUp(() => GameRng.seed(5));

  ProviderContainer container({List<Override> overrides = const []}) {
    final c = ProviderContainer(overrides: overrides);
    addTearDown(c.dispose);
    return c;
  }

  void startEurope(ProviderContainer c, {String nation = 'DEU'}) {
    final outcome = c.read(gameStarterProvider).startNow(europe2020, GameSetup(scenario: 'europe', nation: nation, levels: const ['easy']));
    expect(outcome, isA<GameStarted>());
  }

  void startFree(ProviderContainer c) =>
      expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['easy'])), isTrue);

  test('the catalog is the catalog of the game', () {
    expect(container().read(scenarioCatalogProvider), ScenarioCatalog.all);
  });

  group('activeScenarioProvider', () {
    test('is nothing in a free game and the scenario in a scenario game', () {
      final c = container();
      startFree(c);
      expect(c.read(activeScenarioProvider), isNull);
      startEurope(c);
      expect(c.read(activeScenarioProvider), same(europe2020));
    });

    test('is told only when the scenario changes, not with a round or a command', () async {
      final c = container();
      startEurope(c);
      final told = <Scenario?>[];
      c.listen(activeScenarioProvider, (_, next) => told.add(next));
      c.read(gameControllerProvider).endTurn();
      c.read(gameControllerProvider).endTurn();
      expect(c.read(gameStateProvider).turn, 3);
      await c.pump();
      expect(told, isEmpty);
      startFree(c);
      await c.pump();
      expect(told, [null]);
    });

    test('follows the catalog: with another catalog a game of an unknown scenario has none', () {
      final c = container(overrides: [scenarioCatalogProvider.overrideWithValue(const [])]);
      startEurope(c);
      expect(c.read(activeScenarioProvider), isNull);
      expect(c.read(factionViewProvider), isNull);
    });
  });

  group('factionViewProvider', () {
    test('is nothing in a free game', () {
      final c = container();
      startFree(c);
      expect(c.read(factionViewProvider), isNull);
    });

    test('shows the factions of the scenario with the faction the player plays', () {
      final c = container();
      startEurope(c, nation: 'FRA');
      final view = c.read(factionViewProvider)!;
      expect(view.own, view.tables.indexOf('FRA'));
      expect(view.nameOf(view.own!), 'France');
      expect(view.length, greaterThan(30));
    });

    test('is told when a count changes, not with every round', () async {
      final c = container();
      startEurope(c);
      final told = <Object?>[];
      c.listen(factionViewProvider, (_, next) => told.add(next));
      c.read(gameControllerProvider).endTurn();
      await c.pump();
      expect(told, isEmpty, reason: 'a round that changes no city count says nothing new');
      // A city lost: the count of its faction goes down.
      final state = c.read(gameStateProvider);
      final view = c.read(factionViewProvider)!;
      final other = view.players.firstWhere((p) => p != null && p != state.currentPlayerId)!;
      final city = state.buildings.firstWhere((b) => b.ownerID == other && b.type == BuildingType.cityCenter);
      c.read(gameStateProvider.notifier).updateState(state.copyWith(buildings: state.buildings.where((b) => b.id != city.id).toList()));
      await c.pump();
      expect(told, hasLength(1));
      expect(c.read(factionViewProvider)!.cities[view.players.indexOf(other)], view.cities[view.players.indexOf(other)] - 1);
    });
  });

  group('factionTablesProvider', () {
    test('is made once for a scenario and is nothing for an unknown one', () {
      final c = container();
      startEurope(c);
      final key = (europe2020.id, Maps.europeModern);
      final tables = c.read(factionTablesProvider(key));
      expect(tables, isNotNull);
      expect(c.read(factionTablesProvider(key)), same(tables));
      expect(c.read(factionTablesProvider(('no_such_scenario', Maps.europeModern))), isNull);
      expect(c.read(factionTablesProvider((europe2020.id, 'no_such_layer'))), isNull, reason: 'a layer that is not loaded gives no tables');
    });
  });
}
