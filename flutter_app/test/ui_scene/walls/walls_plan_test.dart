import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/ui_scene/walls/walls_plan.dart';

String show(int mask) => WallPlan.piecesFor(mask).join(',');

void main() {
  const e = WallPlan.east, n = WallPlan.north, w = WallPlan.west, s = WallPlan.south;

  group('piecesFor, all 16 neighbour patterns', () {
    test('no neighbour: a post', () => expect(show(0), 'post@0'));

    test('one neighbour: an end piece turned towards it', () {
      expect(show(e), 'end@0');
      expect(show(n), 'end@1');
      expect(show(w), 'end@2');
      expect(show(s), 'end@3');
    });

    test('two opposite neighbours: one straight segment', () {
      expect(show(e | w), 'straight@0');
      expect(show(n | s), 'straight@1');
    });

    test('two adjacent neighbours: a corner (post and two arms)', () {
      expect(show(e | n), 'post@0,arm@0,arm@1');
      expect(show(n | w), 'post@0,arm@1,arm@2');
      expect(show(w | s), 'post@0,arm@2,arm@3');
      expect(show(s | e), 'post@0,arm@0,arm@3');
    });

    test('three neighbours: a T (post and three arms)', () {
      expect(show(e | n | w), 'post@0,arm@0,arm@1,arm@2');
      expect(show(n | w | s), 'post@0,arm@1,arm@2,arm@3');
      expect(show(w | s | e), 'post@0,arm@0,arm@2,arm@3');
      expect(show(s | e | n), 'post@0,arm@0,arm@1,arm@3');
    });

    test('four neighbours: a cross', () {
      expect(show(15), 'post@0,arm@0,arm@1,arm@2,arm@3');
    });

    test('every pattern has pieces, and exactly the neighbours are reached', () {
      for (var mask = 0; mask < 16; mask++) {
        final pieces = WallPlan.piecesFor(mask);
        expect(pieces, isNotEmpty);
        var reached = 0;
        for (final p in pieces) {
          switch (p.kind) {
            case WallPieceKind.end:
            case WallPieceKind.arm:
              reached |= 1 << p.quarterTurns;
            case WallPieceKind.straight:
              reached |= p.quarterTurns == 0 ? e | w : n | s;
            case WallPieceKind.post:
            case WallPieceKind.gate:
              break;
          }
        }
        expect(reached, mask, reason: 'mask $mask');
      }
    });

    test('quarter turns are angles of 90 degrees', () {
      expect(const WallPiece(WallPieceKind.arm, 1).angle, closeTo(1.5707963, 1e-6));
      expect(const WallPiece(WallPieceKind.arm, 3).angle, closeTo(4.712389, 1e-6));
    });
  });

  group('diagonals and towers', () {
    const ne = WallPlan.northEast, sw = WallPlan.southWest;

    test('a wall running across corners: a post and arms to the corners', () {
      expect(show(ne | sw), 'post@0,arm@0d,arm@2d');
      expect(WallPlan.piecesFor(ne).map((p) => p.reach).last, closeTo(0.7071, 1e-4));
    });

    test('an arm runs on into a tower', () {
      final pieces = WallPlan.piecesFor(e | w, towers: e);
      expect(pieces.join(','), 'post@0,arm@0,arm@2');
      expect(pieces[1].reach, greaterThan(0.5));
      expect(pieces[2].reach, 0.5);
    });

    test('a corner counts only if the sides beside it do not join', () {
      final owned = {(4, 2): 'me', (4, 3): 'me', (2, 4): 'me'};
      final mask = WallPlan.maskAt(3, 3, 'me', (x, y) => owned[(x, y)]);
      expect(mask, WallPlan.east | WallPlan.southWest);
    });

    test('walls join the towers of their owner', () {
      final wall = Building.create(BuildingType.wall, const Position(x: 5, y: 5), ownerID: 'me');
      final tower = Building.create(BuildingType.defensiveTower, const Position(x: 6, y: 4), ownerID: 'me');
      final tiles = WallPlan.select(
        buildings: [wall, tower],
        enemyBuildings: const [],
        center: const Position(x: 5, y: 5),
        radius: 5,
      );
      expect(tiles.single.mask, WallPlan.northEast);
      expect(tiles.single.towers, WallPlan.northEast);
    });
  });

  group('maskAt', () {
    test('reads the four sides', () {
      final owned = {(3, 2): 'me', (4, 3): 'me', (3, 4): 'foe'};
      final mask = WallPlan.maskAt(3, 3, 'me', (x, y) => owned[(x, y)]);
      expect(mask, WallPlan.north | WallPlan.east);
    });
  });

  group('select', () {
    Building wall(int x, int y, String owner) => Building.create(BuildingType.wall, Position(x: x, y: y), ownerID: owner);

    test('joins walls of the same owner only, also outside the view', () {
      final a = wall(5, 5, 'me'), b = wall(6, 5, 'me'), c = wall(5, 6, 'foe');
      final far = wall(30, 5, 'me'), edge = wall(5, 4, 'me');
      final tiles = WallPlan.select(
        buildings: [a, b, edge, far],
        enemyBuildings: [c],
        center: const Position(x: 5, y: 5),
        radius: 1.2,
      );
      final byId = {for (final t in tiles) t.id: t};
      expect(byId.keys, containsAll([a.id, b.id, c.id, edge.id]));
      expect(byId.containsKey(far.id), isFalse);
      expect(byId[a.id]!.mask, WallPlan.east | WallPlan.north);
      expect(byId[b.id]!.mask, WallPlan.west);
      expect(byId[c.id]!.mask, 0);
    });

    test('ignores other buildings and dims unseen opponent walls', () {
      final farm = Building.create(BuildingType.farm, const Position(x: 5, y: 5), ownerID: 'me');
      final foe = wall(6, 5, 'foe');
      final tiles = WallPlan.select(
        buildings: [farm],
        enemyBuildings: [foe],
        center: const Position(x: 5, y: 5),
        radius: 5,
        inSight: (_) => false,
      );
      expect(tiles.length, 1);
      expect(tiles.single.dimmed, isTrue);
      expect(tiles.single.own, isFalse);
    });
  });
}
