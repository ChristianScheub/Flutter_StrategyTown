// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/founding_go_button.dart';
import 'package:flutter_city_frontend/widgets/founding_view.dart';
import 'package:flutter_city_frontend/widgets/map_description.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  Building cityAt(int x, int y, {String owner = 'ai_player'}) =>
      Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner);

  GameState game({int gap = 12, int settlerX = 14, bool fog = false}) {
    final s = world(testMap(size: 60), [unitAt(UnitType.settler, settlerX, 10, id: 's')],
        buildings: [cityAt(10, 10)]);
    return s.copyWith(cityGap: gap);
  }

  String cityName(GameState s) => CityArea.of(s).nameOf(s.buildings.single.id);

  group('FoundingView', () {
    test('none without a gap, or for a unit that is no settler', () {
      final s = game(gap: 0);
      expect(FoundingView.of(s, s, GameState.unitById(s.units, 's')), isNull);
      final g = game();
      final knight = unitAt(UnitType.knight, 14, 10, id: 'k');
      expect(FoundingView.of(g, g, knight), isNull);
      expect(FoundingView.of(g, g, null), isNull);
    });

    test('says how close, how far is needed, and to which city', () {
      final s = game();
      final v = FoundingView.of(s, s, GameState.unitById(s.units, 's'))!;
      expect(v.gap, 12);
      expect(v.messageAt(const Position(x: 14, y: 10)), 'Too close to ${cityName(s)}: distance 4, needed 12');
      expect(v.messageAt(const Position(x: 22, y: 10)), isNull);
      expect(v.sites, isEmpty);
    });

    test('a settler in reach of free land gets sites, and the button finds the nearest one', () {
      final s = game(settlerX: 14);
      final unit = GameState.unitById(s.units, 's')!;
      final far = const [Position(x: 21, y: 10), Position(x: 22, y: 10), Position(x: 12, y: 10)];
      final v = FoundingView.of(s, s, unit, reach: far)!;
      expect(v.sites, {const Position(x: 22, y: 10)});
      expect(FoundingGoButton.offeredFor(s, s, unit), isTrue);
      final site = FoundingGoButton.nearestSite(s, s, unit)!;
      expect(site.manhattanDistance(const Position(x: 10, y: 10)), 12);
      expect(BuildRules.cityGapKept(s, site), isTrue);
      // A settler on a free tile needs no way there.
      final free = game(settlerX: 24);
      expect(FoundingGoButton.offeredFor(free, free, GameState.unitById(free.units, 's')!), isFalse);
    });

    test('with fog of war only the cities the player knows are shown', () {
      final s = game();
      final unknown = s.copyWith(buildings: const []);
      final v = FoundingView.of(s, unknown, GameState.unitById(s.units, 's'))!;
      expect(v.cities, isEmpty);
      expect(v.messageAt(const Position(x: 14, y: 10)), isNull);
    });

    test('the settler panel names the city and the distance', () {
      final s = game();
      expect(FoundingView.blockedText(s, s, const Position(x: 14, y: 10)),
          'Too close to ${cityName(s)}: distance 4, needed 12');
      expect(FoundingView.blockedText(s, s, const Position(x: 30, y: 10)), isNull);
      expect(FoundingView.blockedText(game(gap: 0), game(gap: 0), const Position(x: 11, y: 10)), isNull);
    });
  });

  group('on the map', () {
    MapDescription map2d(GameState s, {FoundingView? founding}) => MapDescription(
          map: s.map,
          units: s.units.where((u) => u.ownerID == 'player').toList(),
          buildings: const [],
          cameraPosition: const Position(x: 10, y: 10),
          onTileTap: (_) {},
          onUnitTap: (_) {},
          onBuildingTap: (_) {},
          founding: founding,
        );

    testWidgets('the 3D map draws the ring and says why a tile is too close', (tester) async {
      final s = game();
      final v = FoundingView(gap: 30, cities: const [FoundingCity(Position(x: 10, y: 10), 'Testburg')], sites: {
        const Position(x: 40, y: 10),
      });
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: GameMap3D.fromDescription(map2d(s, founding: v)),
          ),
        ),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(GameMap3D.fromDescription(map2d(s, founding: v)).founding, same(v));
      await tester.tapAt(tester.getCenter(find.byType(GameMap3D)) + const Offset(40, 30));
      await tester.pump();
      expect(find.textContaining('Too close to Testburg: distance'), findsOneWidget);
      expect(find.textContaining(', needed 30'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(find.byKey(const ValueKey('founding-note')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
