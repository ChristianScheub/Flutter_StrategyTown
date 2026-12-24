import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// 48 x 48 of grass with [places] as starts, and wood, stone, wheat and iron beside each; [change] draws over it.
DrawnMap _map({List<(int, int)> places = const [(-12, 0), (12, 0)], Map<(int, int), String> change = const {}}) {
  final rows = [for (var y = 0; y < 48; y++) List.filled(48, '.')];
  for (final (x, y) in places) {
    for (final (dx, tile) in const [(-3, 'f'), (-4, 's'), (3, 'w'), (4, 'I')]) {
      rows[y + 24][(x + 24 + dx).clamp(0, 47)] = tile;
    }
  }
  change.forEach((at, tile) => rows[at.$2 + 24][at.$1 + 24] = tile);
  return DrawnMap(name: 'Test', rows: [for (final r in rows) r.join()], starts: places);
}

List<MapIssueKind> _kinds(DrawnMap map) => [for (final i in MapCheck.check(map)) i.kind];

(GameStarter, ProviderContainer) _starter() {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return (container.read(gameStarterProvider), container);
}

CirclePlan _plan(DrawnMap map, {GameSetup setup = const GameSetup()}) =>
    CirclePlan.free(setup, defaultProfile: AiDifficulty.easy.profile, drawn: map);

