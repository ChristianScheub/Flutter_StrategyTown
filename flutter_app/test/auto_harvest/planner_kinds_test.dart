import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

/// One kind of harvesting unit and how to lay its resource on the map.
class Kind {
  final String name;
  final UnitType type;
  final ResourceType resource;
  final Tile Function(int x, int y, int amount) tile;
  const Kind(this.name, this.type, this.resource, this.tile);
}

void main() {
  final kinds = [
    const Kind('Lumberjack', UnitType.lumberjack, ResourceType.wood, forest),
    const Kind('Miner', UnitType.miner, ResourceType.stone, stone),
    const Kind('Miner', UnitType.miner, ResourceType.iron, iron),
    const Kind('Farmer', UnitType.farmer, ResourceType.food, food),
  ];

  for (final k in kinds) {
    final label = '${k.name} (${k.resource.name})';
    final order = AutoOrder(k.resource);

    group(label, () {
      test('harvests while the tile gives the resource', () {
        final u = unitAt(k.type, 5, 5, id: 'u');
        final s = world(testMap(tiles: [k.tile(5, 5, 1000)]), [u]);
        final plan = AutoHarvestService.planTurn(s, 'player', {'u': order});
        expect(plan.commands.length, u.maxActions);
        expect(plan.commands, everyElement(isA<Harvest>()));
        final after = applyAll(s, plan.commands);
        expect(after.getPlayerResources('player').getAmount(k.resource),
            greaterThan(s.getPlayerResources('player').getAmount(k.resource)));
      });

      test('an empty tile: walks to the next one', () {
        final u = unitAt(k.type, 5, 5, id: 'u');
        // One harvest empties the first tile; the next is one step away.
        final s = world(testMap(tiles: [k.tile(5, 5, 1), k.tile(6, 5, 1000)]), [u]);
        final plan = AutoHarvestService.planTurn(s, 'player', {'u': order});
        expect(plan.commands.take(3).map((c) => c.runtimeType).toList(),
            u.maxActions >= 3 ? [Harvest, MoveUnit, Harvest] : [Harvest, MoveUnit]);
        expect(plan.notices.single.kind, AutoNoticeKind.walking);
        expect(plan.notices.single.text, startsWith('${k.name}: '));
        applyAll(s, plan.commands);
      });

      test('nothing in reach: waits with a message', () {
        final u = unitAt(k.type, 5, 5, id: 'u');
        final s = world(testMap(), [u]);
        final plan = AutoHarvestService.planTurn(s, 'player', {'u': order});
        expect(plan.commands, isEmpty);
        expect(plan.notices.single.text, '${k.name}: no ${k.resource.name} in reach, waiting');
      });

      test('an enemy near pauses', () {
        final u = unitAt(k.type, 5, 5, id: 'u');
        final e = unitAt(UnitType.knight, 5, 8, owner: 'ai_player', id: 'e');
        final s = world(testMap(tiles: [k.tile(5, 5, 1000)]), [u, e], war: true);
        final plan = AutoHarvestService.planTurn(s, 'player', {'u': order});
        expect(plan.commands, isEmpty);
        expect(plan.notices.single.text, '${k.name} waits this round: enemy near. Auto-harvest stays on.');
      });

      test('deterministic: the same commands twice', () {
        final u = unitAt(k.type, 5, 5, id: 'u');
        final tiles = [k.tile(5, 5, 1), k.tile(3, 7, 50), k.tile(7, 3, 50), k.tile(9, 9, 50)];
        final s = world(testMap(tiles: tiles), [u]);
        final a = AutoHarvestService.planTurn(s, 'player', {'u': order}).steps.map((e) => '$e').toList();
        final b = AutoHarvestService.planTurn(s, 'player', {'u': order}).steps.map((e) => '$e').toList();
        expect(a, b);
        expect(a, isNotEmpty);
      });

      test('a manual move cancels, death removes the order', () {
        var state = world(testMap(tiles: [k.tile(5, 5, 1000)]), [unitAt(k.type, 5, 5, id: 'u').copyWith(actionsLeft: 0)]);
        late AutoHarvestRunner runner;
        void set(GameState next) {
          final before = state;
          state = next;
          autoHarvestOnGameChanged(runner, before, next);
        }

        runner = AutoHarvestRunner(
            read: () => state,
            dispatch: (c) {
              final r = executeCommand(state, c);
              if (r.ok) set(r.state);
              return r;
            },
            schedule: (f) => f());
        expect(runner.setOrder('u', k.resource), isTrue);
        state = state.copyWith(units: [for (final x in state.units) x.id == 'u' ? x.copyWith(actionsLeft: 1) : x]);
        set(executeCommand(state, const MoveUnit('player', 'u', Position(x: 5, y: 6))).state);
        expect(runner.hasOrder('u'), isFalse);

        runner.setOrder('u', k.resource);
        expect(runner.hasOrder('u'), isTrue);
        set(state.copyWith(units: state.units.where((x) => x.id != 'u').toList()));
        expect(runner.orders, isEmpty);
      });
    });
  }

  group('miner: stone or iron', () {
    test('a stone order walks past iron to stone, an iron order the other way', () {
      final m = unitAt(UnitType.miner, 5, 5, id: 'm');
      final s = world(testMap(tiles: [iron(6, 5, 50), stone(3, 5, 50)]), [m]);
      final forStone = AutoHarvestService.planTurn(s, 'player', {'m': const AutoOrder(ResourceType.stone)});
      final forIron = AutoHarvestService.planTurn(s, 'player', {'m': const AutoOrder(ResourceType.iron)});
      expect((forStone.commands.first as MoveUnit).target, const Position(x: 3, y: 5));
      expect((forIron.commands.first as MoveUnit).target, const Position(x: 6, y: 5));
      expect(forIron.commands.skip(1), everyElement(isA<Harvest>()));
    });

    test('standing on stone with an iron order: it leaves for iron', () {
      final m = unitAt(UnitType.miner, 5, 5, id: 'm');
      final s = world(testMap(tiles: [stone(5, 5, 50), iron(5, 7, 50)]), [m]);
      final plan = AutoHarvestService.planTurn(s, 'player', {'m': const AutoOrder(ResourceType.iron)});
      expect(plan.commands.single, isA<MoveUnit>());
      expect((plan.commands.single as MoveUnit).target, const Position(x: 5, y: 7));
    });

    test('a mountain without iron is not walked through', () {
      final m = unitAt(UnitType.miner, 5, 5, id: 'm');
      // Bare mountains in a wall at x = 6; iron behind it.
      final wall = [
        for (var y = 0; y < 24; y++) Tile(position: Position(x: 6, y: y), type: TileType.mountain),
      ];
      final s = world(testMap(tiles: [...wall, iron(7, 5, 50)]), [m]);
      final plan = AutoHarvestService.planTurn(s, 'player', {'m': const AutoOrder(ResourceType.iron)});
      expect(plan.commands, isEmpty);
      expect(plan.notices.single.kind, AutoNoticeKind.waiting);
    });

    test('an emptied iron mountain: it walks off to the next iron', () {
      final m = unitAt(UnitType.miner, 5, 5, id: 'm');
      // One harvest (5 iron) empties the first mountain, which cannot be entered any more.
      final s = world(testMap(tiles: [iron(5, 5, 5), iron(5, 6, 50)]), [m]);
      final plan = AutoHarvestService.planTurn(s, 'player', {'m': const AutoOrder(ResourceType.iron)});
      expect(plan.commands.map((c) => c.runtimeType).toList(), [Harvest, MoveUnit]);
      expect(plan.notices.single.text, 'Miner: iron deposit empty, walking to the next one');
      final after = applyAll(s, plan.commands);
      expect(GameState.unitById(after.units, 'm')!.position, const Position(x: 5, y: 6));
    });
  });
}
