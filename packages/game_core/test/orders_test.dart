import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// An open field with a lake in the middle.
const _rows = [
  '~~~~~~~~~~~~~~~~~~~~',
  '~..................~',
  '~..................~',
  '~........~~........~',
  '~........~~........~',
  '~..................~',
  '~..................~',
  '~~~~~~~~~~~~~~~~~~~~',
];

/// A lake with land all round it (beyond the sketch is sea, which it does not touch).
final _lake = ['.' * 20, for (var y = 0; y < 6; y++) '...~~${'.' * 15}', '.' * 20];

class _Never implements Condition {
  const _Never();
  @override
  bool holds(ObjectiveView view) => false;
}

const _goal = [Goal('never', _Never())];
const _home = Area(2, 1, 3, 6), _far = Area(16, 1, 17, 6);

Objectives _objectives({List<Order> orders = const [], List<Trigger> triggers = const [], List<Trigger> stageTriggers = const [],
        Behaviour otherwise = const Stand()}) =>
    Objectives(
        stages: [Stage('one', _goal, triggers: stageTriggers), const Stage('two', _goal)],
        orders: orders,
        triggers: triggers,
        briefs: {'foe': _brief(otherwise), 'friend': _brief(const Stand())},
        roundLimit: 40);

/// What a side does without an order, from the first round on.
SideBrief _brief(Behaviour otherwise) => SideBrief(quietRounds: 0, otherwise: otherwise);

/// A mission of [objectives]: the player far left, a computer side on the right with a general and two groups.
Scenario _scenario(Objectives objectives, {bool lake = false}) => Scenario(
      id: 'test.orders',
      title: 'Orders',
      objectives: objectives,
      wars: const [War(['home', 'foe']), War(['friend', 'foe'])],
      alliances: const [Alliance(['home', 'friend'])],
      start: PlacedStart(mapId: lake ? 'orders_lake' : 'orders_sketch', rows: lake ? _lake : _rows, sides: [
        const Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 2, 2, tag: 'own')], stock: {ResourceType.food: 500}),
        Side(const Seat.ai('Foe', id: 'foe'), const [
          Piece.unit(UnitType.commander, 15, 2, tag: 'general'),
          Piece.unit(UnitType.soldierTroop, 14, 1, tag: 'left'),
          Piece.unit(UnitType.soldierTroop, 14, 5, tag: 'right'),
          Piece.unit(UnitType.farmer, 16, 5, tag: 'cart'),
        ], role: SeatRole.directed, brief: objectives.briefs['foe'], stock: const {ResourceType.food: 500}),
        Side(const Seat.ai('Friend', id: 'friend'), const [Piece.unit(UnitType.soldierTroop, 2, 5, tag: 'friend')],
            role: SeatRole.directed, brief: objectives.briefs['friend'], stock: const {ResourceType.food: 500}),
      ]),
    );

GameState _start(Objectives objectives, {bool lake = false}) {
  ObjectiveLibrary.register('test.orders', objectives);
  return ScenarioStart.build(_scenario(objectives, lake: lake).resolve(const GameSetup()), worldSeed: 1).state;
}

GameState _round(GameState state) => TurnService.finishRound(CentralPlayers().runAiPlayers(state));

Unit _of(GameState state, String tag) {
  final id = state.scenario!.objectives!.tags[tag]!.first;
  return state.units.firstWhere((u) => u.id == id);
}

int _distance(Position a, Position b) => a.manhattanDistance(b);

