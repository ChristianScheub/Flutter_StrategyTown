import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/wall_chain.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest/test_world.dart';

Building wall(int x, int y, {int level = 1, String owner = 'player'}) =>
    (Wall.create(Position(x: x, y: y), ownerID: owner)).copyWith(id: 'w$x-$y', level: level);

void main() {
  // A row (3,3)…(6,3), the last one across a corner at (7,4); one level 5
  // wall in it; a wall apart at (10,10) and someone else's next to the row.
  GameState row({ResourcesCollection? resources}) {
    final s = world(testMap(), const [], buildings: [
      wall(3, 3),
      wall(4, 3, level: 5),
      wall(5, 3),
      wall(6, 3),
      wall(7, 4),
      wall(10, 10),
      wall(2, 3, owner: 'ai_player'),
    ]);
    return resources == null ? s : s.updatePlayerResources('player', resources);
  }

  Building at(GameState s, int x, int y) => s.buildings.firstWhere((b) => b.position == Position(x: x, y: y));

  test('the row: own walls joined side by side or across a corner, nothing else', () {
    final s = row();
    final chain = WallChain.of(s, 'player', at(s, 3, 3));
    expect(chain.walls.map((w) => w.id).toSet(), {'w3-3', 'w4-3', 'w5-3', 'w6-3', 'w7-4'});
    expect(chain.walls.first.id, 'w3-3');
  });

  test('the cost is what each wall costs at its own level, added up', () {
    final s = row();
    final chain = WallChain.of(s, 'player', at(s, 3, 3));
    final expected = <ResourceType, int>{};
    for (final w in chain.upgradable) {
      ResearchRules.upgradeCost(s, 'player', w).forEach((t, v) => expected[t] = (expected[t] ?? 0) + v);
    }
    expect(chain.cost, {for (final e in expected.entries) if (e.value > 0) e.key: e.value});
    // A level 5 wall costs more than a level 1 wall.
    final one = ResearchRules.upgradeCost(s, 'player', at(s, 3, 3));
    final five = ResearchRules.upgradeCost(s, 'player', at(s, 4, 3));
    expect(five[ResourceType.stone]!, greaterThan(one[ResourceType.stone]!));
  });

  test('all go up one level at once, through the game\'s own command', () {
    var s = row(resources: ResourcesCollection.initial().add(ResourceType.stone, 1000));
    final chain = WallChain.of(s, 'player', at(s, 3, 3));
    final before = s.getPlayerResources('player');
    final n = chain.upgradeAll('player', (c) {
      final r = executeCommand(s, c);
      if (r.ok) s = r.state;
      return r;
    });
    expect(n, 5);
    expect(at(s, 3, 3).level, 2);
    expect(at(s, 4, 3).level, 6);
    expect(at(s, 10, 10).level, 1);
    for (final e in chain.cost.entries) {
      expect(before.getAmount(e.key) - s.getPlayerResources('player').getAmount(e.key), e.value);
    }
  });

  test('not enough for all: nothing is upgraded, the reason says so', () {
    final s = row(resources: ResourcesCollection.empty());
    final chain = WallChain.of(s, 'player', at(s, 3, 3));
    expect(chain.error, ActionError.notEnoughResources);
    expect(chain.upgradeAll('player', (_) => throw StateError('no command expected')), 0);
  });

  test('the panel offers "Upgrade all" for a wall in a row, not for a wall alone', () {
    final s = row();
    ActionPanel3D panel() => ActionPanel3D(
          gameState: s,
          selection: ResolvedSelection(Selection.none, s),
          details: const SizedBox(),
          onFoundCity: () {},
          onHarvest: () {},
          onBuild: (_) {},
          onTrain: (_) {},
          onUpgrade: () {},
          onUpgradeAll: () {},
          onRepairWall: () {},
          onLayMine: () {},
          onClose: () {},
        );
    List<PanelAction> of(Building b) =>
        ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(buildingId: b.id), s), panel());
    final all = of(at(s, 5, 3)).singleWhere((a) => a.id == 'upgradeAll');
    expect(all.label, 'Upgrade all · 5 walls');
    expect(all.cost, WallChain.of(s, 'player', at(s, 5, 3)).cost);
    expect(of(at(s, 10, 10)).where((a) => a.id == 'upgradeAll'), isEmpty);
    expect(of(at(s, 5, 3)).where((a) => a.id == 'upgrade'), isNotEmpty, reason: 'one wall alone still works');
  });
}
