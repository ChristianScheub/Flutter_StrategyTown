import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// A human who hands their side to the computer logic: the same agent as the
/// computer players, started for the human's id.
(GameState, int) playHandedOver({required int seed, int rounds = 25, String level = 'hardRules', String? doctrine}) {
  CentralPlayers.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  final ok = c.read(initGameForGuiServiceProvider).initSinglePlayerGame(
      setup: const GameSetup(levels: ['easy'], distance: StartDistance.near));
  expect(ok, isTrue);
  final ctl = c.read(gameControllerProvider);
  final me = c.read(gameStateProvider).currentPlayerId;
  expect(c.read(gameStateProvider).isHumanPlayer(me), isTrue);
  for (var i = 0; i < rounds && !c.read(gameStateProvider).isGameOver; i++) {
    expect(ctl.playSide(me, level, doctrine: doctrine), isTrue);
    ctl.endTurn();
  }
  final end = c.read(gameStateProvider);
  final mine = end.buildings.where((b) => b.ownerID == me).length + end.units.where((u) => u.ownerID == me).length;
  c.dispose();
  return (end, mine);
}

void main() {
  CentralAi.install();
  test('a handed-over human side grows: cities, buildings and units appear', () {
    final (end, mine) = playHandedOver(seed: 4);
    final me = end.playerManager.playerIds.firstWhere((id) => end.isHumanPlayer(id));
    final cities = end.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter).length;
    expect(cities, greaterThanOrEqualTo(1));
    expect(mine, greaterThan(4));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the same seed gives the same game (the handed-over side is deterministic)', () {
    final a = playHandedOver(seed: 4, rounds: 15);
    final b = playHandedOver(seed: 4, rounds: 15);
    expect(a.$2, b.$2);
    expect(a.$1.turn, b.$1.turn);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('unknown or unavailable levels are refused; a doctrine is accepted', () {
    CentralPlayers.verbose = false;
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(initGameForGuiServiceProvider).initSinglePlayerGame();
    final ctl = c.read(gameControllerProvider);
    final me = c.read(gameStateProvider).currentPlayerId;
    expect(ctl.playSide(me, 'nope'), isFalse);
    expect(ctl.playSide(me, 'easy', doctrine: 'turtle'), isTrue);
    ctl.releaseSide(me);
  });
}
