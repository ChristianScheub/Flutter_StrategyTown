// The order table of the missions, without a computer player: which behaviour applies to which unit (`OrderRules`), the
// triggers a mission has without writing them down (`until:`, `quiet:`) and the two conditions of the quiet start.
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const _rows = [
  '..............................',
  '..............................',
  '..............................',
  '..............................',
  '..............................',
  '..............................',
  '..............................',
  '..............................',
];

const _hold = Hold(Area(0, 0, 5, 7));
const _leash = Hold(Area(0, 0, 5, 7), leash: 3);
const _march = Advance(Area(10, 0, 12, 7));
const _storm = Assault();

/// The side `foe` with a unit `a` and a unit `b`, far from the player's soldier.
/// The side `foe` is directed; with a [role] of the script it is one of those instead.
GameState _start(Objectives mission, {SeatRole role = SeatRole.directed, List<War> wars = const [War(['home', 'foe'])]}) {
  ObjectiveLibrary.register('test.orders', mission);
  return ScenarioStart.build(
          Scenario(
            id: 'test.orders',
            title: 'Orders',
            objectives: mission,
            wars: wars,
            start: PlacedStart(mapId: 'orders_sketch', rows: _rows, sides: [
              const Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 25, 3, tag: 'hero')],
                  stock: {ResourceType.food: 500}),
              Side(const Seat.ai('Foe', id: 'foe'), const [
                Piece.unit(UnitType.soldierTroop, 1, 2, tag: 'a'),
                Piece.unit(UnitType.soldierTroop, 1, 4, tag: 'b'),
              ],
                  role: role,
                  brief: role == SeatRole.directed ? mission.briefs['foe'] ?? const SideBrief(quietRounds: 0) : null,
                  stock: const {ResourceType.food: 500}),
            ]),
          ).resolve(const GameSetup()),
          worldSeed: 1)
      .state;
}

/// A mission with the one goal nobody reaches.
Objectives _mission(
        {List<Order> orders = const [],
        Map<String, SideBrief> briefs = const {'foe': SideBrief(quietRounds: 0)},
        List<Trigger> triggers = const []}) =>
    Objectives(
      stages: const [
        Stage('one', [Goal('never', RoundReached(999))])
      ],
      orders: orders,
      briefs: briefs,
      triggers: triggers,
    );

String _side(GameState state, String faction) =>
    state.scenario!.factionOf.entries.firstWhere((e) => e.value == faction).key;

String _id(GameState state, String tag) => state.scenario!.objectives!.tags[tag]!.single;

Behaviour? _of(GameState state, String tag) => OrderRules.of(state, _side(state, 'foe'))[_id(state, tag)];

GameState _change(GameState state, String tag, Unit Function(Unit) to) =>
    state.copyWith(units: [for (final u in state.units) u.id == _id(state, tag) ? to(u) : u]);

GameState _moved(GameState state, String tag, int x, int y) =>
    _change(state, tag, (u) => u.copyWith(position: Position(x: x, y: y)));

GameState _wounded(GameState state, String tag) => _change(state, tag,
    (u) => u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: u.currentHealth - 1)));

GameState _rounds(GameState state, int rounds) {
  for (var i = 0; i < rounds; i++) {
    state = TurnService.finishRound(state);
  }
  return state;
}

Set<String> _fired(GameState state) => state.scenario!.objectives!.fired;

ObjectiveView _view(GameState state) => ObjectiveView(state, state.scenario!.objectives!, state.turn);

