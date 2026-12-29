// The orders and briefs of every mission: what the engine cannot refuse while a mission is played.
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/order_checks.dart';

const _rows = [
  '....................',
  '....................',
  '....................',
];

const _coast = [
  '....................',
  '....................',
  '~~~~~~~~~~~~~~~~~~~~',
];

/// A mission of a directed side with one unit of [type] (of the group "it") on a map with a sea in the south.
Scenario _atSea(UnitType type, {List<Order> orders = const [], Behaviour otherwise = const Free(), List<Trigger> triggers = const []}) =>
    Scenario(
      id: 'test.checks',
      title: 'Checks',
      objectives: Objectives(
        stages: const [
          Stage('one', [Goal('never', RoundReached(999))])
        ],
        briefs: {'foe': SideBrief(quietRounds: 0, otherwise: otherwise)},
        orders: orders,
        triggers: triggers,
      ),
      wars: const [War(['home', 'foe'])],
      start: PlacedStart(mapId: 'checks_coast', rows: _coast, sides: [
        const Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 0, 1)]),
        // On the sea for a ship, else in a silo ashore.
        Side(const Seat.ai('Foe', id: 'foe', level: 'medium'), [
          if (UnitSpecs.of(type).domain == UnitDomain.water) Piece.unit(type, 15, 2, tag: 'it') else ...[
            const Piece.building(BuildingType.missileSilo, 15, 1),
            Piece.unit(type, 15, 1, tag: 'it'),
          ]
        ],
            role: SeatRole.directed, brief: SideBrief(quietRounds: 0, otherwise: otherwise)),
      ]),
    );

/// A mission of one side with a brief and the player, [apart] tiles from each other.
Scenario _mission({int apart = 10, String? level = 'medium', SideBrief brief = const SideBrief(), Map<ResourceType, int>? stock,
        List<Order> orders = const [], List<Trigger> triggers = const []}) =>
    Scenario(
      id: 'test.checks',
      title: 'Checks',
      objectives: Objectives(
        stages: const [
          Stage('one', [Goal('never', RoundReached(999))])
        ],
        briefs: {'foe': brief},
        orders: orders,
        triggers: triggers,
      ),
      wars: const [War(['home', 'foe'])],
      start: PlacedStart(mapId: 'checks_sketch', rows: _rows, sides: [
        const Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 0, 1)]),
        Side(Seat.ai('Foe', id: 'foe', level: level), [Piece.unit(UnitType.soldierTroop, apart, 1)],
            role: SeatRole.directed, brief: brief, stock: stock),
      ]),
    );

void main() {
  setUpAll(() {
    Maps.register('checks_sketch', SketchWorld(_rows));
    Maps.register('checks_coast', SketchWorld(_coast));
    Campaign.install();
  });
  setUp(() => GameRng.seed(5));

  test('the orders and briefs of every mission are sound', () {
    final problems = {
      for (final m in Campaign.missions)
        if (orderProblems(m) case final found when found.isNotEmpty) m.id: found,
    };
    expect(problems, isEmpty);
  });

  group('the check finds', () {
    test('nothing in a sound mission', () => expect(orderProblems(_mission()), isEmpty));

    test('a brief without a directed side, and a directed side without a brief', () {
      Scenario with_(SeatRole? role, Map<String, SideBrief> briefs, {SideBrief? brief}) => Scenario(
            id: 'test.checks',
            title: 'Checks',
            objectives: Objectives(stages: const [Stage('one', [Goal('never', RoundReached(999))])], briefs: briefs),
            start: PlacedStart(mapId: 'checks_sketch', rows: _rows, sides: [
              const Side(Seat.human('Home', id: 'home'), []),
              Side(const Seat.ai('Foe', id: 'foe', level: 'medium'), const [], role: role, brief: brief),
            ]),
          );
      expect(orderProblems(with_(null, const {'foe': SideBrief()})), [contains('no directed side')]);
      expect(orderProblems(with_(SeatRole.directed, const {}, brief: const SideBrief())), [contains('has no brief')]);
    });

    test('two orders with one id', () {
      const order = Order('foe', Stand(), id: 'x', until: RoundReached(9));
      expect(orderProblems(_mission(orders: const [order, order])), [contains('two orders with the id "x"')]);
    });

    test('a trigger named like an implied one', () {
      expect(orderProblems(_mission(triggers: const [Trigger('quiet:foe', RoundReached(9), [])])),
          [contains('name of the implied triggers')]);
    });

    test('an implied trigger that holds from the start, and says how far the enemy is', () {
      expect(orderProblems(_mission(apart: 4)),
          [contains('"quiet:foe" already holds in the first state (the nearest enemy is 4 tiles away, near is 5)')]);
      expect(orderProblems(_mission(orders: const [Order('foe', Stand(), id: 'x', until: RoundReached(1))])),
          [contains('"until:x" already holds')]);
    });

    test('a condition that names a trigger the mission does not have', () {
      const order = Order('foe', Stand(), when: Not(AnyOf([Fired('gone'), Fired('quiet:foe')])));
      expect(orderProblems(_mission(orders: const [order])), [contains('"gone"')]);
    });

    test('the network or no level', () {
      for (final level in ['hard', null, 'nobody']) {
        expect(orderProblems(_mission(level: level)), [contains('level')], reason: '$level');
      }
    });

    test('a ship sent where there is no water, by an order, the brief or once it has arrived', () {
      const land = Area(0, 0, 19, 1), sea = Area(0, 2, 19, 2);
      for (final behaviour in const <Behaviour>[Hold(land), Advance(land), Flee(land)]) {
        expect(orderProblems(_atSea(UnitType.warship, orders: [Order('foe', behaviour)])), [contains('no water')]);
        expect(orderProblems(_atSea(UnitType.warship, otherwise: behaviour)), [contains('no water')]);
      }
      expect(orderProblems(_atSea(UnitType.warship, orders: const [Order('foe', Hold(sea))], otherwise: const Hold(land))), isEmpty);
      expect(orderProblems(_atSea(UnitType.soldierTroop, orders: const [Order('foe', Hold(land))])), isEmpty);
      const landing = Trigger('fleet', RoundReached(3), [Spawn('foe', [(UnitType.warship, 5, 2)], tag: 'fleet')]);
      expect(orderProblems(_atSea(UnitType.soldierTroop, triggers: const [landing], orders: const [
        Order('foe', Advance(land), groups: {'fleet'})
      ])), [contains('no water')]);
    });

    test('a missile under an order, which would never be fired', () {
      const missile = UnitType.cruiseMissile;
      expect(orderProblems(_atSea(missile)), isEmpty);
      expect(orderProblems(_atSea(missile, otherwise: const Stand())), [contains('never be fired')]);
      expect(orderProblems(_atSea(missile, orders: const [Order('foe', Assault())])), [contains('never be fired')]);
      expect(orderProblems(_atSea(missile, orders: const [Order('foe', Free(), groups: {'it'})], otherwise: const Stand())), isEmpty);
    });

    test('an economy on the endless stock of a side without one', () {
      const economy = SideBrief(economy: true);
      expect(orderProblems(_mission(brief: economy)), [contains('economy')]);
      expect(orderProblems(_mission(brief: economy, stock: const {ResourceType.food: 99999})), [contains('economy')]);
      expect(orderProblems(_mission(brief: economy, stock: const {ResourceType.food: 500})), isEmpty);
    });
  });
}
