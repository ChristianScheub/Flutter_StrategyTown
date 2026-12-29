import 'dart:math';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/games.dart';

/// [Territory.of] makes a territory from a kept one when the building list differs in a few entries (one added, gone, taken
/// over or grown); it has to answer everything like [Territory.uncached] does.

/// Every answer of [got] is the one of a fresh build of the same state.
void expectSame(Territory got, GameState state, String reason) {
  final want = Territory.uncached(state);
  expect(got.sources, want.sources, reason: reason);
  expect(got.claimedTiles, want.claimedTiles, reason: reason);
  List<String> claimed(Territory t) {
    final out = <String>[];
    t.forEachClaimed((x, y, owner) => out.add('$x,$y:$owner'));
    return out;
  }

  // The same tiles with the same owners, in the same order.
  expect(claimed(got), claimed(want), reason: reason);
  want.forEachClaimed((x, y, _) {
    final p = Position(x: x, y: y);
    expect(got.sourceAt(p), want.sourceAt(p), reason: '$reason tile $x,$y');
    expect(got.claimSourceAt(p), want.claimSourceAt(p), reason: '$reason tile $x,$y');
    expect(got.buildingOwnerIdAt(x, y), want.buildingOwnerIdAt(x, y), reason: '$reason tile $x,$y');
  });
}

const _types = [
  BuildingType.farm,
  BuildingType.mine,
  BuildingType.lumberCamp,
  BuildingType.harbour,
  BuildingType.defensiveTower,
  BuildingType.fortress,
  BuildingType.wall,
  BuildingType.barracks,
];

/// One random step: mostly what a game does to its building list (add, take away, take over, grow, hit), now and then
/// a few at once.
List<Building> _change(Random rng, List<Building> from) {
  final list = [...from];
  String owner() => 'p${rng.nextInt(3)}';
  // A small area, so that claims of many sources overlap and buildings share tiles.
  Building make(BuildingType type) =>
      Building.create(type, Position(x: rng.nextInt(15) - 7, y: rng.nextInt(15) - 7), ownerID: owner());
  int some() => rng.nextInt(list.length);
  for (var n = rng.nextInt(8) == 0 ? 2 + rng.nextInt(4) : 1; n > 0; n--) {
    switch (rng.nextInt(list.length < 8 ? 2 : 8)) {
      case 0 || 1:
        list.add(make(_types[rng.nextInt(_types.length)]));
      case 2 || 6:
        list.removeAt(some());
      case 3:
        final i = some();
        list[i] = list[i].copyWith(ownerID: owner());
      case 4:
        final i = some();
        if (list[i].type != BuildingType.cityCenter) list[i] = list[i].copyWith(level: list[i].level + 1 + rng.nextInt(6));
      case 5:
        final i = some();
        list[i] = list[i].copyWith(currentHealth: 1 + rng.nextInt(50));
      default:
        // Rarely a city: founding one moves cores (a full build).
        if (rng.nextInt(6) == 0) {
          list.add(make(BuildingType.cityCenter));
        } else {
          list.add(make(BuildingType.wall));
        }
    }
  }
  return list;
}

/// Checks the territory before every command (which is the state after the one before).
class _Watch implements GameRecorder {
  var commands = 0;

  @override
  void command(GameState before, GameCommand c, int ids) => expectSame(Territory.of(before), before, 'command ${commands++}');

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('the territory kept for a trial wall is that of a fresh build', () {
    var state = GameState.empty().copyWith(buildings: [
      Building.create(BuildingType.cityCenter, Position(x: 0, y: 0), ownerID: 'p0'),
      Building.create(BuildingType.cityCenter, Position(x: 9, y: 4), ownerID: 'p1'),
      Building.create(BuildingType.defensiveTower, Position(x: -6, y: 2), ownerID: 'p1'),
    ]);
    Territory.of(state);
    for (var x = -8; x <= 8; x += 2) {
      final p = Position(x: x, y: 5);
      final wall = state.copyWith(
        map: state.map.withTile(state.map.getTile(p).copyWith(hasBuilding: true)),
        buildings: [...state.buildings, Wall.create(p, ownerID: 'p0')],
      );
      Territory.keepForWhatIf(wall, state);
      expectSame(Territory.of(wall), wall, 'wall at $x');
      // The game itself still has its own.
      expectSame(Territory.of(state), state, 'after wall at $x');
    }
  });

  setUp(Territory.clearCache);
  tearDown(() => GameRecorder.active = null);

  test('random building lists: every territory answers like a fresh one, and most are made from a kept one', () {
    final grass = GameState.empty().copyWith(map: TileMap(seed: 1));
    var steps = 0;
    final before = Territory.patched;
    for (var seed = 1; seed <= 10; seed++) {
      GameRng.seed(seed);
      Territory.clearCache();
      final rng = Random(seed);
      var list = <Building>[
        // Cities off to the side: most of the area is free for the claims of the others.
        Building.create(BuildingType.cityCenter, Position(x: -12, y: -12), ownerID: 'p0'),
        Building.create(BuildingType.cityCenter, Position(x: 12, y: 12), ownerID: 'p1'),
      ];
      for (var i = 0; i < 80; i++, steps++) {
        list = _change(rng, list);
        final state = grass.copyWith(buildings: list);
        expectSame(Territory.of(state), state, 'seed $seed step $i');
      }
    }
    expect(Territory.patched - before, greaterThan(steps ~/ 2), reason: 'the way under test was not taken');
  });

  for (final fog in [false, true]) {
    test('a game of computer players, fog $fog: the territory after every command equals a fresh one', () {
      final game = startFree(
          setup: GameSetup(levels: const ['hardRules', 'hardRules', 'hardRules'], distance: StartDistance.near, fogOfWar: fog),
          seed: 11);
      final watch = _Watch();
      GameRecorder.active = watch;
      final before = Territory.patched;
      final orchestrator = CentralPlayers();
      for (var round = 0; round < 45 && !game.live.isGameOver; round++) {
        var last = game.live;
        for (final step in orchestrator.runAiPlayersSteps(last)) {
          last = step;
        }
        game.notifier.updateState(TurnService.finishRound(last, recordRound: true));
        expectSame(Territory.of(game.live), game.live, 'round $round');
      }
      expect(watch.commands, greaterThan(200));
      expect(Territory.patched - before, greaterThan(20), reason: 'the way under test was not taken');
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
