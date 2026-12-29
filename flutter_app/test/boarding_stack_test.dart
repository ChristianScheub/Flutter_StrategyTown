import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest/test_world.dart';

class Game {
  GameState state;
  late final AutoHarvestRunner runner;

  Game(this.state) {
    runner = AutoHarvestRunner(read: () => state, dispatch: dispatch, schedule: (f) => f());
  }

  ActionResult dispatch(GameCommand c) {
    final r = executeCommand(state, c);
    if (r.ok) set(r.state);
    return r;
  }

  void set(GameState next) {
    final before = state;
    state = next;
    autoHarvestOnGameChanged(runner, before, next);
  }

  void endTurns(int n) {
    for (var i = 0; i < n; i++) {
      set(TurnService.finishRound(state));
    }
  }

  List<String> get aboard => state.cargo['boat'] ?? const [];
}

void main() {
  const sea = Position(x: 6, y: 5);

  /// Water from x = 6 eastwards, a galley with one archer aboard (two places left).
  GameState harbour(List<Unit> soldiers) {
    final map = testMap(tiles: [for (var x = 6; x < 24; x++) for (var y = 0; y < 24; y++) water(x, y)]);
    final s = world(map, [unitAt(UnitType.galley, 6, 5, id: 'boat'), unitAt(UnitType.archer, 6, 5, id: 'archer'), ...soldiers]);
    return s.copyWith(cargo: {'boat': ['archer']});
  }

  List<Unit> soldiers(int n, int x, int y) =>
      [for (var i = 0; i < n; i++) unitAt(UnitType.soldierTroop, x, y, id: 's$i')];

  group('a stack steps onto its own ship', () {
    test('all of them when there is room', () {
      final g = Game(harbour(soldiers(2, 5, 5)));
      final movers = TroopMove.movers(g.state, g.state.units.where((u) => u.type == UnitType.soldierTroop).toList(), sea);
      expect(movers, hasLength(2));
      expect(TroopMove.execute(g.state, movers, sea, g.dispatch), 2);
      expect(g.aboard, ['archer', 's0', 's1']);
    });

    test('as many as fit, and only those are counted as movers', () {
      final g = Game(harbour(soldiers(3, 5, 5)));
      final movers = TroopMove.movers(g.state, g.state.units.where((u) => u.type == UnitType.soldierTroop).toList(), sea);
      expect(movers.map((u) => u.id), ['s0', 's1']);
      expect(TroopMove.execute(g.state, movers, sea, g.dispatch), 2);
      expect(g.aboard, hasLength(3));
    });
  });

  test('a transport plane at an airfield takes four; the fifth stays where it is', () {
    const field = Position(x: 5, y: 4);
    final g = Game(world(testMap(), [unitAt(UnitType.transportPlane, 5, 4, id: 'boat'), ...soldiers(5, 5, 5)],
        buildings: [Building.create(BuildingType.airfield, field, ownerID: 'player')]));
    final movers = TroopMove.movers(g.state, g.state.units.where((u) => u.type == UnitType.soldierTroop).toList(), field);
    expect(movers, hasLength(4));
    expect(TroopMove.execute(g.state, movers, field, g.dispatch), 4);
    expect(g.aboard, hasLength(4));
  });

  group('"Send to" onto an own ship', () {
    test('next to it: boards at once', () {
      final g = Game(harbour(soldiers(1, 5, 5)));
      expect(g.runner.setTravel('s0', sea), isNull);
      expect(g.aboard, contains('s0'));
      expect(g.runner.hasOrder('s0'), isFalse);
    });

    test('several turns away: walks there and boards', () {
      final g = Game(harbour(soldiers(1, 0, 5)));
      expect(g.runner.setTravel('s0', sea), isNull);
      g.endTurns(8);
      expect(g.aboard, contains('s0'));
      expect(g.runner.hasOrder('s0'), isFalse);
    });

    test('follows a ship that moved on', () {
      final g = Game(harbour(soldiers(1, 0, 5)));
      expect(g.runner.setTravel('s0', sea), isNull);
      expect(g.dispatch(const MoveUnit('player', 'boat', Position(x: 6, y: 7))).ok, isTrue);
      g.endTurns(8);
      expect(g.aboard, contains('s0'));
    });
  });
}
