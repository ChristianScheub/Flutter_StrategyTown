import 'dart:convert';

import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/save_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_world.dart';

void main() {
  late GameState game;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    SaveGameService.pendingExplored = null;
    AutoHarvestSave.ordersToSave = null;
    AutoHarvestSave.pendingOrders = null;
    game = world(testMap(tiles: [forest(5, 5, 100), stone(8, 8, 30)]), [
      unitAt(UnitType.lumberjack, 5, 5, id: 'lj'),
      unitAt(UnitType.miner, 8, 8, id: 'm'),
      unitAt(UnitType.farmer, 9, 9, id: 'f'),
    ]);
  });

  AutoHarvestRunner runnerOn(GameState Function() read) =>
      AutoHarvestRunner(read: read, dispatch: (c) => executeCommand(read(), c), schedule: (f) => f());

  Future<String> onlySaveKey() async => (await SaveGameService.getSaveList()).single['key'] as String;

  test('orders survive saving and loading; stale ids are dropped', () async {
    AutoHarvestSave.ordersToSave = () => {
          'lj': const AutoOrder(ResourceType.wood),
          'm': const AutoOrder(ResourceType.iron),
          'ghost': const AutoOrder(ResourceType.food), // a unit that is not in the game
        };
    expect(await SaveGameService.saveGame(game, name: 'a'), isTrue);
    final key = await onlySaveKey();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AutoHarvestSave.keyFor(key)), isNotNull);

    final loaded = await SaveGameService.loadGame(key);
    expect(loaded, isNotNull);
    expect(AutoHarvestSave.pendingOrders, {
      'lj': const AutoOrder(ResourceType.wood),
      'm': const AutoOrder(ResourceType.iron),
      'ghost': const AutoOrder(ResourceType.food),
    });

    // The game screen hands the loaded game to the runner.
    final runner = runnerOn(() => loaded!);
    runner.clearAll();
    autoHarvestOnGameChanged(runner, game, loaded!);
    expect(runner.orders, {
      'lj': const AutoOrder(ResourceType.wood),
      'm': const AutoOrder(ResourceType.iron),
    });
    expect(AutoHarvestSave.pendingOrders, isNull, reason: 'taken over once');
  });

  test('a save without orders is stored exactly as before, with no extra entry', () async {
    AutoHarvestSave.ordersToSave = () => const {};
    expect(await SaveGameService.saveGame(game, name: 'plain'), isTrue);
    final key = await onlySaveKey();
    final prefs = await SharedPreferences.getInstance();
    expect(SaveCodec.unpack(prefs.getString(key)!), jsonEncode(game.toJson()));
    expect(prefs.getKeys().where((k) => k.startsWith(AutoHarvestSave.keyPrefix)), isEmpty);
  });

  test('an old save without orders loads unchanged, and with no orders', () async {
    // Written the way the app saved before auto-harvest existed.
    const key = 'game_save_1700000000000';
    SharedPreferences.setMockInitialValues({
      key: jsonEncode(game.toJson()),
      'game_save_list': [jsonEncode({'key': key, 'name': 'old', 'timestamp': '2025-01-01T00:00:00.000'})],
    });
    final loaded = await SaveGameService.loadGame(key);
    expect(loaded, isNotNull);
    expect(jsonEncode(loaded!.toJson()), jsonEncode(GameState.fromJson(game.toJson()).toJson()));
    expect(AutoHarvestSave.pendingOrders, isEmpty);

    // Orders of the game played before are not carried into the loaded one.
    final runner = runnerOn(() => loaded);
    runner.restore({'lj': const AutoOrder(ResourceType.wood)}, loaded);
    expect(runner.orders, isNotEmpty);
    autoHarvestOnGameChanged(runner, game, loaded);
    expect(runner.orders, isEmpty);
  });

  test('deleting a save deletes its orders', () async {
    AutoHarvestSave.ordersToSave = () => {'f': const AutoOrder(ResourceType.food)};
    await SaveGameService.saveGame(game, name: 'x');
    final key = await onlySaveKey();
    await SaveGameService.deleteSave(key);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AutoHarvestSave.keyFor(key)), isNull);
  });

  test('unreadable orders are dropped; the game still loads', () async {
    AutoHarvestSave.ordersToSave = () => {'lj': const AutoOrder(ResourceType.wood)};
    await SaveGameService.saveGame(game, name: 'x');
    final key = await onlySaveKey();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AutoHarvestSave.keyFor(key), '{not json');
    expect(await SaveGameService.loadGame(key), isNotNull);
    expect(AutoHarvestSave.pendingOrders, isEmpty);
    expect(AutoOrder.decodeAll({'a': {'resource': 'gold'}, 'b': {'resource': 'stone'}}),
        {'b': const AutoOrder(ResourceType.stone)});
  });
}
