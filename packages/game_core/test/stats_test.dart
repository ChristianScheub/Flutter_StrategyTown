import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, Position p, String owner) => UnitFactory.createUnit(t, p, ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> buildings = const []}) {
  final players = PlayerManager.empty().addAIPlayer(name: 'One', id: 'p1').addAIPlayer(name: 'Two', id: 'p2');
  return GameState.empty()
      .copyWith(playerManager: players, units: units, buildings: buildings)
      .withEveryoneAtWar();
}

void main() {
  CentralAi.install();
  setUp(() => GameRng.seed(1));

  group('statistics', () {
    test('a city, its buildings and the army are counted in their parts', () {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'p1');
      final farm = Building.create(BuildingType.farm, pos(1, 0), ownerID: 'p1');
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 1), ownerID: 'p1');
      final soldier = unit(UnitType.soldierTroop, pos(2, 0), 'p1');
      final settler = unit(UnitType.settler, pos(2, 1), 'p1');
      final s = StatsService.of(
          world(units: [soldier, settler], buildings: [city, farm, tower]), 'p1');

      expect(s.cities, 1);
      expect(s.buildings, 2, reason: 'the city center is counted as a city, not a building');
      expect(s.buildingsIn(BuildingGroup.production), 1);
      expect(s.buildingsIn(BuildingGroup.military), 1);
      expect(s.militaryUnits, 1);
      expect(s.civilians, 1);
      expect(s.production[ResourceType.food], greaterThan(0));
      expect(s.score[ScoreCategory.cities], StatsService.pointsPerCity);
      expect(s.score[ScoreCategory.buildings],
          farm.level * StatsService.pointsPerBuildingLevel + tower.level * StatsService.pointsPerDefenceLevel);
      expect(s.score[ScoreCategory.military], s.armyStrength ~/ 10);
      expect(s.total, s.score.values.reduce((a, b) => a + b));
    });

    test('what was counted at the end of a round is what a fresh count of the new state gives', () {
      final state = world(units: [unit(UnitType.soldierTroop, pos(2, 0), 'p1')], buildings: [
        Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'p1'),
        Building.create(BuildingType.farm, pos(1, 0), ownerID: 'p1'),
      ]);
      final ended = TurnService.withRoundStats(state, 1);
      final ids = ended.playerManager.playerIds;
      // A copy is another state, so it is counted anew.
      final fresh = ended.copyWith();
      for (final id in ids) {
        final kept = StatsService.of(ended, id), again = StatsService.of(fresh, id);
        expect(identical(kept, StatsService.of(state, id)), isTrue);
        expect((kept.total, kept.armyStrength, kept.totalProduction, kept.cities),
            (again.total, again.armyStrength, again.totalProduction, again.cities));
      }
    });

    test('a lost city takes its points with it', () {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'p1');
      final before = StatsService.of(world(buildings: [city]), 'p1').total;
      final taken = world(buildings: [city.copyWith(ownerID: 'p2')]);
      expect(StatsService.of(taken, 'p1').total, lessThan(before));
      expect(StatsService.of(taken, 'p2').score[ScoreCategory.cities], StatsService.pointsPerCity);
    });

    test('a kill gives glory and counts as a kill and a loss', () {
      final dead = unit(UnitType.soldierTroop, pos(1, 0), 'p2');
      final s = ScoreService.handleUnitKill(world(units: [dead]), dead, 'p1');
      expect(s.playerManager.getPlayer('p1')!.kills, 1);
      expect(s.playerManager.getPlayer('p1')!.glory, ScoreService.unitKillPoints);
      expect(s.playerManager.getPlayer('p2')!.losses, 1);
      expect(s.playerManager.getPlayer('p2')!.glory, 0, reason: 'a loss costs points through the snapshot only');
      final back = Player.fromJson(jsonDecode(jsonEncode(s.playerManager.getPlayer('p1')!.toJson())));
      expect(back.kills, 1);
      expect(back.glory, ScoreService.unitKillPoints);
    });

    test('points of the old event score in a save do not count', () {
      final old = Player.fromJson({'id': 'p1', 'name': 'One', 'type': 'ai', 'points': 1500});
      final state = world().copyWith(playerManager: world().playerManager.updatePlayer(old));
      expect(StatsService.of(state, 'p1').score[ScoreCategory.military], 0);
    });

    test('players with the same value share a place', () {
      expect(placesOf([30, 10, 30, 0]), [1, 3, 1, 4]);
    });

    test('the ranking and the points shown come from the snapshot', () {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'p2');
      final state = world(buildings: [city], units: [unit(UnitType.settler, pos(3, 3), 'p1')]);
      expect(StatsService.ranking(state).first.playerId, 'p2');
      expect(ScoreService.getPlayerRanking(state).first.key, 'p2');
      expect(ScoreService.getPlayerPoints(state, 'p2'), StatsService.of(state, 'p2').total);
    });

    test('every round adds a line to the history, saved with the game but not in the checksum', () {
      CentralPlayers.verbose = false;
      GameRng.seed(4);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2);
      final notifier = c.read(gameStateProvider.notifier);
      for (var i = 0; i < 12; i++) {
        notifier.nextTurn();
      }
      final state = c.read(gameStateProvider);
      expect(state.history, hasLength(12));
      expect(state.history.first.round, 1);
      expect(state.history.last.round, 12);
      for (final id in state.history.last.players.keys) {
        expect(state.history.last.players[id]!.score, StatsService.of(state, id).total);
      }

      final loaded = GameState.fromJson(jsonDecode(jsonEncode(state.toJson())));
      expect(loaded.history, state.history);
      expect(GameRecorder.checksum(state.copyWith(history: const [])), GameRecorder.checksum(state));
    });
  });
}
