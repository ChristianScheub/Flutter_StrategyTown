// The map files through the real codec, the catalog and the engine (concept D-39, PR 2b): the 64 x 64 fixture
// (`test/fixtures`, made by `support/fixture_world.dart`) is loaded asynchronously like an asset, and a game
// plays on it. Also a world wider than the 2,001 tiles the engine allowed so far.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/fixture_world.dart';

/// The loader of the tests: reads the committed files of `test/fixtures`.
Future<Uint8List> _fixtureFiles(String key) async => File('test/fixtures/$key').readAsBytesSync();

void main() {
  setUp(WorldCatalog.reset);
  tearDown(WorldCatalog.reset);

  group('the committed fixture files', () {
    test('are what the codec writes for the formula (the format is locked by them)', () {
      expect(File('test/fixtures/fixture64.terrain.bin').readAsBytesSync(), FixtureWorld.terrainFile());
      expect(File('test/fixtures/fixture64.fixture_a.regions.bin').readAsBytesSync(), FixtureWorld.layerFile(a: true));
      expect(File('test/fixtures/fixture64.fixture_b.regions.bin').readAsBytesSync(), FixtureWorld.layerFile(a: false));
    });

    test('decode to the cells of the formula', () async {
      await Maps.ensureLoaded(FixtureWorld.mapId, layerId: FixtureWorld.layerAId, loader: _fixtureFiles);
      final world = Maps.worldOf(FixtureWorld.mapId), a = Maps.layerOf(FixtureWorld.layerAId);
      final kinds = FixtureWorld.kinds(), ids = FixtureWorld.regionsA(), mountains = FixtureWorld.mountains();
      for (var y = 0; y < FixtureWorld.height; y++) {
        for (var x = 0; x < FixtureWorld.width; x++) {
          final tx = FixtureWorld.originX + x, ty = FixtureWorld.originY + y, i = y * FixtureWorld.width + x;
          expect(world.kindAt(tx, ty), kinds[i], reason: 'kind $tx,$ty');
          expect(world.relief!.isMountain(tx, ty), mountains[i] == 1, reason: 'relief $tx,$ty');
          expect(a.rasterAt(tx, ty), ids[i], reason: 'region $tx,$ty');
        }
      }
      expect(a.regions.map((r) => r.name), FixtureWorld.layerA);
    });

    test('hold two layers over the one terrain map', () async {
      await Maps.ensureLoaded(FixtureWorld.mapId, layerId: FixtureWorld.layerAId, loader: _fixtureFiles);
      await Maps.ensureLoaded(FixtureWorld.mapId, layerId: FixtureWorld.layerBId, loader: _fixtureFiles);
      final a = Maps.layerOf(FixtureWorld.layerAId), b = Maps.layerOf(FixtureWorld.layerBId);
      expect(a.regions.length, 4);
      expect(b.regions.length, 2);
      expect(a.terrainId, b.terrainId);
      expect(a.terrainHash, b.terrainHash);
      expect(a.regions.first.sites.single.name, 'Northwest City');
      expect(b.regions.first.sites.single.name, 'West Town');
    });
  });

  group('a game map on the fixture world', () {
    late TileMap map;
    setUp(() async {
      await Maps.ensureLoaded(FixtureWorld.mapId, layerId: FixtureWorld.layerAId, loader: _fixtureFiles);
      map = TileMap.fixed(FixtureWorld.mapId, seed: 3);
    });

    TileType typeAt(int col, int row) => map.getTileAt(FixtureWorld.originX + col, FixtureWorld.originY + row).type;

    test('knows its id and the frame of its world', () {
      expect(map.mapId, FixtureWorld.mapId);
      expect(Maps.worldOf(FixtureWorld.mapId).frame, FixtureWorld.frame);
    });

    test('is water in the sea, the river and the lake; grass at the ford; land elsewhere', () {
      expect(typeAt(2, 2), TileType.water, reason: 'sea');
      expect(typeAt(16, 20), TileType.water, reason: 'river (column 16)');
      expect(typeAt(16, 40), TileType.grass, reason: 'ford');
      expect(typeAt(48, 48), TileType.water, reason: 'lake');
      expect(typeAt(60, 60), TileType.water, reason: 'sea beyond the land');
      expect(typeAt(40, 20), isNot(TileType.water), reason: 'land');
    });

    test('has mountains only where the relief has its ridge', () {
      var onRidge = 0, off = 0;
      for (var row = 0; row < FixtureWorld.height; row++) {
        for (var col = 0; col < FixtureWorld.width; col++) {
          final ridge = FixtureWorld.mountains()[row * FixtureWorld.width + col] == 1;
          final water = typeAt(col, row) == TileType.water;
          if (typeAt(col, row) == TileType.mountain) {
            ridge ? onRidge++ : off++;
          } else if (ridge && !water) {
            // A ridge tile that is not a mountain can only be one of the water tiles of the fixture.
            fail('the ridge tile $col,$row is ${typeAt(col, row)}');
          }
        }
      }
      expect(onRidge, greaterThan(20));
      expect(off, 0, reason: 'no mountain off the ridge: the ordinary generator\'s mountains are replaced by the real relief');
    });

    test('is outside its frame all sea, and a position is valid within 1,000 tiles', () {
      expect(map.getTileAt(500, 500).type, TileType.water);
      expect(map.isValidPosition(const Position(x: 999, y: -999)), isTrue);
      expect(map.isValidPosition(const Position(x: 1001, y: 0)), isFalse);
    });

    test('is saved with its id and loaded again only when its file is there', () async {
      final changed = map.withTile(map.getTileAt(0, 0).copyWith(hasBuilding: true));
      final json = changed.toJson();
      expect(json['scenario'], FixtureWorld.mapId);
      expect(TileMap.fromJson(json), changed);
      WorldCatalog.reset();
      expect(() => TileMap.fromJson(json), throwsA(isA<MapNotLoadedError>()), reason: 'the map is not loaded in this process (K-27)');
    });

    test('is a game state that saves and loads', () {
      GameRng.seed(1);
      final state = GameState.empty().copyWith(map: map);
      final back = GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);
      expect(back.map.mapId, FixtureWorld.mapId);
      expect(back.map, state.map);
    });

    test('the older constructor makes a loaded map too (it is not a name that is no map)', () {
      expect(TileMap(seed: 3, scenario: FixtureWorld.mapId).mapId, FixtureWorld.mapId);
      expect(TileMap(seed: 3, scenario: FixtureWorld.mapId), map);
    });
  });

  group('a world wider than the old limit', () {
    // 2,200 x 40 tiles of land, from x = -1100 to 1099: only the frame makes x > 1000 valid.
    const frame = WorldFrame(originX: -1100, originY: -20, width: 2200, height: 40);
    setUp(() async {
      final kinds = Uint8List(frame.width * frame.height)..fillRange(0, frame.width * frame.height, WorldKind.land);
      final file = MapCodec.encodeTerrain(id: 'wide', frame: frame, kinds: kinds, mountains: Uint8List(frame.width * frame.height));
      await Maps.ensureLoaded('wide', loader: (_) async => file);
    });

    test('accepts the tiles of its frame and nothing beyond it', () {
      final map = TileMap.fixed('wide', seed: 1);
      for (final (x, y) in [(1099, 19), (-1100, -20), (1001, 0), (-1050, 5)]) {
        expect(map.isValidPosition(Position(x: x, y: y)), isTrue, reason: '$x,$y');
      }
      for (final (x, y) in [(1100, 0), (-1101, 0), (1099, 25), (-1100, -21)]) {
        expect(map.isValidPosition(Position(x: x, y: y)), isFalse, reason: '$x,$y');
      }
      // The frame widens the old 1,000 box, it never narrows it: a tile above the frame but inside the box is valid.
      expect(map.isValidPosition(const Position(x: 0, y: 21)), isTrue);
    });

    test('has land in its far corners', () {
      final map = TileMap.fixed('wide', seed: 1);
      expect(map.getTileAt(1099, 19).type, isNot(TileType.water));
      expect(map.getTileAt(-1100, -20).type, isNot(TileType.water));
    });
  });

  test('a game on the map of Europe has the region layer of the countries, a free game none', () {
    expect(TileMap.generated(seed: 1).mapId, isNull);
    expect(GameState.empty().regionLayer, isNull);
    final europe = GameState.empty().copyWith(map: TileMap.fixed('europe', seed: 1));
    expect(europe.regionLayer?.id, Maps.europeModern);
    expect(europe.regionLayer?.regions.length, europeNations.length);
  });
}
