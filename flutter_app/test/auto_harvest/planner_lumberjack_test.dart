import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  const wood = AutoOrder(ResourceType.wood);
  Map<String, AutoOrder> orderFor(String id) => {id: wood};

  test('a lumberjack harvests while its forest gives wood', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final s = world(testMap(tiles: [forest(5, 5, 100)]), [lj]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.commands, everyElement(isA<Harvest>()));
    expect(plan.commands.length, lj.maxActions);
    final after = applyAll(s, plan.commands);
    expect(after.map.getTile(const Position(x: 5, y: 5)).resourceAmount, 100 - 5 * lj.maxActions);
    expect(after.getPlayerResources('player').getAmount(ResourceType.wood),
        s.getPlayerResources('player').getAmount(ResourceType.wood) + 5 * lj.maxActions);
    expect(plan.notices, isEmpty);
  });

  test('an emptied forest: the lumberjack walks to the next one and harvests there', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    // 5 wood: one harvest empties it; the next forest is two steps away.
    final s = world(testMap(tiles: [forest(5, 5, 5), forest(7, 5, 100), forest(5, 12, 100)]), [lj]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.steps.map((e) => e.toString()).toList(), [
      'harvest lj',
      'move lj -> (7,5)',
      'harvest lj',
    ]);
    expect(plan.notices.single.kind, AutoNoticeKind.walking);
    expect(plan.notices.single.text, 'Lumberjack: forest empty, walking to the next one');
    // The plan is what the game accepts.
    applyAll(s, plan.commands);
  });

  test('a far forest is walked to over several turns', () {
    final lj = unitAt(UnitType.lumberjack, 2, 2, id: 'lj');
    final s = world(testMap(tiles: [forest(2, 11, 50)]), [lj]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.commands.single, isA<MoveUnit>());
    final target = (plan.commands.single as MoveUnit).target;
    expect(target, const Position(x: 2, y: 2 + 4)); // as far as 4 action points go
    expect(plan.notices.single.text, 'Lumberjack: walking to the next forest');
  });

  test('a forest 36 steps away is walked to, not waited for', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final s = world(testMap(tiles: [forest(23, 23, 40)]), [lj]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.commands.single, isA<MoveUnit>());
  });

  test('nothing in reach: no command, a message, the order stays', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final s = world(testMap(size: 70, tiles: [forest(60, 60, 40)]), [lj]); // 110 steps away, past the 40 it looks
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.commands, isEmpty);
    expect(plan.dropped, isEmpty);
    expect(plan.notices.single.kind, AutoNoticeKind.waiting);
    expect(plan.notices.single.text, 'Lumberjack: no wood in reach, waiting');
  });

  test('the nearest forest by path wins over one nearer as the crow flies', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    // A wall of water between the unit and (5,7): around it, (5,7) is far.
    final tiles = [
      for (var x = 0; x <= 10; x++) water(x, 6),
      forest(5, 7, 50),
      forest(9, 5, 50),
    ];
    final s = world(testMap(tiles: tiles), [lj]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect((plan.commands.first as MoveUnit).target, const Position(x: 9, y: 5));
  });

  test('ties are broken by (y, x)', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final s = world(testMap(tiles: [forest(7, 5, 50), forest(3, 5, 50), forest(5, 7, 50), forest(5, 3, 50)]), [lj]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect((plan.commands.first as MoveUnit).target, const Position(x: 5, y: 3));
  });

  test('a tile near home is preferred to a slightly nearer one far from home', () {
    final lj = unitAt(UnitType.lumberjack, 10, 10, id: 'lj');
    final city = CityCenter.create(const Position(x: 16, y: 10), ownerID: 'player');
    final s = world(testMap(tiles: [forest(8, 10, 50), forest(13, 10, 50)]), [lj], buildings: [city]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect((plan.commands.first as MoveUnit).target, const Position(x: 13, y: 10));
  });

  test('the same state and orders always give the same commands', () {
    final a = unitAt(UnitType.lumberjack, 5, 5, id: 'a');
    final b = unitAt(UnitType.lumberjack, 6, 9, id: 'b');
    final tiles = [forest(5, 5, 5), forest(8, 5, 30), forest(3, 8, 30), forest(9, 9, 5), forest(10, 12, 30)];
    final s = world(testMap(tiles: tiles), [a, b]);
    final orders = {'b': wood, 'a': wood};
    final first = AutoHarvestService.planTurn(s, 'player', orders).steps.map((e) => '$e').toList();
    final second = AutoHarvestService.planTurn(s, 'player', Map.of(orders)).steps.map((e) => '$e').toList();
    final reversed = AutoHarvestService.planTurn(s, 'player', {'a': wood, 'b': wood}).steps.map((e) => '$e').toList();
    expect(second, first);
    expect(reversed, first);
    expect(first, isNotEmpty);
  });

  test('an enemy fighter within 3 tiles pauses the order', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final enemy = unitAt(UnitType.archer, 7, 6, owner: 'ai_player', id: 'e');
    final s = world(testMap(tiles: [forest(5, 5, 100)]), [lj, enemy], war: true);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.commands, isEmpty);
    expect(plan.dropped, isEmpty);
    expect(plan.notices.single.kind, AutoNoticeKind.enemyNear);
    expect(plan.notices.single.text, 'Lumberjack waits this round: enemy near. Auto-harvest stays on.');
  });

  test('at peace a foreign fighter close by does not stop the work', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final other = unitAt(UnitType.archer, 7, 6, owner: 'ai_player', id: 'e');
    final s = world(testMap(tiles: [forest(5, 5, 100)]), [lj, other]);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.commands, everyElement(isA<Harvest>()));
    expect(plan.commands, isNotEmpty);
  });

  test('a forest within an enemy\'s reach is not walked to; the next safe one is', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final enemy = unitAt(UnitType.archer, 5, 12, owner: 'ai_player', id: 'e');
    final s = world(testMap(tiles: [forest(5, 9, 50), forest(1, 5, 50)]), [lj, enemy], war: true);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect((plan.commands.first as MoveUnit).target, const Position(x: 1, y: 5));
  });

  test('only enemy-threatened forests: paused with a message', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final enemy = unitAt(UnitType.archer, 5, 12, owner: 'ai_player', id: 'e');
    final s = world(testMap(tiles: [forest(5, 10, 50)]), [lj, enemy], war: true);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('lj'));
    expect(plan.commands, isEmpty);
    expect(plan.notices.single.kind, AutoNoticeKind.enemyNear);
  });

  test('a dead unit\'s order is dropped', () {
    final s = world(testMap(), []);
    final plan = AutoHarvestService.planTurn(s, 'player', orderFor('gone'));
    expect(plan.dropped, {'gone'});
    expect(plan.commands, isEmpty);
  });

  test('AI players and other players\' units are never touched', () {
    final mine = unitAt(UnitType.lumberjack, 5, 5, id: 'mine');
    final theirs = unitAt(UnitType.lumberjack, 15, 15, owner: 'ai_player', id: 'theirs');
    final s = world(testMap(tiles: [forest(5, 5, 100), forest(15, 15, 100)]), [mine, theirs]);
    final orders = {'mine': wood, 'theirs': wood};
    final plan = AutoHarvestService.planTurn(s, 'player', orders);
    expect(plan.steps.map((e) => e.unitId).toSet(), {'mine'});
    expect(plan.commands.every((c) => c.playerId == 'player'), isTrue);
    // Asked for the AI player, nothing at all is planned.
    final forAi = AutoHarvestService.planTurn(s, 'ai_player', orders);
    expect(forAi.commands, isEmpty);
    expect(forAi.notices, isEmpty);
  });

  test('a unit that cannot harvest the resource loses the order', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final s = world(testMap(), [lj]);
    final plan = AutoHarvestService.planTurn(s, 'player', {'lj': const AutoOrder(ResourceType.stone)});
    expect(plan.dropped, {'lj'});
    expect(plan.commands, isEmpty);
  });

  test('a unit with no actions left does nothing', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj').copyWith(actionsLeft: 0);
    final s = world(testMap(tiles: [forest(5, 5, 100)]), [lj]);
    expect(AutoHarvestService.planTurn(s, 'player', orderFor('lj')).commands, isEmpty);
  });

  test('which units can be given an order, and with what', () {
    Unit u(UnitType t) => unitAt(t, 0, 0);
    expect(AutoHarvestService.resourcesOf(u(UnitType.lumberjack)), [ResourceType.wood]);
    expect(AutoHarvestService.resourcesOf(u(UnitType.miner)), [ResourceType.stone, ResourceType.iron]);
    expect(AutoHarvestService.resourcesOf(u(UnitType.farmer)), [ResourceType.food]);
    expect(AutoHarvestService.supports(u(UnitType.fishingBoat)), isFalse);
    expect(AutoHarvestService.supports(u(UnitType.archer)), isFalse);
    expect(AutoHarvestService.supports(u(UnitType.settler)), isFalse);
    expect(AutoHarvestService.defaultResource(u(UnitType.miner)), ResourceType.stone);
  });
}
