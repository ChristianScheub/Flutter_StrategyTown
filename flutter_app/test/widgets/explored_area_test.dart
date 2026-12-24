// What a player has seen, kept as bits (stage 6): the whole range the engine holds, and the same behaviour as before.
import 'package:flutter_city_frontend/widgets/explored_area.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

GameState _with(List<Position> at) => GameState.empty().copyWith(
      playerManager: GameState.empty().playerManager.addHumanPlayer(name: 'P', id: 'p'),
      buildings: [for (final p in at) Building.create(BuildingType.cityCenter, p, ownerID: 'p')],
    );

void main() {
  group('ExploredArea', () {
    test('sees a disc round a building: the tiles within 12 steps, and nothing else', () {
      final e = ExploredArea()..see(_with([const Position(x: 3, y: -4)]), 'p');
      expect(e.count, 2 * 12 * 13 + 1, reason: 'a diamond of radius 12');
      for (var dx = -13; dx <= 13; dx++) {
        for (var dy = -13; dy <= 13; dy++) {
          expect(e.contains(Position(x: 3 + dx, y: -4 + dy)), dx.abs() + dy.abs() <= 12, reason: '$dx,$dy');
        }
      }
      expect((e.minX, e.maxX, e.minY, e.maxY), (-9, 15, -16, 8));
    });

    test('sees the same tile once, from two buildings', () {
      final once = ExploredArea()..see(_with([const Position(x: 0, y: 0)]), 'p');
      final twice = ExploredArea()..see(_with([const Position(x: 0, y: 0), const Position(x: 1, y: 0)]), 'p');
      expect(twice.count, greaterThan(once.count));
      expect(twice.count, lessThan(2 * once.count));
      final again = ExploredArea()..see(_with([const Position(x: 0, y: 0), const Position(x: 0, y: 0)]), 'p');
      expect(again.count, once.count);
    });

    test('lists exactly the tiles it contains', () {
      final e = ExploredArea()..see(_with([const Position(x: 40, y: 40), const Position(x: -40, y: 7)]), 'p');
      final listed = e.tiles.toList();
      expect(listed.length, e.count);
      expect(listed.toSet().length, listed.length, reason: 'no tile twice');
      for (final p in listed) {
        expect(e.contains(p), isTrue, reason: '$p');
      }
    });

    test('holds tiles across the whole range of the engine, -16,383 to 16,383 (the old key broke beyond 5,000)', () {
      const corners = [
        Position(x: -16383, y: -16383),
        Position(x: 16383, y: 16383),
        Position(x: -16383, y: 16383),
        Position(x: 16383, y: -16383),
        Position(x: 5001, y: -7000),
        Position(x: 0, y: 0),
      ];
      final e = ExploredArea()..see(_with(corners), 'p');
      for (final p in corners) {
        expect(e.contains(p), isTrue, reason: '$p seen from itself');
      }
      expect(e.contains(const Position(x: 12000, y: 12000)), isFalse);
      expect(e.minX, -16383);
      expect(e.maxX, 16383);
      expect(e.minY, -16383);
      expect(e.maxY, 16383);
      // What is saved is the places seen from, and they come back.
      final saved = e.toJson();
      expect(saved.toSet().length, corners.length);
      final back = ExploredArea()..restore(saved);
      expect(back.count, e.count);
      for (final p in corners) {
        expect(back.contains(p), isTrue, reason: '$p after a save');
      }
      expect(back.toJson()..sort(), saved..sort());
    });

    test('does not keep a tile beyond the range (the edge of the engine world)', () {
      final e = ExploredArea()..see(_with([const Position(x: 16383, y: 0)]), 'p');
      expect(e.contains(const Position(x: 16383, y: 0)), isTrue);
      expect(e.contains(const Position(x: 16384, y: 0)), isFalse);
      expect(e.contains(const Position(x: -16384, y: 0)), isFalse);
      expect(e.contains(const Position(x: -16383, y: 0)), isFalse, reason: 'nothing was seen there');
      expect(e.maxX, 16383);
    });

    test('clears to nothing', () {
      final e = ExploredArea()..see(_with([const Position(x: 5, y: 5)]), 'p');
      e.clear();
      expect(e.count, 0);
      expect(e.tiles, isEmpty);
      expect(e.contains(const Position(x: 5, y: 5)), isFalse);
    });

    test('looked at after every order: the same as looking through everything each time', () {
      final first = _with([const Position(x: 0, y: 0)]);
      final moved = first.copyWith(units: [UnitFactory.createUnit(UnitType.settler, const Position(x: 40, y: 0), ownerID: 'p')]);
      final built = moved.copyWith(buildings: [
        ...moved.buildings,
        Building.create(BuildingType.cityCenter, const Position(x: 0, y: 40), ownerID: 'p'),
      ]);
      final e = ExploredArea();
      for (final state in [first, first, moved, built]) {
        e.see(state, 'p');
      }
      expect(e.contains(const Position(x: 40, y: 0)), isTrue);
      expect(e.contains(const Position(x: 0, y: 40)), isTrue);
      final afresh = ExploredArea()..see(built, 'p');
      expect(e.count, afresh.count);
      // Another player's picture, and the same lists again after a clear.
      e.see(built, 'q');
      expect(e.count, afresh.count);
      e.clear();
      e.see(built, 'p');
      expect(e.count, afresh.count);
    });

    test('a tile far away costs a block, not a table of the world', () {
      final e = ExploredArea()..see(_with([const Position(x: 16000, y: -16000)]), 'p');
      expect(e.count, 2 * 12 * 13 + 1);
    });
  });
}
