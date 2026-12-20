import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

void main() {
  group('WorldFrame', () {
    const frame = WorldFrame(originX: -10, originY: 5, width: 20, height: 8, kmPerTile: 2);

    test('knows its corners', () {
      expect((frame.minX, frame.minY, frame.maxX, frame.maxY), (-10, 5, 9, 12));
    });

    test('contains exactly the tiles inside it', () {
      expect(frame.contains(-10, 5), isTrue);
      expect(frame.contains(9, 12), isTrue);
      expect(frame.contains(10, 12), isFalse);
      expect(frame.contains(9, 13), isFalse);
      expect(frame.contains(-11, 5), isFalse);
      expect(frame.contains(-10, 4), isFalse);
    });

    test('is a value', () {
      expect(frame, const WorldFrame(originX: -10, originY: 5, width: 20, height: 8, kmPerTile: 2));
      expect(frame, isNot(const WorldFrame(originX: -10, originY: 5, width: 20, height: 9, kmPerTile: 2)));
      expect(frame.hashCode, const WorldFrame(originX: -10, originY: 5, width: 20, height: 8, kmPerTile: 2).hashCode);
    });
  });

  group('the built-in maps', () {
    test('Europe is built in and the others are not', () {
      expect(Maps.isBuiltIn(Maps.europe), isTrue);
      expect(Maps.isBuiltIn('mars'), isFalse);
      expect(Maps.worldOf(Maps.europe), same(EuropeWorld.instance));
    });

    test('a map that is not there is a typed error, never another world', () {
      expect(() => Maps.worldOf('mars'), throwsA(isA<MapNotLoadedError>().having((e) => e.mapId, 'mapId', 'mars')));
    });
  });

  group('what a world says about itself', () {
    test('Europe has its frame (592 x 517 tiles of 8 km), a relief and countries', () {
      final w = EuropeWorld.instance;
      expect(w.frame, const WorldFrame(originX: -296, originY: -258, width: 592, height: 517, kmPerTile: 8));
      expect(w.relief, isNotNull);
      expect(w.kindAt(w.frame!.minX - 5, 0), WorldKind.sea, reason: 'sea outside the raster');
      expect(w.nationIndexAt(0, 0), greaterThanOrEqualTo(-1));
      expect([for (var x = -296; x < 296; x += 4) w.nationIndexAt(x, 0)].any((i) => i >= 0), isTrue, reason: 'some tile on the row belongs to a country');
    });

    test('the generated world has no frame and no relief of its own', () {
      final w = WorldGen(7);
      expect(w.frame, isNull);
      expect(w.relief, isNull);
      expect(w.nationIndexAt(0, 0), -1);
    });

    test('the relief of Europe finds mountains (the Alps) and not the sea', () {
      final relief = EuropeWorld.instance.relief!;
      var mountains = 0;
      for (var y = -258; y < 259; y += 3) {
        for (var x = -296; x < 296; x += 3) {
          if (relief.isMountain(x, y)) mountains++;
        }
      }
      expect(mountains, greaterThan(100));
    });
  });
}
