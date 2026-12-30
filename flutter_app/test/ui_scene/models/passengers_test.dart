// Units on board a ship or a transport plane are not on the realistic map: not drawn, no place on the tile, not tapped.
import 'dart:math' as math;

import 'package:flutter_city_frontend/ui_scene/input/object_picker.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/badge_plan.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/objects_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../../auto_harvest/test_world.dart';

/// The units on board, as the game screen gives them to the map.
Set<String> aboard(GameState s) => {for (final list in s.cargo.values) ...list};

/// The player's units, without the settler that only keeps the test world's game running.
List<Unit> mine(GameState s) => [for (final u in s.units) if (u.ownerID == 'player' && u.type != UnitType.settler) u];

ObjectsSelection drawn(GameState s, {List<Unit> enemies = const [], Set<String>? passengers}) => ObjectsSelection.select(
      buildings: const [],
      enemyBuildings: const [],
      units: mine(s),
      enemyUnits: enemies,
      passengers: passengers ?? aboard(s),
      center: const Position(x: 5, y: 5),
      radius: 20,
    );

List<String> ids(ObjectsSelection s) => [for (final u in s.units) u.id]..sort();

void main() {
  const sea = Position(x: 5, y: 5), shore = Position(x: 4, y: 5), next = Position(x: 6, y: 5);
  final map = testMap(tiles: [
    for (var y = 0; y < 12; y++)
      for (var x = 5; x < 12; x++) Tile(position: Position(x: x, y: y), type: TileType.water),
  ]);

  Unit ship() => unitAt(UnitType.cruiser, sea.x, sea.y, id: 'ship');
  Unit tank(String id, Position at, {String owner = 'player'}) => unitAt(UnitType.tank, at.x, at.y, id: id, owner: owner);

  GameState loaded() => world(map, [ship(), tank('a', sea), tank('b', sea), tank('land', shore)]).copyWith(cargo: {
        'ship': ['a', 'b'],
      });

  GameState after(ActionResult result) {
    expect(result.error, isNull);
    return result.state;
  }

  GameState boarded(GameState s, String id) => after(NavalRules.embark(s, 'player', id, 'ship'));

  test('a loaded game: the ship stands alone in the middle of its tile, the others are as before', () {
    final s = drawn(loaded());
    expect(ids(s), ['land', 'ship']);
    final slots = stackSlots(s.units);
    expect(slots['ship'], (0, 1));
    expect(slots['land'], (0, 1));
    expect(spreadOffsets(slots['ship']!.$2).single, const math.Point<double>(0, 0));
    expect(teamRing(air: false, modelled: true, slot: slots['ship']!).scale, 1);
  });

  test('boarding takes the unit off the map at once', () {
    final before = world(map, [ship(), tank('a', shore)]);
    expect(ids(drawn(before)), ['a', 'ship']);
    final on = boarded(before, 'a');
    expect(aboard(on), {'a'});
    expect(ids(drawn(on)), ['ship']);
  });

  test('who is on board stays away while the ship sails', () {
    final sailed = after(MovementRules.moveUnit(loaded(), 'player', 'ship', next));
    expect(ids(drawn(sailed)), ['land', 'ship']);
    expect(drawn(sailed).units.firstWhere((u) => u.id == 'ship').x, next.x);
  });

  test('a unit that goes ashore appears there, without gliding in from the sea', () {
    final motion = UnitMotion();
    void frame(GameState s, double time) {
      final units = drawn(s).units;
      motion.retain({for (final u in units) u.id});
      for (final u in units) {
        motion.observe(u.id, u.x, u.y, time);
      }
    }

    // It walked to the ship and was seen there before, so there is a place it could glide from.
    final before = world(map, [ship(), tank('a', shore)]);
    frame(before, 0);
    final on = boarded(before, 'a');
    frame(on, 1);
    // (the next turn: it may go ashore again)
    final rested = on.copyWith(units: [for (final u in on.units) u.copyWith(actionsLeft: 2)]);
    final sailed = after(MovementRules.moveUnit(rested, 'player', 'ship', const Position(x: 5, y: 6)));
    final ashore = after(NavalRules.disembark(sailed, 'player', 'a', const Position(x: 4, y: 6)));
    frame(ashore, 2);
    expect(motion.position('a', 2), const math.Point<double>(4, 6));
    expect(motion.isGliding('a', 2), isFalse);
  });

  test('a transport plane carries its units unseen', () {
    final plane = unitAt(UnitType.transportPlane, 3, 3, id: 'plane');
    final s = world(map, [plane, tank('a', const Position(x: 3, y: 3))]).copyWith(cargo: {
      'plane': ['a'],
    });
    expect(ids(drawn(s)), ['plane']);
    expect(stackSlots(drawn(s).units)['plane'], (0, 1));
  });

  test("an opponent's units on board are not drawn either", () {
    final theirs = [
      unitAt(UnitType.cruiser, sea.x, sea.y, id: 'their ship', owner: 'ai_player'),
      tank('x', sea, owner: 'ai_player'),
    ];
    expect(ids(drawn(world(map, []), enemies: theirs, passengers: {'x'})), ['their ship']);
  });

  test('a tap cannot hit a unit on board: it has no figure', () {
    final s = loaded();
    final candidates = pickCandidates(
        units: mine(s), buildings: const [], passengers: aboard(s));
    expect(candidates.map((c) => c.id), isNot(anyOf(contains('a'), contains('b'))));
    expect(candidates.map((c) => c.id), containsAll(['ship', 'land']));
    final theirs = pickCandidates(
        units: const [], buildings: const [], enemyUnits: [tank('x', sea, owner: 'ai_player')], passengers: {'x'});
    expect(theirs, isEmpty);
  });

  test('a passenger chosen from the list gets no mark of its own', () {
    final s = loaded();
    final shown = {for (final u in drawn(s).units) u.id};
    final badges = badgeGroups(mine(s), const [],
        shown: shown, passengers: aboard(s), selectedUnitId: 'a');
    expect([for (final b in badges) b.lead.id]..sort(), ['land', 'ship']);
    expect(shown, isNot(contains('a'))); // no model, so no ring under it
  });
}
