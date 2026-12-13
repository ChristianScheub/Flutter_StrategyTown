import 'package:game_core/game_core.dart';
import 'package:game_core/src/rules/city_growth.dart';
import 'package:test/test.dart';

void main() {
  group('radius of a city', () {
    test('table of the levels 1..70', () {
      const expected = {
        1: 2, 2: 2, 3: 3, 4: 3, 5: 4, 6: 4, 7: 5, 8: 5, 9: 6, 10: 6,
        11: 7, 12: 7, 13: 7, 14: 7, 15: 8, 18: 8, 19: 9, 22: 9, 23: 10,
        30: 11, 31: 12, 62: 19, 63: 20, 64: 20, 70: 20,
      };
      for (final e in expected.entries) {
        expect(CityGrowth.radiusFor(e.key), e.value, reason: 'level ${e.key}');
        expect(CityArea.radiusFor(e.key), e.value);
      }
      var last = 2;
      for (var l = 1; l <= 70; l++) {
        final r = CityGrowth.radiusFor(l);
        expect(r, greaterThanOrEqualTo(last));
        expect(r - last, lessThanOrEqualTo(1));
        expect(r, lessThanOrEqualTo(20));
        last = r;
      }
      expect(CityGrowth.radiusFor(63), CityGrowth.maxRadius);
      expect(CityGrowth.radiusFor(62), 19);
    });

    test('minimum building sites grow with the radius, 8 / 12 / 16 as ever', () {
      expect([CityGrowth.minSitesFor(1), CityGrowth.minSitesFor(3), CityGrowth.minSitesFor(5)], [8, 12, 16]);
      expect(CityGrowth.minSitesFor(63), 80);
    });
  });

  group('upgrade costs of a city', () {
    Building cityAt(int level) =>
        Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'p').copyWith(level: level);

    int total(Building b) => b.getUpgradeCost().values.fold(0, (a, c) => a + c);

    test('levels 1-4 keep the old costs', () {
      expect(total(cityAt(1)), 375);
      expect(total(cityAt(4)), 600);
    });

    test('from level 5 on they grow by 1.8 per level plus 1.5 at a radius step; table', () {
      var sum = 0;
      for (var l = 1; l < 30; l++) {
        sum += total(cityAt(l));
        if ([5, 8, 10, 12, 15, 20, 25, 30].contains(l + 1)) {
          // ignore: avoid_print
          print('to level ${l + 1}: upgrade ${total(cityAt(l))}, total $sum');
        }
      }
      var prev = 0;
      for (var l = 1; l <= 30; l++) {
        final c = total(cityAt(l));
        expect(c, greaterThan(prev), reason: 'level $l');
        if (l >= 6) expect(c / prev, greaterThanOrEqualTo(1.19), reason: 'level $l');
        prev = c;
      }
      // About one round of income of a computer player (~40k) up to level 10.
      var upTo10 = 0;
      for (var l = 1; l < 10; l++) {
        upTo10 += total(cityAt(l));
      }
      expect(upTo10, inInclusiveRange(30000, 60000));
    });

    test('never overflows the store limit and ends at a maximum', () {
      for (var l = 1; l <= 70; l++) {
        for (final v in cityAt(l).getUpgradeCost().values) {
          expect(v, lessThanOrEqualTo(Resource.maxAmount * 2));
          expect(v, greaterThan(0));
        }
      }
      expect(cityAt(10).atMaxLevel, isFalse);
      expect(cityAt(CityGrowth.maxLevel).atMaxLevel, isTrue);
      expect(cityAt(45).atMaxLevel, isTrue);
    });

    test('health grows 1.2 per level', () {
      var b = cityAt(1);
      for (var i = 1; i < 10; i++) {
        b = b.upgrade();
      }
      expect(b.maxHealth, closeTo(200 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2 * 1.2, 15));
    });
  });
}
