import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

TileMap _europe([int seed = 5]) => TileMap(seed: seed, scenario: TileMap.europeScenario);

void main() {
  final raster = EuropeRaster.instance;

  group('the map of Europe', () {
    test('has water where the raster has sea, a river or a lake and land where it has land or a ford', () {
      final map = _europe();
      for (var y = raster.originY; y < raster.originY + raster.height; y += 2) {
        for (var x = raster.originX; x < raster.originX + raster.width; x += 2) {
          final wet = !raster.isLand(x, y) || raster.waterAt(x, y) == 1 || raster.waterAt(x, y) == 2;
          expect(map.getTileAt(x, y).type == TileType.water, wet, reason: '($x, $y)');
          final kind = !raster.isLand(x, y)
              ? WorldKind.sea
              : switch (raster.waterAt(x, y)) { 1 => WorldKind.river, 2 => WorldKind.lake, 3 => WorldKind.ford, _ => WorldKind.land };
          expect(map.waterKindAt(x, y), kind, reason: '($x, $y)');
        }
      }
    });

    test('is sea outside the raster', () {
      final map = _europe();
      for (final p in [(-5000, 0), (0, 5000), (900, 900), (raster.originX - 1, 0)]) {
        expect(map.getTileAt(p.$1, p.$2).type, TileType.water);
      }
    });

    test('has the ordinary terrain on its land, apart from the mountains and the water', () {
      // The same generator as the realistic world: where both have plain land, both give the same tile
      // (the generator's own mountains are replaced by the real ranges).
      final europe = _europe(7), realistic = TileMap(seed: 7);
      var compared = 0;
      for (var y = -150; y < 150; y += 2) {
        for (var x = -150; x < 150; x += 2) {
          if (!raster.isLand(x, y) || raster.terrainAt(x, y) != 0 || realistic.waterKindAt(x, y) != WorldKind.land) continue;
          if (realistic.getTileAt(x, y).type == TileType.mountain) continue;
          final a = europe.getTileAt(x, y), b = realistic.getTileAt(x, y);
          expect((a.type, a.resourceType, a.resourceAmount), (b.type, b.resourceType, b.resourceAmount), reason: '($x, $y)');
          compared++;
        }
      }
      expect(compared, greaterThan(1000));
    });

    test('has the real mountains as mountains (a few with iron, which can be walked) and none of its own', () {
      final map = _europe(3);
      var mountains = 0, iron = 0;
      for (var y = raster.originY; y < raster.originY + raster.height; y++) {
        for (var x = raster.originX; x < raster.originX + raster.width; x++) {
          final t = map.getTileAt(x, y);
          if (raster.isMountain(x, y)) {
            mountains++;
            expect(t.type, TileType.mountain, reason: '($x, $y)');
            if (t.resourceType == ResourceType.iron) {
              iron++;
              expect(t.isWalkable, isTrue);
            } else {
              expect(t.isWalkable, isFalse);
            }
          } else if (raster.isLand(x, y)) {
            expect(t.type, isNot(TileType.mountain), reason: 'no mountain of the generator at ($x, $y)');
          }
        }
      }
      expect(mountains, greaterThan(2500));
      expect(iron / mountains, inInclusiveRange(0.2, 0.4), reason: 'about three in ten hold iron');
    });

    test('has rivers and lakes as water, and fords that can be walked', () {
      final map = _europe(3);
      var fords = 0;
      for (var y = raster.originY; y < raster.originY + raster.height; y += 1) {
        for (var x = raster.originX; x < raster.originX + raster.width; x += 1) {
          switch (raster.waterAt(x, y)) {
            case 1:
            case 2:
              expect(map.getTileAt(x, y).type, TileType.water);
            case 3:
              fords++;
              expect(map.getTileAt(x, y).isWalkable, isTrue);
              expect(map.waterKindAt(x, y), WorldKind.ford);
          }
        }
      }
      expect(fords, greaterThan(150));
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
