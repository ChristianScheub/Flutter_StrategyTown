import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart' show TravelRoute;
import 'package:flutter_city_frontend/ui3d/plan/wall_plan.dart' show PlanSpot, PlanTile;
import 'package:flutter_city_frontend/ui3d/plan/wall_plan_draft.dart' show WallPlanView;
import 'package:flutter_city_frontend/ui3d/render/city_zones.dart';
import 'package:flutter_city_frontend/ui3d/render/defense_view.dart';
import 'package:flutter_city_frontend/ui3d/render/event_marks.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show PlacementGhost;
import 'package:flutter_city_frontend/ui_scene/overlays/defense_plan.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/event_plan.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/ghost_plan.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/ground_shapes.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/overlay_plan.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/travel_plan.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/zones_plan.dart';
import 'package:flutter_city_frontend/widgets/explore_marks.dart' show ExploreMark;
import 'package:flutter_city_frontend/widgets/founding_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

Position p(int x, int y) => Position(x: x, y: y);

double flat(double x, double z) => 0;

ShapeBuffer draw(OverlayPlan plan) {
  final out = ShapeBuffer();
  for (final _ in plan.build(out, flat)) {}
  return out;
}

Set<(int, int)> tilesUnder(ShapeBuffer b) => {
      for (final part in b.parts)
        for (var i = 0; i < part.vertexCount; i++)
          (part.positions[i * 3].round(), part.positions[i * 3 + 2].round()),
    };