void main() {
  setUpAll(() {
    Maps.register('orders_sketch', SketchWorld(_rows));
    Maps.register('orders_lake', SketchWorld(_lake));
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(3));

  test('hold marches into its area and stays; a unit that stands without an order stays put', () {
    var state = _start(_objectives(orders: const [Order('foe', Hold(Area(12, 1, 12, 2)), groups: {'left'})]));
    final right = _of(state, 'right').position;
    for (var i = 0; i < 6; i++) {
      state = _round(state);
    }
    expect(const Area(12, 1, 12, 2).contains(_of(state, 'left').position), isTrue);
    expect(_of(state, 'right').position, right);
  });

  test('a ship whose nearest targets all lie inland sails for one it can shoot', () {
    var state = _start(_objectives(otherwise: const Assault()), lake: true);
    final foe = _of(state, 'left').ownerID, me = ScenarioStart.humanId;
    // Four of the player's lie out of reach of the water, a fifth, further from the ship, near it.
    const boat = Position(x: 3, y: 1), shore = Position(x: 2, y: 7);
    state = state.copyWith(units: [
      UnitFactory.createUnit(UnitType.destroyer, boat, ownerID: foe),
      for (final y in const [0, 1, 2, 3]) UnitFactory.createUnit(UnitType.soldierTroop, Position(x: 8, y: y), ownerID: me),
      UnitFactory.createUnit(UnitType.soldierTroop, shore, ownerID: me),
    ], buildings: const []);
    final guns = state.units.first.combatCapability!;
    expect(4 + guns.attackRange, lessThan(8), reason: 'the four are out of reach of the water');
    state = _round(state);
    final ship = state.units.firstWhere((u) => u.ownerID == foe);
    expect(guns.canAttackAt(ship.position, shore), isTrue);
  });

  test('an assault marches past a parked plane it cannot hit', () {
    var state = _start(_objectives(otherwise: const Assault()));
    // A plane of the player between the two: nearer to the attackers than anything they can fight.
    final home = _of(state, 'own').ownerID;
    state = state.copyWith(
      buildings: [...state.buildings, Building.create(BuildingType.airfield, const Position(x: 3, y: 2), ownerID: home)],
      units: [...state.units, UnitFactory.createUnit(UnitType.fighter, const Position(x: 10, y: 2), ownerID: home)],
    );
    for (var i = 0; i < 6; i++) {
      state = _round(state);
    }
    expect(_distance(_of(state, 'left').position, const Position(x: 3, y: 2)), lessThanOrEqualTo(3));
  });

  test('advance moves unarmed carts, the brief alone does not', () {
    var state = _start(_objectives(orders: const [Order('foe', Advance(_far), groups: {'cart'})]));
    for (var i = 0; i < 4; i++) {
      state = _round(state);
    }
    expect(_far.contains(_of(state, 'cart').position), isTrue);
    var still = _start(_objectives(otherwise: const Assault()));
    final at = _of(still, 'cart').position;
    still = _round(still);
    expect(_of(still, 'cart').position, at);
  });

  test('the first order that applies counts, and a condition switches it', () {
    var state = _start(_objectives(orders: const [
      Order('foe', Hold(_far), when: Not(RoundReached(3))),
      Order('foe', Flee(_home), groups: {'left'}),
    ]));
    state = _round(state);
    expect(_of(state, 'left').position.x, greaterThanOrEqualTo(14), reason: 'held by the first order, not yet fleeing');
    for (var i = 0; i < 6; i++) {
      state = _round(state);
    }
    expect(_of(state, 'left').position.x, lessThan(10));
  });

  test('protect stays near its ward and leaves the ward itself to the brief', () {
    var state = _start(_objectives(orders: const [
      Order('foe', Advance(_home), groups: {'general'}),
      Order('foe', Protect('general')),
    ]));
    for (var i = 0; i < 4; i++) {
      state = _round(state);
    }
    expect(_distance(_of(state, 'left').position, _of(state, 'general').position), lessThanOrEqualTo(4));
    expect(_of(state, 'general').position.x, lessThan(12));
  });

  test('an army breaks in any stage: the rest leaves, and it is no loss', () {
    var state = _start(_objectives(triggers: const [
      Trigger('break', AnyOf([GroupBeaten('general'), GroupBroken({'left', 'right'}, fewerThan: 2)]), [
        Rout({'left', 'right', 'general', 'own'}),
      ]),
    ]));
    expect(state.scenario!.objectives!.fired, isEmpty);
    final left = _of(state, 'left').id;
    final dead = state.copyWith(units: [for (final u in state.units) if (u.id != left) u]);
    state = _round(dead);
    expect(state.scenario!.objectives!.fired, {'break'});
    final ids = {for (final u in state.units) u.id};
    for (final tag in ['left', 'right', 'general']) {
      expect(state.scenario!.objectives!.tags[tag]!.where(ids.contains), isEmpty, reason: tag);
    }
    expect(_of(state, 'own').type, UnitType.soldierTroop, reason: 'the player is never routed');
    expect(state.scenario!.objectives!.lost['ai_player_1'] ?? const {}, isNot(contains('commander')));
  });

  test('a waiting group is hit once one of its units is damaged or gone', () {
    final state = _start(_objectives());
    ObjectiveView view(GameState s) => ObjectiveView(s, s.scenario!.objectives!, s.turn);
    const hit = GroupStruck({'left', 'right'});
    expect(hit.holds(view(state)), isFalse);
    expect(const GroupStruck({'reserve'}).holds(view(state)), isFalse);
    final left = _of(state, 'left');
    expect(hit.holds(view(state.copyWith(units: [for (final u in state.units) u.id == left.id ? EventRules.withHealth(u, u.maxHealth - 1) : u]))), isTrue);
    expect(hit.holds(view(state.copyWith(units: [for (final u in state.units) if (u.id != left.id) u]))), isTrue);
  });

  test('a group that was never placed is not broken', () {
    final state = _start(_objectives());
    final view = ObjectiveView(state, state.scenario!.objectives!, state.turn);
    expect(const GroupBroken({'reserve'}, fewerThan: 1).holds(view), isFalse);
    expect(const GroupBroken({'left'}, fewerThan: 1).holds(view), isFalse);
    expect(const GroupBroken({'left'}, fewerThan: 2).holds(view), isTrue);
    expect(const GroupIn({'left', 'right'}, Area(14, 1, 14, 6), min: 2).holds(view), isTrue);
    expect(const GroupLeft({'left', 'right'}, min: 2).holds(view), isTrue);
    expect(const GroupLeft({'left'}, min: 2).holds(view), isFalse);
    expect(const InStage('one').holds(view), isTrue);
    expect(const Fired('x').holds(view), isFalse);
  });

  test('an ally changes sides', () {
    var state = _start(_objectives(stageTriggers: const [
      Trigger('turn', RoundReached(2), [ChangeSide('friend', to: 'foe')]),
    ]));
    final friend = state.scenario!.factionOf.entries.firstWhere((e) => e.value == 'friend').key;
    final foe = state.scenario!.factionOf.entries.firstWhere((e) => e.value == 'foe').key;
    state = _round(state);
    expect(state.diplomacy.relation(friend, ScenarioStart.humanId).status, DiplomaticStatus.war);
    expect(state.diplomacy.relation(friend, foe).status, DiplomaticStatus.alliance);
  });

  test('enemies on the near edge of the area do not stop the march', () {
    var state = _start(_objectives(orders: const [Order('foe', Advance(Area(2, 1, 6, 6)), groups: {'left'})]));
    final me = ScenarioStart.humanId;
    state = state.copyWith(units: [
      ...state.units,
      for (final (x, y) in [(6, 1), (6, 2), (6, 3), (5, 1)])
        UnitFactory.createUnit(UnitType.soldierTroop, Position(x: x, y: y), ownerID: me),
    ]);
    final from = _of(state, 'left').position;
    state = _round(state);
    expect(_of(state, 'left').position.x, lessThan(from.x));
  });

  test('a cart walks round enemy farms on the near edge of its area', () {
    var state = _start(_objectives(orders: const [Order('foe', Advance(Area(2, 1, 6, 6)), groups: {'cart'})]));
    final me = ScenarioStart.humanId;
    state = state.copyWith(buildings: [
      ...state.buildings,
      for (final (x, y) in [(6, 5), (6, 4), (6, 6), (5, 5), (6, 3)])
        Building.create(BuildingType.farm, Position(x: x, y: y), ownerID: me),
    ]);
    final from = _of(state, 'cart').position;
    state = _round(state);
    expect(_of(state, 'cart').position.x, lessThan(from.x));
  });

  test('a cart never storms the enemy, under Assault or without a ward', () {
    for (final orders in const [
      [Order('foe', Assault())],
      [Order('foe', Protect('gone'))],
    ]) {
      var state = _start(_objectives(orders: orders, otherwise: const Assault()));
      final at = _of(state, 'cart').position;
      state = _round(state);
      expect(_of(state, 'cart').position, at);
    }
  });

  test('assault sends one group at the enemy, the rest stands', () {
    var state = _start(_objectives(orders: const [Order('foe', Assault(), groups: {'left'})]));
    final from = _of(state, 'left').position, right = _of(state, 'right').position;
    state = _round(state);
    expect(_of(state, 'left').position.x, lessThan(from.x));
    expect(_of(state, 'right').position, right);
  });

  test('an allied computer side fights the common enemy', () {
    var state = _start(_objectives(orders: const [Order('friend', Advance(Area(13, 5, 15, 5)))]),
        );
    final health = _of(state, 'right').currentHealth;
    for (var i = 0; i < 8; i++) {
      state = _round(state);
    }
    final ids = {for (final u in state.units) u.id};
    final right = state.scenario!.objectives!.tags['right']!.single;
    expect(!ids.contains(right) || _of(state, 'right').currentHealth < health, isTrue);
  });

  test('a game with orders saves and plays on the same', () {
    var state = _start(
        _objectives(orders: const [
          Order('foe', Hold(Area(12, 1, 12, 2)), groups: {'left'}),
          Order('foe', Advance(_home), groups: {'right'}),
        ], otherwise: const Assault()));
    state = _round(state);
    var loaded = GameState.fromJson(state.toJson());
    for (var i = 0; i < 4; i++) {
      GameRng.seed(9);
      state = _round(state);
      GameRng.seed(9);
      loaded = _round(loaded);
    }
    expect([for (final u in loaded.units) (u.id, u.position, u.currentHealth)],
        [for (final u in state.units) (u.id, u.position, u.currentHealth)]);
  });
}
