import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

/// A stand-in for the game screen: one game state, commands through the
/// executor, and every change handed to the runner as the screen's listener
/// does.
class FakeGame {
  GameState state;
  final List<GameCommand> given = [];
  final List<AutoNotice> told = [];
  late final AutoHarvestRunner runner;
  bool Function(GameCommand)? refuse;

  FakeGame(this.state) {
    runner = AutoHarvestRunner(read: () => state, dispatch: _dispatch, schedule: (f) => f())
      ..onNotices = told.addAll;
  }

  ActionResult _dispatch(GameCommand c) {
    if (refuse?.call(c) ?? false) return ActionResult.fail(state, ActionError.noPath);
    final r = executeCommand(state, c);
    if (r.ok) {
      given.add(c);
      set(r.state);
    }
    return r;
  }

  void set(GameState next) {
    final before = state;
    state = next;
    autoHarvestOnGameChanged(runner, before, next);
  }

  /// The player gives a command by hand.
  void byHand(GameCommand c) {
    final r = executeCommand(state, c);
    expect(r.ok, isTrue, reason: '$c: ${r.error}');
    set(r.state);
  }

  /// Ends the round (no AI moves here: the AI player has only a settler).
  void endTurn() => set(TurnService.finishRound(state));

  Unit unit(String id) => GameState.unitById(state.units, id)!;
}