void main() {
  group('rim and diamond helpers', () {
    test('rimSegments: four edges for one tile, none inside a block', () {
      expect(rimSegments({p(0, 0)}).length, 4);
      final block = {for (var x = 0; x < 3; x++) for (var y = 0; y < 3; y++) p(x, y)};
      expect(rimSegments(block).length, 12);
    });

    test('diamondTiles has 2r(r+1)+1 tiles', () {
      expect(diamondTiles(p(5, 5), 3).length, 25);
      expect(diamondTiles(p(5, 5), 0), {p(5, 5)});
    });

    test('capTiles stops at the limit', () {
      final many = [for (var i = 0; i < maxPlanTiles + 50; i++) p(i, 0)];
      expect(capTiles(many).length, maxPlanTiles);
    });
  });

  group('travel', () {
    final unit = UnitFactory.createUnit(UnitType.knight, p(2, 2), ownerID: 'me');

    test('nothing to show gives no plan', () {
      expect(TravelPlan.from(destinations: const [], routes: const [], units: [unit], exploreMarks: const []), isNull);
    });

    test('a route starts on the unit, its stops are the turn ends, a route of a missing unit is left out', () {
      final route = TravelRoute(unit.id, p(6, 2), [p(3, 2), p(4, 2), p(5, 2), p(6, 2)], const [1, 3]);
      final gone = TravelRoute('nobody', p(9, 9), [p(9, 9)], const [0]);
      final plan = TravelPlan.from(
        destinations: [p(6, 2), p(6, 2), p(9, 9)],
        routes: [route, gone],
        units: [unit],
        exploreMarks: const [],
      )!;
      expect(plan.routes.length, 1);
      expect(plan.routes.single.points.first, p(2, 2));
      expect(plan.routes.single.points.length, 5);
      expect(plan.routes.single.stops, [2, 4]);
      expect(plan.flags, {p(6, 2), p(9, 9)});
    });

    test('equal inputs give equal plans, a moved flag does not', () {
      TravelPlan make(int x) => TravelPlan.from(
          destinations: [p(x, 1)], routes: const [], units: const [], exploreMarks: [ExploreMark('u', p(0, 0), p(3, 3))])!;
      expect(make(4), make(4));
      expect(make(4).hashCode, make(4).hashCode);
      expect(make(4), isNot(make(5)));
    });

    test('it draws the flags and a line that reaches from the unit to the goal', () {
      final route = TravelRoute(unit.id, p(5, 2), [p(3, 2), p(4, 2), p(5, 2)], const [2]);
      final plan = TravelPlan.from(destinations: [p(5, 2)], routes: [route], units: [unit], exploreMarks: const [])!;
      final b = draw(plan);
      expect(b.isEmpty, isFalse);
      final xs = [for (final part in b.parts) for (var i = 0; i < part.vertexCount; i++) part.positions[i * 3]];
      expect(xs.reduce((a, c) => a < c ? a : c), lessThanOrEqualTo(2.0));
      expect(xs.reduce((a, c) => a > c ? a : c), greaterThanOrEqualTo(5.0));
    });

    test('exploring: a dashed line and a flag at the goal', () {
      final plan = TravelPlan.from(
          destinations: const [], routes: const [], units: const [], exploreMarks: [ExploreMark('u', p(0, 0), p(6, 0))])!;
      expect(plan.explores, [(p(0, 0), p(6, 0))]);
      expect(draw(plan).isEmpty, isFalse);
    });

    test('build yields in steps, so it can be sliced', () {
      final plan = TravelPlan(flags: {p(1, 1), p(2, 2), p(3, 3)});
      expect(plan.build(ShapeBuffer(), flat).length, 3);
    });
  });

  group('zones', () {
    test('no zones and no founding give no plan', () {
      expect(ZonesPlan.of(null, null), isNull);
      expect(ZonesPlan.of(const CityZoneView(), null), isNull);
    });

    test('own tiles are filled and rimmed; spots add a ring', () {
      final z = CityZoneView(own: {p(0, 0), p(1, 0)}, spots: [p(2, 0)]);
      final plan = ZonesPlan.of(z, null)!;
      expect(plan.own.length, 2);
      final b = draw(plan);
      expect(b.isEmpty, isFalse);
      expect(tilesUnder(b), contains((0, 0)));
    });

    test('foreign tiles take the colour of their owner, a second owner another colour', () {
      final z = CityZoneView(foreign: {p(0, 0): 'a', p(5, 5): 'b'});
      final plan = ZonesPlan.of(z, null)!;
      expect(plan.foreign.values.toSet().length, 2);
    });

    test('founding: sites are filled, each city blocks tiles closer than the gap', () {
      final f = FoundingView(gap: 3, cities: [FoundingCity(p(10, 10), 'A')], sites: {p(0, 0), p(1, 0)});
      final plan = ZonesPlan.of(null, f)!;
      expect(plan.sites.length, 2);
      expect(plan.gap, 3);
      final b = draw(plan);
      final tiles = tilesUnder(b);
      expect(tiles, contains((10, 10)));
      expect(tiles, contains((12, 10))); // distance 2 < 3
      expect(tiles, contains((0, 0)));
    });

    test('equality compares the contents', () {
      ZonesPlan? make(int x) => ZonesPlan.of(CityZoneView(own: {p(x, 0)}), null);
      expect(make(1), make(1));
      expect(make(1), isNot(make(2)));
    });
  });

  group('defence', () {
    test('an empty view gives no plan', () {
      expect(DefensePlan.of(null), isNull);
      expect(DefensePlan.of(const DefenseView()), isNull);
    });

    test('the reach of a tower is its diamond; danger tiles are drawn on their own', () {
      final view = DefenseView(rings: [TowerReach(p(5, 5), 2, 'me')], danger: {p(9, 9): 12});
      final plan = DefensePlan.of(view)!;
      expect(plan.areas.single.tiles.length, 13);
      expect(plan.danger, {p(9, 9): 12});
      final tiles = tilesUnder(draw(plan));
      expect(tiles, contains((5, 5)));
      expect(tiles, contains((7, 5)));
      expect(tiles, contains((9, 9)));
      expect(tiles, isNot(contains((8, 8))));
    });

    test('equal views give equal plans', () {
      DefensePlan? make(int r) => DefensePlan.of(DefenseView(rings: [TowerReach(p(0, 0), r, 'me')]));
      expect(make(2), make(2));
      expect(make(2), isNot(make(3)));
    });
  });

  group('placing', () {
    final wall = WallPlanView.of([
      PlanTile(p(0, 0), PlanSpot.wall),
      PlanTile(p(1, 0), PlanSpot.wall),
      PlanTile(p(2, 0), PlanSpot.built),
      PlanTile(p(3, 0), PlanSpot.gate),
      PlanTile(p(4, 0), PlanSpot.barrier),
      PlanTile(p(5, 0), PlanSpot.blocked),
    ], next: p(1, 0));

    test('nothing gives no plan; an empty wall plan counts as nothing', () {
      expect(GhostPlan.of(null, const [], null), isNull);
      expect(GhostPlan.of(null, const [], WallPlanView.of(const [])), isNull);
    });

    test('a ghost draws a frame and a box, green and red differ', () {
      final ok = draw(GhostPlan.of(PlacementGhost(BuildingType.barracks, p(3, 3), ok: true), const [], null)!);
      final bad = draw(GhostPlan.of(PlacementGhost(BuildingType.barracks, p(3, 3), ok: false), const [], null)!);
      expect(ok.triangleCount, bad.triangleCount);
      expect(ok.parts.single.colors, isNot(bad.parts.single.colors));
      expect(tilesUnder(ok), contains((3, 3)));
      // The box rises above the tile.
      final ys = [for (var i = 0; i < ok.vertexCount; i++) ok.parts.single.positions[i * 3 + 1]];
      expect(ys.reduce((a, b) => a > b ? a : b), greaterThan(0.5));
    });

    test('a tower or fortress that can be built also draws the ring of what it would claim; a wall, a farm and a refused tower do not', () {
      int triangles(BuildingType t, {bool ok = true}) =>
          draw(GhostPlan.of(PlacementGhost(t, p(3, 3), ok: ok), const [], null)!).triangleCount;
      expect(triangles(BuildingType.defensiveTower), greaterThan(triangles(BuildingType.wall)));
      expect(triangles(BuildingType.fortress), greaterThan(triangles(BuildingType.defensiveTower)), reason: 'its diamond is larger');
      expect(triangles(BuildingType.farm), triangles(BuildingType.wall), reason: 'an outpost claims little: no ring');
      expect(triangles(BuildingType.defensiveTower, ok: false), triangles(BuildingType.wall), reason: 'it cannot go there: no ring');
      final ring = draw(GhostPlan.of(PlacementGhost(BuildingType.defensiveTower, p(3, 3), ok: true), const [], null)!);
      // The tower claims a diamond of radius 2 round its tile.
      expect(tilesUnder(ring), contains((3, 5)));
    });

    test('a wall plan draws every tile except a built wall; walls to build get a block', () {
      final plan = GhostPlan.of(null, const [], wall)!;
      final tiles = tilesUnder(draw(plan));
      for (final x in [0, 1, 3, 4, 5]) {
        expect(tiles, contains((x, 0)), reason: 'tile $x');
      }
      expect(tiles, isNot(contains((2, 0))));
    });

    test('equal inputs give equal plans, another next wall does not', () {
      final a = GhostPlan.of(PlacementGhost(BuildingType.wall, p(1, 1), ok: true), const [], wall);
      final b = GhostPlan.of(PlacementGhost(BuildingType.wall, p(1, 1), ok: true), const [], wall);
      expect(a, b);
      final other = WallPlanView.of(wall.tiles, next: p(0, 0));
      expect(a, isNot(GhostPlan.of(PlacementGhost(BuildingType.wall, p(1, 1), ok: true), const [], other)));
    });

    test('planned buildings are drawn gold with a box each', () {
      final plan = GhostPlan.of(null, [PlacementGhost(BuildingType.farm, p(7, 7), ok: true)], null)!;
      expect(tilesUnder(draw(plan)), contains((7, 7)));
    });
  });

  group('event marks', () {
    test('no marks give no plan', () {
      expect(EventPlan.of(null), isNull);
      expect(EventPlan.of(const EventMarks()), isNull);
    });

    test('every kind of mark is drawn on its tile', () {
      final marks = EventMarks(
        mud: [p(0, 0)],
        seabed: [p(1, 0)],
        zone: [p(2, 0)],
        flooded: [p(3, 0)],
        rings: [RingMark(p(4, 0), 2, centre: true), RingMark(p(5, 0), 2)],
        plague: [p(6, 0)],
        sick: [p(7, 0)],
        aura: [p(8, 0)],
        bearer: p(9, 0),
        ruins: [RuinMark(p(10, 0), sword: true), RuinMark(p(11, 0), sword: false)],
      );
      final plan = EventPlan.of(marks)!;
      final tiles = tilesUnder(draw(plan));
      for (var x = 0; x <= 11; x++) {
        expect(tiles, contains((x, 0)), reason: 'tile $x');
      }
    });

    test('the middle of a meteorite ring shows one post per round left', () {
      EventPlan one(int rounds) => EventPlan.of(EventMarks(rings: [RingMark(p(0, 0), rounds, centre: true)]))!;
      expect(draw(one(2)).triangleCount - draw(one(1)).triangleCount, 10);
    });

    test('equality compares the marks', () {
      EventPlan? make(int x) => EventPlan.of(EventMarks(zone: [p(x, 0)]));
      expect(make(1), make(1));
      expect(make(1), isNot(make(2)));
    });
  });
}