void main() {
  group('the check of a map', () {
    test('finds nothing wrong with a fair map', () {
      expect(MapCheck.check(_map()), isEmpty);
      expect(MapCheck.isPlayable(_map()), isTrue);
    });

    test('names each thing that stops a game, with its start and the other one', () {
      expect(_kinds(_map(places: const [(-12, 0)])), contains(MapIssueKind.tooFewStarts));
      expect(_kinds(_map(change: {(-12, 0): 'f'})), contains(MapIssueKind.startNotFree));
      expect(_kinds(_map(change: {(12, 0): '~'})), contains(MapIssueKind.startNotFree));
      expect(
          _kinds(_map(change: {
            for (final at in const [(-13, -1), (-12, -1), (-11, -1), (-13, 0), (-11, 0)]) at: '~'
          })),
          contains(MapIssueKind.startHemmedIn));
      final cut = MapCheck.check(_map(change: {for (var y = -24; y < 24; y++) (0, y): '~'}));
      final issue = cut.singleWhere((i) => i.kind == MapIssueKind.startCutOff);
      expect((issue.start, issue.other, issue.at), (1, 0, Position(x: 12, y: 0)));
      expect(_kinds(_map(places: const [(-4, 0), (4, 0)])), contains(MapIssueKind.startsTooClose));
      expect(MapCheck.isPlayable(_map(places: const [(-4, 0), (4, 0)])), isFalse);
    });

    test('warns without stopping the game', () {
      final near = _map(places: const [(-7, 0), (7, 0)]);
      expect(_kinds(near), [MapIssueKind.startsNear]);
      expect(MapCheck.isPlayable(near), isTrue);
      final bare = DrawnMap(name: 'Bare', rows: [for (var y = 0; y < 48; y++) '.' * 48], starts: const [(-12, 0), (12, 0)]);
      expect(_kinds(bare), [
        for (final k in const [MapIssueKind.noWood, MapIssueKind.noStone, MapIssueKind.noFood, MapIssueKind.noIron]) ...[k, k]
      ]);
      expect(MapCheck.isPlayable(bare), isTrue);
    });

    test('warns of little land', () {
      // An island of 20 x 20 with both starts.
      final rows = [for (var y = 0; y < 48; y++) y >= 14 && y < 34 ? '~' * 14 + '.' * 20 + '~' * 14 : '~' * 48];
      expect(_kinds(DrawnMap(name: 'Small', rows: rows, starts: const [(-6, 0), (6, 0)])), contains(MapIssueKind.littleLand));
    });

    test('passes every shaped map', () {
      for (final shape in MapShape.values) {
        for (var ends = 0; ends < 8; ends++) {
          for (final places in [2, 9]) {
            final map = MapShapes.generate(
                MapRecipe(shape: shape, seed: ends * 31 + places, water: ends & 1 == 0 ? 0 : 100, forest: ends & 2 == 0 ? 0 : 100, mountains: ends & 4 == 0 ? 0 : 100),
                places: places);
            expect(MapCheck.check(map).where((i) => i.kind.blocking), isEmpty, reason: '$shape $ends $places');
          }
        }
      }
    });
  });

  group('a game on a drawn map', () {
    test('puts one settler of each player on the places in order, the human first', () {
      final (starter, container) = _starter();
      final outcome = starter.startPlan(_plan(_map()));
      expect(outcome, isA<GameStarted>());
      expect((outcome as GameStarted).focus, Position(x: -12, y: 0));
      final state = container.read(gameStateProvider);
      expect(state.map.drawn!.id, _map().id);
      expect(state.scenario, isNull, reason: 'it is a free game');
      expect(state.cameraPosition, Position(x: -12, y: 0));
      final settlers = {for (final u in state.units) u.ownerID: u.position};
      expect(settlers, {'human_player_1': Position(x: -12, y: 0), 'ai_player_1': Position(x: 12, y: 0)});
    });

    test('uses as many places as there are players', () {
      final (starter, container) = _starter();
      final map = _map(places: const [(-14, -10), (14, -10), (0, 14)]);
      expect(starter.startPlan(_plan(map, setup: const GameSetup(levels: ['easy']))), isA<GameStarted>());
      expect(container.read(gameStateProvider).units.map((u) => u.position), [Position(x: -14, y: -10), Position(x: 14, y: -10)]);
    });

    test('does not start with more players than places, or on a map that cannot be played', () {
      final (starter, container) = _starter();
      final before = container.read(gameStateProvider);
      expect(starter.startPlan(_plan(_map(), setup: const GameSetup(levels: ['easy', 'easy']))), isA<StartFailed>());
      expect(starter.startPlan(_plan(_map(places: const [(-4, 0), (4, 0)]))), isA<StartFailed>());
      expect(container.read(gameStateProvider), same(before));
      expect(
          container.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['easy', 'easy']), drawn: _map()),
          isFalse);
    });

    test('lets every player found on its place, whatever city spacing the set-up asks for', () {
      final (starter, container) = _starter();
      final map = _map(places: const [(-6, 0), (6, 0)]);
      expect(starter.startPlan(_plan(map, setup: const GameSetup(citySpacing: CitySpacing.vast))), isA<GameStarted>());
      var state = container.read(gameStateProvider);
      for (final u in state.units) {
        final r = BuildRules.foundCity(state.switchToPlayer(u.ownerID), u.ownerID, u.id);
        expect(r.ok, isTrue, reason: '${u.ownerID}: ${r.error}');
        state = r.state;
      }
    });

    test('is the same start for the same map and world seed, and takes no number from the dice', () {
      String start() {
        GameRng.seed(5);
        final (starter, container) = _starter();
        starter.startPlan(_plan(_map()));
        final json = jsonEncode(container.read(gameStateProvider).toJson());
        GameRng.unseed();
        return json;
      }

      expect(start(), start());
    });

    test('computer players play on it', () {
      TurnOrchestrator.verbose = false;
      GameRng.seed(3);
      final (starter, container) = _starter();
      final map = MapShapes.generate(const MapRecipe(shape: MapShape.lakes, seed: 8), places: 3);
      expect(starter.startPlan(CirclePlan.free(const GameSetup(levels: ['medium', 'medium']), defaultProfile: AiDifficulty.medium.profile, drawn: map)),
          isA<GameStarted>());
      for (var i = 0; i < 25; i++) {
        container.read(gameControllerProvider).endTurn();
      }
      final state = container.read(gameStateProvider);
      for (final ai in ['ai_player_1', 'ai_player_2']) {
        expect(state.buildings.whereType<CityCenter>().where((c) => c.ownerID == ai), isNotEmpty, reason: ai);
      }
      GameRng.unseed();
    }, timeout: const Timeout(Duration(minutes: 4)));
  });
}