void main() {
  setUpAll(() => Maps.register('orders_sketch', SketchWorld(_rows)));
  setUp(() => GameRng.seed(3));

  group('the order table', () {
    test('the first order that applies counts, for the group it names or the whole side', () {
      final state = _start(_mission(orders: const [
        Order('foe', _storm, groups: {'a'}),
        Order('foe', _hold),
        Order('foe', _march),
      ]));
      expect(_of(state, 'a'), same(_storm));
      expect(_of(state, 'b'), same(_hold));
    });

    test('an order with when applies while it holds', () {
      final state = _start(_mission(orders: const [Order('foe', _hold, when: GroupIn({'hero'}, Area(0, 0, 9, 7)))]));
      expect(_of(state, 'a'), isNull);
      expect(_of(_moved(state, 'hero', 8, 3), 'a'), same(_hold));
      expect(_of(_moved(_moved(state, 'hero', 8, 3), 'hero', 20, 3), 'a'), isNull);
    });

    test('a side without orders, another side and a free game have no table', () {
      final state = _start(_mission(orders: const [Order('foe', _hold)]));
      expect(OrderRules.of(state, _side(state, 'home')), isEmpty);
      expect(OrderRules.of(_start(_mission()), 'ai_1'), isEmpty);
      expect(OrderRules.of(GameState.initial(), 'ai_1'), isEmpty);
    });

    test('Free as an order frees a group before a later order', () {
      final state = _start(_mission(orders: const [
        Order('foe', Free(), groups: {'a'}),
        Order('foe', _storm),
      ]));
      expect(_of(state, 'a'), isNull);
      expect(_of(state, 'b'), same(_storm));
    });
  });

  group('until', () {
    const until = GroupIn({'hero'}, Area(0, 0, 9, 7));
    Objectives mission() => _mission(orders: const [
          Order('foe', _hold, id: 'ford', until: until),
          Order('foe', _march),
        ]);

    test('the order ends for good once the condition has held', () {
      var state = _start(mission());
      state = _rounds(state, 1);
      expect(_of(state, 'a'), same(_hold));
      state = _rounds(_moved(state, 'hero', 8, 3), 1);
      expect(_fired(state), contains('until:ford'));
      expect(_of(state, 'a'), same(_march));
      state = _rounds(_moved(state, 'hero', 25, 3), 1);
      expect(_of(state, 'a'), same(_march), reason: 'the condition no longer holds');
    });

    test('it is checked after a command of the player, not only at the end of a round', () {
      var state = _moved(_start(mission()), 'hero', 10, 3);
      final result = executeCommand(state, MoveUnit(_side(state, 'home'), _id(state, 'hero'), const Position(x: 9, y: 3)));
      expect(result.ok, isTrue);
      expect(_fired(result.state), contains('until:ford'));
      expect(_of(result.state, 'a'), same(_march));
    });

    test('two orders with the same id are refused when the mission is registered', () {
      expect(
          () => ObjectiveLibrary.register(
              'test.twice', _mission(orders: const [Order('foe', _hold, id: 'x'), Order('foe', _march, id: 'x')])),
          throwsA(isA<AssertionError>()));
    });
  });

  test('a mission takes over the briefs of its sides and keeps the rest', () {
    const mission = Objectives(
      stages: [Stage('one', [])],
      defeat: [RoundReached(1)],
      roundLimit: 7,
      stars: [Goal('star', RoundReached(2))],
      locks: Locks(techs: {'x'}),
      hints: [Hint('hint', RoundReached(3))],
      notices: [Notice('notice', RoundReached(4))],
      triggers: [Trigger('t', RoundReached(5), [])],
      orders: [Order('foe', Stand())],
      battle: Battle(side: 'foe', army: {'a'}, places: {}),
      waiting: [Waiting('t', UnitType.soldierTroop, 1, 1)],
      named: {'n'},
      places: [NamedPlace('p', 1, 1)],
      cityNames: [CityName(1, 1, 'Town')],
    );
    final with_ = mission.withBriefs(const {'foe': SideBrief()});
    expect(with_.briefs.keys, ['foe']);
    expect([
      with_.stages, with_.defeat, with_.roundLimit, with_.stars, with_.locks, with_.hints, with_.notices, with_.triggers,
      with_.orders, with_.battle, with_.waiting, with_.named, with_.places, with_.cityNames,
    ], [
      same(mission.stages), same(mission.defeat), 7, same(mission.stars), same(mission.locks), same(mission.hints),
      same(mission.notices), same(mission.triggers), same(mission.orders), same(mission.battle), same(mission.waiting),
      same(mission.named), same(mission.places), same(mission.cityNames),
    ]);
  });

  group('the quiet start', () {
    const brief = SideBrief();

    test('on a side with an economy only an order for its group holds a unit without a weapon', () {
      // (`b` becomes a farmer)
      GameState farming(SideBrief brief, List<Order> orders) => _change(_start(_mission(briefs: {'foe': brief}, orders: orders)),
          'b', (u) => UnitFactory.createUnit(UnitType.farmer, u.position, ownerID: u.ownerID).copyWith(id: u.id));
      const busy = SideBrief(economy: true);
      expect(_of(farming(busy, const []), 'b'), isNull, reason: 'quiet start');
      expect(_of(farming(const SideBrief(economy: true, quietRounds: 0, otherwise: Stand()), const []), 'b'), isNull);
      expect(_of(farming(busy, const [Order('foe', _storm)]), 'b'), isNull, reason: 'an order for the whole side');
      expect(_of(farming(busy, const [Order('foe', _march, groups: {'b'})]), 'b'), same(_march));
      expect(_of(farming(busy, const []), 'a'), isA<Stand>());
      // Without an economy it is ordered like any other.
      expect(_of(farming(brief, const []), 'b'), isA<Stand>());
      expect(_of(farming(brief, const [Order('foe', _storm)]), 'b'), same(_storm));
    });

    test('a unit without an order stands and holds its fire; an order counts all the same', () {
      final state = _start(_mission(briefs: const {'foe': brief}, orders: const [
        Order('foe', _storm, groups: {'a'}),
      ]));
      expect(_of(state, 'a'), same(_storm));
      expect(_of(state, 'b'), isA<Stand>().having((s) => s.holdFire, 'holdFire', isTrue));
    });

    test('after eight rounds the side is free', () {
      var state = _start(_mission(briefs: const {'foe': brief}));
      state = _rounds(state, 7);
      expect(state.turn, 8);
      expect(_of(state, 'a'), isA<Stand>());
      state = _rounds(state, 1);
      expect(_fired(state), contains('quiet:foe'));
      expect(_of(state, 'a'), isNull);
    });

    test('after it, otherwise applies', () {
      for (final otherwise in const [Free(), Stand(), Assault(), _leash]) {
        final state = _rounds(_start(_mission(briefs: {'foe': SideBrief(otherwise: otherwise)})), 8);
        expect(_of(state, 'a'), otherwise is Free ? isNull : same(otherwise), reason: '$otherwise');
      }
    });

    test('without quiet rounds there is no quiet start', () {
      final state = _start(_mission(briefs: const {'foe': SideBrief(quietRounds: 0, otherwise: _storm)}));
      expect(_of(state, 'a'), same(_storm));
      expect(ObjectiveLibrary.impliedOf('test.orders'), isEmpty);
    });

    test('an enemy that comes near ends it in the same round, and for good', () {
      var state = _start(_mission(briefs: const {'foe': brief}));
      state = _moved(state, 'hero', 7, 2);
      final result = executeCommand(state, MoveUnit(_side(state, 'home'), _id(state, 'hero'), const Position(x: 6, y: 2)));
      expect(result.ok, isTrue);
      expect(_fired(result.state), contains('quiet:foe'));
      expect(_of(_moved(result.state, 'hero', 25, 3), 'a'), isNull);
    });

    test('a struck side ends it', () {
      var state = _start(_mission(briefs: const {'foe': brief}));
      state = _rounds(_wounded(state, 'b'), 1);
      expect(_of(state, 'a'), isNull);
    });

    test('units a trigger brings follow their order, and stand without one', () {
      var state = _start(_mission(
        briefs: const {'foe': brief},
        orders: const [
          Order('foe', _march, groups: {'ordered'})
        ],
        triggers: const [
          Trigger('come', RoundReached(2), [
            Spawn('foe', [(UnitType.soldierTroop, 2, 6)], tag: 'ordered'),
            Spawn('foe', [(UnitType.soldierTroop, 3, 6)], tag: 'idle'),
          ])
        ],
      ));
      state = _rounds(state, 1);
      expect(_of(state, 'ordered'), same(_march));
      expect(_of(state, 'idle'), isA<Stand>().having((s) => s.holdFire, 'holdFire', isTrue));
    });
  });

  group('Protect without a living ward', () {
    const protect = Protect('gone');
    const orders = [Order('foe', protect), Order('foe', _march)];

    test('passes on to the next order on a side with a brief', () {
      final state = _start(_mission(orders: orders, briefs: const {'foe': SideBrief()}));
      expect(_of(state, 'a'), same(_march));
    });

    test('stays for a side of the script, which falls back to its role', () {
      expect(_of(_start(_mission(orders: orders)), 'a'), same(protect));
    });

    test('a living ward keeps it', () {
      const ward = Protect('b');
      final state = _start(_mission(orders: const [Order('foe', ward)], briefs: const {'foe': SideBrief()}));
      expect(_of(state, 'a'), same(ward));
      expect(_of(state, 'b'), isA<Stand>(), reason: 'nobody protects itself');
    });
  });

  group('SideStruck', () {
    const struck = SideStruck('foe');

    test('a wounded unit, a damaged building and a loss count', () {
      final state = _start(_mission());
      expect(struck.holds(_view(state)), isFalse);
      expect(struck.holds(_view(_wounded(state, 'a'))), isTrue);
      final tower = Building.create(BuildingType.defensiveTower, const Position(x: 3, y: 3), ownerID: _side(state, 'foe'));
      expect(struck.holds(_view(state.copyWith(buildings: [...state.buildings, tower]))), isFalse);
      expect(
          struck.holds(_view(state.copyWith(buildings: [...state.buildings, tower.copyWith(currentHealth: 10)]))), isTrue);
      final lost = state.scenario!.objectives!.copyWith(lost: {
        _side(state, 'foe'): {'soldierTroop': 1}
      });
      expect(struck.holds(_view(state.copyWith(scenario: state.scenario!.withObjectives(lost)))), isTrue);
    });
  });

  group('EnemyNear', () {
    const near = EnemyNear('foe', 5);

    test('counts the tiles to the nearest of the side', () {
      final state = _start(_mission());
      expect(near.holds(_view(_moved(state, 'hero', 7, 2))), isFalse);
      expect(near.holds(_view(_moved(state, 'hero', 6, 2))), isTrue);
    });

    test('only a unit at war counts', () {
      final peace = _start(_mission(), wars: const []);
      expect(near.holds(_view(_moved(peace, 'hero', 2, 2))), isFalse);
    });

    test('a unit hidden by stealth counts once it is found', () {
      var state = _start(_mission());
      final spy = UnitFactory.createUnit(UnitType.specialForces, const Position(x: 4, y: 2),
          ownerID: _side(state, 'home'), currentTurn: state.turn);
      state = state.copyWith(units: [...state.units, spy]);
      expect(near.holds(_view(state)), isFalse);
      expect(
          near.holds(_view(state.copyWith(units: [
            ...state.units.where((u) => u.id != spy.id),
            spy.copyWith(position: const Position(x: 2, y: 2)),
          ]))),
          isTrue);
    });
  });

  test('the ends of the orders and of the quiet start are saved and loaded', () {
    var state = _start(_mission(
      briefs: const {'foe': SideBrief()},
      orders: const [
        Order('foe', _hold, groups: {'a'}, id: 'ford', until: RoundReached(2)),
        Order('foe', _march, groups: {'a'}),
      ],
    ));
    state = _rounds(_wounded(state, 'b'), 1);
    final loaded = GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);
    expect(_fired(loaded), containsAll(['until:ford', 'quiet:foe']));
    expect(_of(loaded, 'a'), same(_march));
    expect(_of(loaded, 'b'), isNull);
  });
}
