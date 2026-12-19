import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

TileMap _europe([int seed = 5]) => TileMap(seed: seed, scenario: TileMap.europeScenario);

void main() {
  final raster = EuropeRaster.instance;

  group('the map of Europe', () {
    test('has water where the raster has sea and land where it has land', () {
      final map = _europe();
      for (var y = raster.originY; y < raster.originY + raster.height; y += 3) {
        for (var x = raster.originX; x < raster.originX + raster.width; x += 3) {
          final water = map.getTileAt(x, y).type == TileType.water;
          expect(water, !raster.isLand(x, y), reason: '($x, $y)');
          expect(map.waterKindAt(x, y), raster.isLand(x, y) ? WorldKind.land : WorldKind.sea);
        }
      }
    });

    test('is sea outside the raster', () {
      final map = _europe();
      for (final p in [(-5000, 0), (0, 5000), (900, 900), (raster.originX - 1, 0)]) {
        expect(map.getTileAt(p.$1, p.$2).type, TileType.water);
      }
    });

    test('has the ordinary terrain on its land', () {
      // The same generator as the realistic world: where both have land, both give the same tile.
      final europe = _europe(7), realistic = TileMap(seed: 7);
      var compared = 0;
      for (var y = -150; y < 150; y += 2) {
        for (var x = -150; x < 150; x += 2) {
          if (!raster.isLand(x, y) || realistic.waterKindAt(x, y) != WorldKind.land) continue;
          final a = europe.getTileAt(x, y), b = realistic.getTileAt(x, y);
          expect((a.type, a.resourceType, a.resourceAmount), (b.type, b.resourceType, b.resourceAmount), reason: '($x, $y)');
          compared++;
        }
      }
      expect(compared, greaterThan(1000));
    });

    test('is the same for the same seed and differs in its land for another', () {
      List<TileType> row(TileMap m) => [for (var x = -100; x < 100; x++) m.getTileAt(x, 0).type];
      expect(row(_europe(3)), row(_europe(3)));
      expect(row(_europe(3)), isNot(row(_europe(4))));
    });

    test('gives every country room, wood, stone and food for its cities', () {
      for (final seed in [1, 2]) {
        final map = _europe(seed);
        final grass = List.filled(europeNations.length, 0);
        final resources = List.generate(europeNations.length, (_) => <ResourceType, int>{});
        for (var y = raster.originY; y < raster.originY + raster.height; y++) {
          for (var x = raster.originX; x < raster.originX + raster.width; x++) {
            final i = raster.nationIndexAt(x, y);
            if (i < 0) continue;
            final t = map.getTileAt(x, y);
            if (t.canBuildOn) grass[i]++;
            final r = t.resourceType;
            if (r != null) resources[i][r] = (resources[i][r] ?? 0) + 1;
          }
        }
        for (var i = 0; i < europeNations.length; i++) {
          final n = europeNations[i];
          // A city of level 1 needs 8 building sites of its own (`CityGrowth.minSitesFor`).
          expect(grass[i], greaterThan((1 + n.cities) * 8), reason: '${n.name} seed $seed');
          // Iron is only on mountains, and some small countries have none: the start adds it.
          for (final r in [ResourceType.wood, ResourceType.stone, ResourceType.food]) {
            expect(resources[i][r] ?? 0, greaterThan(0), reason: '${n.name} lacks $r, seed $seed');
          }
        }
      }
    });
  });

  group('the scenario of a map', () {
    test('is named, and a generated world has none', () {
      expect(_europe().scenario, 'europe');
      expect(TileMap(seed: 5).scenario, isNull);
      expect(TileMap(seed: 5, style: WorldStyle.classic).scenario, isNull);
      expect(TileMap(seed: 5, scenario: 'nowhere').scenario, isNull);
    });

    test('says which country a tile belongs to, on the map of Europe only', () {
      final map = _europe();
      final berlin = europeNations.firstWhere((n) => n.id == 'DEU').capital;
      expect(europeNations[map.nationIndexAt(berlin.x, berlin.y)].id, 'DEU');
      expect(map.nationIndexAt(5000, 5000), -1);
      expect(TileMap(seed: 5).nationIndexAt(berlin.x, berlin.y), -1);
    });

    test('survives JSON together with the changes made to the map', () {
      final berlin = europeNations.firstWhere((n) => n.id == 'DEU').capital;
      final changed = _europe().withTile(Tile(position: Position(x: berlin.x, y: berlin.y), type: TileType.grass, hasBuilding: true));
      final json = jsonDecode(jsonEncode(changed.toJson())) as Map<String, dynamic>;
      expect(json['scenario'], 'europe');
      final back = TileMap.fromJson(json);
      expect(back.scenario, 'europe');
      expect(back, changed);
      expect(back.getTileAt(berlin.x, berlin.y).hasBuilding, isTrue);
      expect(back.getTileAt(raster.originX - 1, 0).type, TileType.water);
    });

    test('is written to JSON only when there is one, so old saves are as they were', () {
      expect(TileMap(seed: 5).toJson().containsKey('scenario'), isFalse);
      expect(TileMap(seed: 5, style: WorldStyle.classic).toJson().containsKey('scenario'), isFalse);
      final old = TileMap.fromJson({'seed': 12, 'overrides': <String, dynamic>{}});
      expect(old.scenario, isNull);
      expect(old.style, WorldStyle.realistic);
    });

    test('makes maps differ, so a map of Europe is never equal to a generated one', () {
      expect(_europe(5), isNot(TileMap(seed: 5)));
      expect(_europe(5), _europe(5));
    });
  });
}
