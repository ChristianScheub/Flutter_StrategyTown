import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/objects_plan.dart';

void main() {
  group('tierForLevel', () {
    test('1-3 -> 1, 4-7 -> 2, 8+ -> 3', () {
      expect([1, 2, 3].map(tierForLevel), [1, 1, 1]);
      expect([4, 5, 7].map(tierForLevel), [2, 2, 2]);
      expect([8, 9, 20].map(tierForLevel), [3, 3, 3]);
    });
  });

  group('ObjectsSelection', () {
    final own = Building.create(BuildingType.cityCenter, const Position(x: 5, y: 5), ownerID: 'me');
    final far = Building.create(BuildingType.farm, const Position(x: 90, y: 90), ownerID: 'me');
    final foe = Building.create(BuildingType.farm, const Position(x: 8, y: 5), ownerID: 'ai');
    final myUnit = UnitFactory.createUnit(UnitType.knight, const Position(x: 6, y: 5), ownerID: 'me');
    final foeUnit = UnitFactory.createUnit(UnitType.archer, const Position(x: 7, y: 6), ownerID: 'ai');

    test('concealment fades only the marked own ship, independently of fog', () {
      final sub = UnitFactory.createUnit(UnitType.submarine, myUnit.position, ownerID: 'me');
      final selection = ObjectsSelection.select(
        buildings: [],
        enemyBuildings: [],
        units: [sub, myUnit],
        enemyUnits: [foeUnit],
        concealed: {sub.id, foeUnit.id},
        center: myUnit.position,
        radius: 20,
      );
      expect(selection.units.where((u) => u.dimmed).map((u) => u.id), [sub.id]);
    });

    ObjectsSelection run({bool Function(Position)? inSight, bool Function(Position)? explored, double r = 20}) =>
        ObjectsSelection.select(
          buildings: [own, far],
          enemyBuildings: [foe],
          units: [myUnit],
          enemyUnits: [foeUnit],
          center: const Position(x: 5, y: 5),
          radius: r,
          inSight: inSight,
          explored: explored,
        );

    test('keeps what is within the view radius', () {
      final s = run();
      expect(s.buildings.map((b) => b.id), containsAll([own.id, foe.id]));
      expect(s.buildings.map((b) => b.id), isNot(contains(far.id)));
      expect(s.units.length, 2);
      expect(run(r: 1.5).units.length, 1);
    });

    test('kind is the building type name', () {
      expect(run().buildings.firstWhere((b) => b.id == own.id).kind, 'cityCenter');
    });

    test('without fog nothing is dimmed', () {
      expect(run().buildings.every((b) => !b.dimmed), isTrue);
    });

    test('opponents out of sight are dimmed, own things never', () {
      final s = run(inSight: (_) => false);
      expect(s.buildings.firstWhere((b) => b.id == foe.id).dimmed, isTrue);
      expect(s.buildings.firstWhere((b) => b.id == own.id).dimmed, isFalse);
      expect(s.units.firstWhere((u) => u.id == foeUnit.id).dimmed, isTrue);
      expect(s.units.firstWhere((u) => u.id == myUnit.id).dimmed, isFalse);
    });

    test('opponents in sight are not dimmed; explored is used without sight', () {
      expect(run(inSight: (_) => true).units.every((u) => !u.dimmed), isTrue);
      expect(run(explored: (_) => false).units.firstWhere((u) => !u.own).dimmed, isTrue);
      expect(run(explored: (_) => true).units.every((u) => !u.dimmed), isTrue);
    });
  });

  group('reconcile', () {
    const c = math.Point(0, 0);
    test('removes the gone and the changed, creates the new', () {
      final r = reconcile(
        current: {'a': 'm1', 'b': 'm1', 'c': 'm1'},
        wanted: {'a': 'm1', 'b': 'm2', 'd': 'm1'},
        positions: {'b': const math.Point(1, 0), 'd': const math.Point(2, 0)},
        center: c,
        budget: 10,
      );
      expect(r.remove..sort(), ['b', 'c']);
      expect(r.create, ['b', 'd']);
    });

    test('budget limits creations, nearest first', () {
      final r = reconcile(
        current: {},
        wanted: {'far': 'm', 'near': 'm', 'mid': 'm'},
        positions: {
          'far': const math.Point(9, 0),
          'near': const math.Point(1, 0),
          'mid': const math.Point(4, 0),
        },
        center: c,
        budget: 2,
      );
      expect(r.create, ['near', 'mid']);
    });

    test('pending keys are not started again; budget 0 creates none', () {
      final w = {'a': 'm'};
      expect(reconcile(current: {}, wanted: w, positions: {}, center: c, budget: 5, pending: {'a'}).create, isEmpty);
      expect(reconcile(current: {}, wanted: w, positions: {}, center: c, budget: 0).create, isEmpty);
      expect(reconcile(current: {}, wanted: w, positions: {}, center: c, budget: -2).create, isEmpty);
    });
  });

  group('UnitMotion', () {
    test('a new unit just stands', () {
      final m = UnitMotion()..observe('u', 3, 4, 10);
      expect(m.position('u', 10), const math.Point(3.0, 4.0));
      expect(m.isGliding('u', 10), isFalse);
    });

    test('glides to a new tile in 0.35 s, easing in and out', () {
      final m = UnitMotion()..observe('u', 0, 0, 0);
      m.observe('u', 2, 0, 1);
      expect(m.position('u', 1).x, 0);
      expect(m.isGliding('u', 1.1), isTrue);
      final half = m.position('u', 1 + UnitMotion.glideSeconds / 2).x;
      expect(half, closeTo(1.0, 1e-9));
      expect(m.position('u', 1 + UnitMotion.glideSeconds).x, 2);
      expect(m.isGliding('u', 1.5), isFalse);
      // Slow at the ends: a tenth of the way is less than a tenth of the distance.
      expect(m.position('u', 1 + UnitMotion.glideSeconds * 0.1).x, lessThan(0.2));
    });

    test('does not depend on the frame rate', () {
      math.Point<double> at(List<double> frames) {
        final m = UnitMotion()..observe('u', 0, 0, 0);
        for (final t in frames) {
          m.observe('u', 1, 0, t);
        }
        return m.position('u', 0.2);
      }

      expect(at([0.1]).x, closeTo(at([0.1, 0.12, 0.15, 0.17]).x, 1e-12));
    }); 

    test('a new target while gliding starts from where it was drawn', () {
      final m = UnitMotion()..observe('u', 0, 0, 0);
      m.observe('u', 4, 0, 0);
      final mid = m.position('u', 0.175).x;
      m.observe('u', 4, 4, 0.175);
      expect(m.position('u', 0.175).x, closeTo(mid, 1e-12));
      expect(m.position('u', 0.175 + 0.35), const math.Point(4.0, 4.0));
    });

    test('anyGliding is true only while some unit is on its way', () {
      final m = UnitMotion()..observe('u', 0, 0, 0)..observe('v', 5, 5, 0);
      expect(m.anyGliding(0), isFalse); // new units just stand
      m.observe('u', 1, 0, 2);
      expect(m.anyGliding(2.1), isTrue);
      expect(m.anyGliding(2 + UnitMotion.glideSeconds + 0.01), isFalse);
    });

    test('retain forgets removed units', () {
      final m = UnitMotion()..observe('u', 1, 1, 0)..observe('v', 2, 2, 0);
      m.retain({'v'});
      expect(m.position('u', 0), const math.Point(0.0, 0.0));
      expect(m.position('v', 0), const math.Point(2.0, 2.0));
    });
  });

  group('spread', () {
    test('one unit stands in the middle', () {
      expect(spreadOffsets(1), [const math.Point(0.0, 0.0)]);
    });

    test('several units sit apart, within the tile', () {
      final o = spreadOffsets(4);
      expect(o.length, 4);
      for (final p in o) {
        expect(math.sqrt(p.x * p.x + p.y * p.y), closeTo(0.2, 1e-9));
      }
      for (var i = 0; i < 4; i++) {
        for (var j = i + 1; j < 4; j++) {
          expect(o[i].distanceTo(o[j]), greaterThan(0.25));
        }
      }
    });

    test('a big troop stands in ranks and files inside the tile, nobody on top of another', () {
      for (final n in [5, 12, 32, 60]) {
        final o = spreadOffsets(n);
        expect(o.length, n);
        for (final p in o) {
          expect(p.x.abs(), lessThanOrEqualTo(0.45));
          expect(p.y.abs(), lessThanOrEqualTo(0.45));
        }
        for (var i = 0; i < n; i++) {
          for (var j = i + 1; j < n; j++) {
            expect(o[i].distanceTo(o[j]), greaterThan(0.05));
          }
        }
      }
    });

    test('the crowd ring surrounds every unit of the formation and fits the tile', () {
      for (final n in [5, 12, 32, 60]) {
        final r = crowdRadius(n);
        for (final o in spreadOffsets(n)) {
          expect(math.sqrt(o.x * o.x + o.y * o.y), lessThan(r));
        }
        expect(r, lessThan(0.9));
      }
    });

    test('stackSlots numbers units on one tile by id', () {
      UnitView u(String id, int x) => UnitView(id: id, kind: 'k', x: x, y: 0, ownerId: 'o', own: true);
      final s = stackSlots([u('b', 1), u('a', 1), u('c', 2)]);
      expect(s['a'], (0, 2));
      expect(s['b'], (1, 2));
      expect(s['c'], (0, 1));
    });
  });

  test('a map that stands still has every unit on its tile at once', () {
    final m = UnitMotion()
      ..observe('u', 1, 1, 0)
      ..observe('u', 3, 1, 10);
    expect(m.anyGliding(10.1), isTrue);
    m.settle();
    expect(m.position('u', 10.1), const math.Point(3.0, 1.0));
    expect(m.anyGliding(10.1), isFalse);
  });

  group('teamRing', () {
    test('an aircraft ring flies with it, above the ring of a ground unit', () {
      final ground = teamRing(air: false, modelled: true, slot: (0, 2));
      for (final modelled in [true, false]) {
        final air = teamRing(air: true, modelled: modelled, slot: (1, 2));
        expect(air.visible, isTrue);
        expect(air.lift, greaterThan(ground.lift));
      }
    });

    test('a crowd has one ground ring, and each aircraft in it keeps its own smaller one', () {
      expect(teamRing(air: false, modelled: true, slot: (0, 6)).scale, greaterThan(1));
      expect(teamRing(air: false, modelled: true, slot: (3, 6)).visible, isFalse);
      final air = teamRing(air: true, modelled: true, slot: (3, 6));
      expect(air.visible, isTrue);
      expect(air.scale, lessThan(1));
    });
  });
}
