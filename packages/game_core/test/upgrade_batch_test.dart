import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/upgrade_batch.dart';
import 'package:test/test.dart';

import 'ai_covert_module_test.dart' show unit, pos, me, other;

/// My tower and farm on open land, at peace with [other], whose soldier stands three tiles from the tower: land that a
/// tower reaches from level 5 on.
GameState world() {
  var map = TileMap(seed: 1);
  for (var x = -10; x <= 10; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  var s = GameState.empty().copyWith(
    map: map,
    turn: 40,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    units: [unit(UnitType.soldierTroop, 3, 0, other)],
    buildings: [
      Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: me),
      Building.create(BuildingType.farm, pos(0, 5), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(-8, -8), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(8, 8), ownerID: other),
    ],
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 100000);
  }
  return s.updatePlayerResources(me, res);
}

void main() {
  setUp(() => GameRng.seed(1));

  for (final (name, times, pushed, fog) in [
    ('no border is crossed', 3, false, false),
    ('a soldier is pushed out', 6, true, false),
    ('no border is crossed, fog of war', 3, false, true),
    ('a soldier is pushed out, fog of war', 6, true, true),
  ]) {
    test('upgrades at once are the same game and recording as one by one: $name', () {
      final start = world().copyWith(fogOfWar: fog);
      final tower = start.buildings[0].id, farm = start.buildings[1].id;
      final ids = [for (var i = 0; i < times; i++) tower, farm];

      (GameState, List<String>, Map<String, int>, List<String>) play(void Function(AgentSession) run) {
        final recorder = GameRecorder.start(start);
        final session = AgentSession(start, me);
        run(session);
        recorder.stop();
        final known = session.state.buildings.map((b) => '${b.id}:${b.level}').toList();
        return (session.real, recorder.lines.sublist(1), session.accepted, known);
      }

      final single = play((s) {
        for (final id in ids) {
          expect(s.upgrade(id), isTrue);
        }
      });
      final batched = play((s) {
        final batch = UpgradeBatch(s);
        for (final id in ids) {
          expect(batch.upgrade(id), isTrue);
        }
        expect(batch.building(tower)!.level, times + 1);
        batch.commit();
      });

      expect(single.$1.units.single.position != start.units.single.position, pushed);
      expect(GameRecorder.checksum(batched.$1), GameRecorder.checksum(single.$1));
      expect(batched.$2, single.$2);
      expect(batched.$3, single.$3);
      expect(batched.$4, single.$4);
    });
  }

  test('the upgrades wait over a step while no claim grows, and go in with the list when one does', () {
    final start = world();
    final tower = start.buildings[0].id;
    final session = AgentSession(start, me);
    final batch = UpgradeBatch(session);
    int listLevel() => session.real.buildings[0].level;

    for (var i = 0; i < 3; i++) {
      expect(batch.upgrade(tower), isTrue);
      batch.settleBorders();
    }
    expect(listLevel(), 1, reason: 'a tower claims the same land up to level 4');
    expect(batch.current(start.buildings[0]).level, 4);

    expect(batch.upgrade(tower), isTrue);
    batch.settleBorders();
    expect(listLevel(), 5, reason: 'level 5 claims further');
  });
}