void main() {
  test('switching the order on starts at once with the actions left', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 2);
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    expect(g.runner.setOrder('lj', ResourceType.wood), isTrue);
    expect(g.given.length, 2);
    expect(g.given, everyElement(isA<Harvest>()));
    expect(g.unit('lj').actionsLeft, 0);
    expect(g.runner.hasOrder('lj'), isTrue, reason: 'its own commands do not cancel the order');
  });

  test('every new turn the unit works by itself until the forest is gone, then walks on', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    // 40 wood = 8 harvests of 5: two turns; the next forest is 3 steps away.
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 40), forest(5, 8, 100)]), [lj]));
    g.runner.setOrder('lj', ResourceType.wood);
    expect(g.given, isEmpty);
    g.endTurn();
    expect(g.given.length, 4);
    g.endTurn();
    expect(g.given.length, 8);
    expect(g.state.map.getTile(const Position(x: 5, y: 5)).resourceAmount, 0);
    g.endTurn();
    // Walked 3 steps and harvested with the action left.
    expect(g.given.skip(8).map((c) => c.runtimeType).toList(), [MoveUnit, Harvest]);
    expect(g.unit('lj').position, const Position(x: 5, y: 8));
    expect(g.told.last.kind, AutoNoticeKind.walking);
    expect(g.runner.hasOrder('lj'), isTrue);
  });

  test('a manual move cancels the order', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    g.runner.setOrder('lj', ResourceType.wood);
    g.state = g.state.copyWith(units: [
      for (final u in g.state.units) u.id == 'lj' ? u.copyWith(actionsLeft: 4) : u,
    ]);
    g.byHand(const MoveUnit('player', 'lj', Position(x: 6, y: 5)));
    expect(g.runner.hasOrder('lj'), isFalse);
    expect(g.told.single.kind, AutoNoticeKind.cancelled);
    g.endTurn();
    expect(g.given, isEmpty, reason: 'no order, no commands');
  });

  test('a manual harvest counts as manual control as well', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    g.runner.setOrder('lj', ResourceType.wood);
    g.state = g.state.copyWith(units: [
      for (final u in g.state.units) u.id == 'lj' ? u.copyWith(actionsLeft: 4) : u,
    ]);
    g.byHand(const Harvest('player', 'lj'));
    expect(g.runner.hasOrder('lj'), isFalse);
  });

  test('a unit that dies loses its order', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    g.runner.setOrder('lj', ResourceType.wood);
    g.set(g.state.copyWith(units: g.state.units.where((u) => u.id != 'lj').toList()));
    expect(g.runner.orders, isEmpty);
    expect(g.told.single.kind, AutoNoticeKind.removed);
    expect(g.told.single.text, 'Lumberjack lost: auto-harvest removed');
  });

  test('a captured unit loses its order', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    g.runner.setOrder('lj', ResourceType.wood);
    g.set(g.state.copyWith(units: [
      for (final u in g.state.units) u.id == 'lj' ? u.copyWith(ownerID: 'ai_player') : u,
    ]));
    expect(g.runner.orders, isEmpty);
    g.endTurn();
    expect(g.given, isEmpty);
  });

  test('an enemy close by pauses the order for the turn; it goes on when the enemy is gone', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final enemy = unitAt(UnitType.archer, 7, 5, owner: 'ai_player', id: 'e');
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj, enemy], war: true));
    g.runner.setOrder('lj', ResourceType.wood);
    g.endTurn();
    expect(g.given, isEmpty);
    expect(g.told.last.text, 'Lumberjack waits this round: enemy near. Auto-harvest stays on.');
    expect(g.runner.hasOrder('lj'), isTrue);
    g.set(g.state.copyWith(units: g.state.units.where((u) => u.id != 'e').toList()));
    g.endTurn();
    expect(g.given.length, 4);
  });

  test('a refused command drops the rest of that unit\'s steps but keeps the order', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    g.runner.setOrder('lj', ResourceType.wood);
    g.refuse = (c) => true;
    g.endTurn();
    expect(g.given, isEmpty);
    expect(g.runner.hasOrder('lj'), isTrue);
    g.refuse = null;
    g.endTurn();
    expect(g.given.length, 4);
  });

  test('nothing is done while an AI player is the current player, nor for its units', () {
    final mine = unitAt(UnitType.lumberjack, 5, 5, id: 'mine');
    final theirs = unitAt(UnitType.lumberjack, 15, 15, owner: 'ai_player', id: 'theirs');
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100), forest(15, 15, 100)]), [mine, theirs]));
    expect(g.runner.setOrder('theirs', ResourceType.wood), isFalse);
    g.state = g.state.switchToPlayer('ai_player');
    expect(g.runner.setOrder('mine', ResourceType.wood), isFalse, reason: 'only for the player to move');
    g.state = g.state.switchToPlayer('player');
    expect(g.runner.setOrder('mine', ResourceType.wood), isTrue);
    g.set(g.state.switchToPlayer('ai_player'));
    g.endTurn();
    expect(g.given.where((c) => c.playerId != 'player'), isEmpty);
    expect(g.unit('theirs').actionsLeft, g.unit('theirs').maxActions);
  });

  test('a new game forgets the orders', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final g = FakeGame(world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    g.runner.setOrder('lj', ResourceType.wood);
    g.set(world(TileMap(seed: 99), [unitAt(UnitType.lumberjack, 5, 5, id: 'lj')]).copyWith(turn: 1));
    expect(g.runner.orders, isEmpty);
  });

  test('through the game controller: end turn makes the unit harvest, as the buttons would', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    container.read(gameStateProvider.notifier).loadGameState(
        world(testMap(tiles: [forest(5, 5, 100)]), [lj]));
    final runner = container.read(autoHarvestProvider);
    container.listen<GameState>(gameStateProvider, (before, next) => autoHarvestOnGameChanged(runner, before, next));
    expect(runner.setOrder('lj', ResourceType.wood), isTrue);
    final wood = container.read(gameStateProvider).getPlayerResources('player').getAmount(ResourceType.wood);
    container.read(gameControllerProvider).endTurn();
    return Future<void>.delayed(Duration.zero, () {
      final s = container.read(gameStateProvider);
      final unit = GameState.unitById(s.units, 'lj')!;
      expect(unit.actionsLeft, 0);
      expect(s.map.getTile(const Position(x: 5, y: 5)).resourceAmount, 100 - 5 * unit.maxActions);
      expect(s.getPlayerResources('player').getAmount(ResourceType.wood), greaterThan(wood));
      expect(runner.hasOrder('lj'), isTrue);
    });
  });
}
