// The world fingerprint (concept D-32): a hash over the tiles of the Europe frame and of a
// box of each generated world, for several seeds. PR 2 moves the world behind a seam
// (`WorldSource` in its own package, `TileMap(mapId:)`); these values were taken from the
// code of BEFORE and must not move: the same seed gives the same world.
//
// Unlike a hash over played AI rounds this one is pinned: the world does not depend on
// the AI. If the world generator is changed on purpose (a new terrain rule), update the
// values in the same commit and say so in the PR.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/fingerprint.dart';

void main() {
  group('the world of the Europe scenario', () {
    final frame = europeFrame;
    int europe(int seed) => worldFingerprint(TileMap(seed: seed, scenario: TileMap.europeScenario),
        minX: frame.minX, minY: frame.minY, maxX: frame.maxX, maxY: frame.maxY);

    test('is the same for the same seed: the whole frame, every tile', () {
      expect(europe(5), 2413576212);
      expect(europe(7), 3253520936);
    });

    test('has the frame of the raster: 592 x 517 tiles, 8 km each', () {
      expect((frame.maxX - frame.minX + 1, frame.maxY - frame.minY + 1), (592, 517));
    });

    test('is all sea outside the raster', () {
      final map = TileMap(seed: 5, scenario: TileMap.europeScenario);
      for (final (x, y) in [(-900, 0), (900, 0), (0, -900), (0, 900), (frame.minX - 1, 0), (frame.maxX + 1, 0)]) {
        expect(map.getTileAt(x, y).type, TileType.water, reason: 'at $x,$y');
        expect(map.nationIndexAt(x, y), -1);
      }
    });
  });

  group('the generated worlds', () {
    // The box round the start: where the free game is played.
    int box(int seed, WorldStyle style) => worldFingerprint(TileMap(seed: seed, style: style), minX: -80, minY: -80, maxX: 80, maxY: 80);

    test('realistic: the same seed gives the same world', () {
      expect(box(1, WorldStyle.realistic), 3991449828);
      expect(box(7, WorldStyle.realistic), 1202889638);
      expect(box(52, WorldStyle.realistic), 246834487);
    });

    test('classic: the same seed gives the same world', () {
      expect(box(1, WorldStyle.classic), 4260639714);
      expect(box(7, WorldStyle.classic), 128172737);
      expect(box(52, WorldStyle.classic), 944014636);
    });

    test('another seed or another style gives another world', () {
      expect(box(1, WorldStyle.realistic), isNot(box(2, WorldStyle.realistic)));
      expect(box(1, WorldStyle.realistic), isNot(box(1, WorldStyle.classic)));
    });
  });

  group('where a position is valid (the frame of the world today)', () {
    test('a generated world reaches +-1,000 tiles from the origin, a Europe world the same', () {
      for (final map in [TileMap(seed: 1), TileMap(seed: 1, scenario: TileMap.europeScenario)]) {
        for (final p in [const Position(x: 1000, y: 1000), const Position(x: -1000, y: -1000), const Position(x: 0, y: 0)]) {
          expect(map.isValidPosition(p), isTrue, reason: '$p');
        }
        for (final p in [const Position(x: 1001, y: 0), const Position(x: -1001, y: 0), const Position(x: 0, y: 1001), const Position(x: 0, y: -1001)]) {
          expect(map.isValidPosition(p), isFalse, reason: '$p');
        }
      }
    });
  });
}
