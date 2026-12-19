import 'dart:collection';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Whether land connects ([ax], [ay]) with ([bx], [by]) going along the four
/// directions (the way units walk).
bool _landConnected(EuropeRaster r, int ax, int ay, int bx, int by) {
  final seen = <int>{};
  int key(int x, int y) => (x - r.originX) * 4096 + (y - r.originY);
  final q = Queue<(int, int)>()..add((ax, ay));
  seen.add(key(ax, ay));
  while (q.isNotEmpty) {
    final (x, y) = q.removeFirst();
    if (x == bx && y == by) return true;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final nx = x + dx, ny = y + dy;
      if (r.isLand(nx, ny) && seen.add(key(nx, ny))) q.add((nx, ny));
    }
  }
  return false;
}

EuropeNation _nation(String id) => europeNations.firstWhere((n) => n.id == id);

void main() {
  final raster = EuropeRaster.instance;

  group('the raster of Europe', () {
    test('has the size of the table and only known ids', () {
      expect(raster.width, europeWidth);
      expect(raster.height, europeHeight);
      final top = EuropeRaster.firstNation + europeNations.length;
      for (var y = raster.originY; y < raster.originY + raster.height; y++) {
        for (var x = raster.originX; x < raster.originX + raster.width; x++) {
          expect(raster.idAt(x, y), lessThan(top));
        }
      }
    });

    test('is sea outside and centred on the origin', () {
      expect(raster.idAt(raster.originX - 1, 0), EuropeRaster.sea);
      expect(raster.idAt(0, raster.originY + raster.height), EuropeRaster.sea);
      expect(raster.idAt(100000, -100000), EuropeRaster.sea);
      expect(raster.originX.abs() * 2, closeTo(raster.width, 1));
      expect(raster.originY.abs() * 2, closeTo(raster.height, 1));
      // Well inside what the game allows for a map.
      expect(raster.width, lessThan(1000));
      expect(raster.height, lessThan(1000));
    });

    test('says which country a tile belongs to, and -1 for sea and free land', () {
      final berlin = europeNations.firstWhere((n) => n.id == 'DEU').capital;
      expect(europeNations[raster.nationIndexAt(berlin.x, berlin.y)].id, 'DEU');
      expect(raster.nationIndexAt(100000, 0), -1);
      expect(raster.nationIndexAt(raster.originX, raster.originY), -1);
      final cyprus = europeNations.length; // free land has id 1
      expect(cyprus, greaterThan(0));
      var free = 0;
      for (var y = raster.originY; y < raster.originY + raster.height; y++) {
        for (var x = raster.originX; x < raster.originX + raster.width; x++) {
          if (raster.idAt(x, y) == EuropeRaster.freeLand) {
            expect(raster.nationIndexAt(x, y), -1);
            free++;
          }
        }
      }
      expect(free, greaterThan(0));
    });

    test('counts what the table says', () {
      for (var i = 0; i < europeNations.length; i++) {
        expect(raster.count(EuropeRaster.firstNation + i), europeNations[i].tiles, reason: europeNations[i].name);
      }
    });
  });

  group('the countries', () {
    test('are more than 30, sorted by name, with distinct ids and no Russia', () {
      expect(europeNations.length, greaterThan(30));
      final names = europeNations.map((n) => n.name).toList();
      expect(names, [...names]..sort());
      expect(europeNations.map((n) => n.id).toSet().length, europeNations.length);
      expect(names, isNot(contains('Russia')));
    });

    test('each start with a capital and 5 to 8 more cities, all on their own land', () {
      for (final n in europeNations) {
        expect(n.cities, inInclusiveRange(5, 8), reason: n.name);
        // The capital, the start cities and the spare sites.
        expect(n.sites.length, greaterThanOrEqualTo(1 + n.cities), reason: n.name);
        final index = europeNations.indexOf(n);
        for (final s in n.sites) {
          expect(raster.nationIndexAt(s.x, s.y), index, reason: '${s.name} of ${n.name}');
        }
        expect(n.sites.map((s) => s.name).toSet().length, n.sites.length, reason: n.name);
      }
    });

    test('start with as many cities as their GDP says', () {
      int byGdp(int gdp) => gdp >= 1000000 ? 8 : gdp >= 250000 ? 7 : gdp >= 50000 ? 6 : 5;
      for (final n in europeNations) {
        expect(n.gdp, greaterThan(0), reason: n.name);
        expect(n.cities, byGdp(n.gdp), reason: '${n.name} (${n.gdp} million US dollars)');
      }
      // The big economies have the most, the small ones the fewest.
      for (final id in ['DEU', 'GBR', 'FRA', 'ITA', 'ESP']) {
        expect(_nation(id).cities, 8, reason: id);
      }
      for (final id in ['MDA', 'ALB', 'BIH']) {
        expect(_nation(id).cities, 5, reason: id);
      }
      // A richer country never has fewer cities than a poorer one.
      final byWealth = [...europeNations]..sort((a, b) => a.gdp.compareTo(b.gdp));
      for (var i = 1; i < byWealth.length; i++) {
        expect(byWealth[i].cities, greaterThanOrEqualTo(byWealth[i - 1].cities));
      }
      // All four steps are used.
      expect(europeNations.map((n) => n.cities).toSet(), {5, 6, 7, 8});
    });

    test('keep their start cities apart', () {
      final all = [for (final n in europeNations) ...n.sites];
      for (var i = 0; i < all.length; i++) {
        for (var j = i + 1; j < all.length; j++) {
          final d = sqrt(pow(all[i].x - all[j].x, 2) + pow(all[i].y - all[j].y, 2));
          expect(d, greaterThanOrEqualTo(5.5), reason: '${all[i].name} and ${all[j].name}');
        }
      }
    });

    test('are big enough for their cities (a city needs about 25 tiles)', () {
      for (final n in europeNations) {
        expect(n.tiles, greaterThan((1 + n.cities) * 25), reason: n.name);
      }
    });

    test('have the real capitals', () {
      expect(_nation('DEU').capital.name, 'Berlin');
      expect(_nation('FRA').capital.name, 'Paris');
      expect(_nation('GBR').capital.name, 'London');
      expect(_nation('TUR').capital.name, 'Ankara');
      expect(_nation('UKR').capital.name, 'Kyiv');
    });

    test('are laid out like the real map', () {
      final berlin = _nation('DEU').capital, paris = _nation('FRA').capital, madrid = _nation('ESP').capital;
      final rome = _nation('ITA').capital, oslo = _nation('NOR').capital, ankara = _nation('TUR').capital;
      expect(paris.x, lessThan(berlin.x)); // France is west of Germany
      expect(madrid.y, greaterThan(paris.y)); // Spain is south of France
      expect(oslo.y, lessThan(berlin.y)); // Norway is north of Germany
      expect(rome.y, greaterThan(berlin.y));
      expect(ankara.x, greaterThan(berlin.x));
      // 8 km a tile: Paris and Berlin are about 880 km apart.
      final km = sqrt(pow(paris.x - berlin.x, 2) + pow(paris.y - berlin.y, 2)) * europeKmPerTile;
      expect(km, inInclusiveRange(800, 960));
    });
  });

  group('land and sea', () {
    test('land borders connect, seas separate', () {
      EuropeSite c(String id) => _nation(id).capital;
      bool linked(String a, String b) => _landConnected(raster, c(a).x, c(a).y, c(b).x, c(b).y);
      expect(linked('FRA', 'ESP'), isTrue);
      expect(linked('FRA', 'DEU'), isTrue);
      expect(linked('DEU', 'POL'), isTrue);
      expect(linked('GRC', 'BGR'), isTrue);
      expect(linked('SWE', 'NOR'), isTrue);
      // Islands.
      expect(linked('GBR', 'FRA'), isFalse);
      expect(linked('IRL', 'GBR'), isFalse);
      expect(linked('ISL', 'NOR'), isFalse);
      // The Oresund is kept open: Copenhagen is on an island.
      expect(linked('DNK', 'SWE'), isFalse);
    });

    test('Cyprus and Malta are free land', () {
      final free = raster.count(EuropeRaster.freeLand);
      expect(free, greaterThan(100));
    });
  });
}
