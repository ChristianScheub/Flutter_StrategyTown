import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// "AI defends" of the Combat AI. 'player' is the human with a city at (0, 0); 'ai_player' is at war with them, its city far
/// to the east. The player's land is the diamond round the city, so anything beyond x = 7 is abroad.
const me = 'player', other = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner, String id) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(id: id);

Building built(BuildingType t, int x, int y, String owner) => Building.create(t, pos(x, y), ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> buildings = const [], Set<(int, int)> sea = const {}, bool war = true}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 30; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: sea.contains((x, y)) ? TileType.water : TileType.grass));
    }
  }
  var s = GameState.empty().copyWith(
    map: map,
    turn: 60,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    units: units,
    buildings: [built(BuildingType.cityCenter, 0, 0, me), built(BuildingType.cityCenter, 24, 0, other), ...buildings],
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  s = s.updatePlayerResources(me, res);
  return war ? s.withEveryoneAtWar() : s;
}

/// One turn of the Combat AI on [start]; the state after it and the orders that went through.
({GameState state, List<GameCommand> orders}) play(GameState start, {required bool defendOnly}) {
  var live = start;
  final orders = <GameCommand>[];
  final session = CombatSession(start, me, (order) {
    final result = executeCommand(live, order);
    if (result.ok) {
      live = result.state;
      orders.add(order);
    }
    return result;
  }, const {}, defendOnly: defendOnly);
  RuleBasedAgent(profile: AiDifficulty.hardRules.profile).playTurn(session.session, AiDirective.combat(reserved: session.reserved, defendOnly: session.defendOnly));
  return (state: live, orders: orders);
}

/// Several of my turns in a row, the enemy standing still.
({GameState state, List<GameCommand> orders}) playRounds(GameState start, int rounds, {bool defendOnly = true}) {
  var state = start;
  final orders = <GameCommand>[];
  for (var i = 0; i < rounds; i++) {
    final turn = play(state, defendOnly: defendOnly);
    orders.addAll(turn.orders);
    state = turn.state.copyWith(
      turn: turn.state.turn + 1,
      units: [
        for (final u in turn.state.units) u.ownerID == me ? u.copyWith(actionsLeft: u.maxActions) : u,
      ],
    );
  }
  return (state: state, orders: orders);
}

int reachedEast(List<GameCommand> orders) => [
      0,
      for (final o in orders)
        if (o is MoveUnit) o.target.x,
    ].reduce((a, b) => a > b ? a : b);

void main() {
  setUp(() => GameRng.seed(17));

  group('aircraft', () {
    List<Building> base() => [
          built(BuildingType.airfield, 2, 0, me),
          built(BuildingType.farm, -2, 0, me),
          built(BuildingType.lumberCamp, -2, 1, me),
          built(BuildingType.mine, -2, -1, me),
        ];
    Unit plane(UnitType t, String id) => unit(t, 2, 0, me, id);
    CombatSession session(GameState s, List<GameCommand> sent, {bool defendOnly = false, Set<String> reserved = const {}}) =>
        CombatSession(s, me, (c) {
          sent.add(c);
          return executeCommand(s, c);
        }, reserved, defendOnly: defendOnly);

    test('the Combat AI strikes with its aircraft', () {
      final s = world(buildings: base(), units: [plane(UnitType.bomber, 'b'), unit(UnitType.soldierTroop, 5, 0, other, 'e')]);
      for (final defendOnly in [false, true]) {
        final turn = play(s, defendOnly: defendOnly);
        expect(turn.orders.whereType<AirAttack>(), isNotEmpty, reason: 'defendOnly $defendOnly');
      }
    });

    test('every air order goes through, a kept aircraft stays', () {
      final s = world(buildings: base(), units: [plane(UnitType.fighter, 'f'), plane(UnitType.bomber, 'b')]);
      final orders = <GameCommand>[
        const AirPatrol(me, ['f'], Position(x: 3, y: 0)),
        const AirScout(me, ['f'], Position(x: 6, y: 0)),
        const AirRelocate(me, ['f'], Position(x: 2, y: 0)),
        const AirAttack(me, ['b'], Position(x: 5, y: 0), escortIds: ['f']),
      ];
      final sent = <GameCommand>[];
      for (final o in orders) {
        session(s, sent).issue(o);
      }
      expect(sent, orders);
      sent.clear();
      for (final o in orders) {
        expect(session(s, sent, reserved: {'f'}).issue(o).error, ActionError.cannotAct);
      }
      expect(sent, isEmpty);
    });

    test('a carrier with a kept aircraft stays', () {
      final s = world(
          sea: {for (var x = 2; x <= 6; x++) (x, 3)},
          units: [unit(UnitType.carrier, 2, 3, me, 'c'), unit(UnitType.fighter, 2, 3, me, 'f')]);
      const sail = MoveUnit(me, 'c', Position(x: 3, y: 3));
      final sent = <GameCommand>[];
      expect(session(s, sent, reserved: {'f'}).issue(sail).error, ActionError.cannotAct);
      session(s, sent).issue(sail);
      expect(sent, [sail]);
    });

    test('a ship beside that carrier is not held', () {
      final s = world(sea: {
        for (var x = 2; x <= 6; x++) (x, 3)
      }, units: [
        unit(UnitType.carrier, 2, 3, me, 'c'),
        unit(UnitType.fighter, 2, 3, me, 'f'),
        unit(UnitType.destroyer, 2, 3, me, 'd')
      ]);
      const sail = MoveUnit(me, 'd', Position(x: 3, y: 3));
      final sent = <GameCommand>[];
      session(s, sent, reserved: {'f'}).issue(sail);
      expect(sent, [sail]);
    });

    test('a stealth aircraft is not flown across closed land', () {
      final s = world(war: false, buildings: base(), units: [plane(UnitType.stealthBomber, 'b')]);
      final sent = <GameCommand>[];
      expect(session(s, sent).issue(const AirScout(me, ['b'], Position(x: 22, y: 0))).error, ActionError.cannotAct);
      session(s, sent).issue(const AirScout(me, ['b'], Position(x: 6, y: 0)));
      expect(sent, hasLength(1));
    });

    test('"AI defends" does not strike or drop troops abroad', () {
      final s = world(
          buildings: [...base(), built(BuildingType.barracks, 9, 0, other)], units: [plane(UnitType.bomber, 'b')]);
      final sent = <GameCommand>[];
      final d = session(s, sent, defendOnly: true);
      expect(d.issue(const AirAttack(me, ['b'], Position(x: 9, y: 0))).error, ActionError.cannotAct);
      expect(d.issue(const AirJump(me, 'b', Position(x: 9, y: 0))).error, ActionError.cannotAct);
      expect(d.issue(const AirLift(me, 'b', [], Position(x: 9, y: 0))).error, ActionError.cannotAct);
      expect(sent, isEmpty);
    });
  });

  group('the orders that are let through', () {
    ({CombatSession session, List<GameCommand> sent}) sessionOn(GameState s) {
      final sent = <GameCommand>[];
      final session = CombatSession(s, me, (order) {
        sent.add(order);
        return executeCommand(s, order);
      }, const {}, defendOnly: true);
      return (session: session, sent: sent);
    }

    test('an enemy unit in reach may be hit anywhere, a building only on my land', () {
      final abroad = sessionOn(world(
        units: [unit(UnitType.soldierTroop, 9, 0, me, 'mine'), unit(UnitType.soldierTroop, 10, 0, other, 'foe')],
      ));
      expect(abroad.session.issue(Attack(me, 'mine', pos(10, 0))).ok, isTrue);

      final farm = sessionOn(world(
        units: [unit(UnitType.soldierTroop, 9, 0, me, 'mine')],
        buildings: [built(BuildingType.farm, 10, 0, other)],
      ));
      expect(farm.session.issue(Attack(me, 'mine', pos(10, 0))).ok, isFalse);
      expect(farm.session.issue(MoveUnit(me, 'mine', pos(10, 0))).ok, isFalse, reason: 'walking on takes it over');
      expect(farm.sent, isEmpty);

      final intruder = sessionOn(world(
        units: [unit(UnitType.soldierTroop, 2, 0, me, 'mine')],
        buildings: [built(BuildingType.farm, 3, 0, other)],
      ));
      expect(intruder.session.issue(MoveUnit(me, 'mine', pos(3, 0))).ok, isTrue, reason: 'it stands on my land');
    });

    test('nothing changes when the AI attacks too', () {
      final s = world(
        units: [unit(UnitType.soldierTroop, 9, 0, me, 'mine')],
        buildings: [built(BuildingType.farm, 10, 0, other)],
      );
      final sent = <GameCommand>[];
      final session = CombatSession(s, me, (order) {
        sent.add(order);
        return executeCommand(s, order);
      }, const {});
      expect(session.issue(MoveUnit(me, 'mine', pos(10, 0))).ok, isTrue);
      expect(sent, hasLength(1));
    });
  });

  group('a whole turn', () {
    GameState siege() => world(units: [
          for (var i = 0; i < 6; i++) unit(UnitType.tank, 6, i - 3, me, 'tank$i'),
          unit(UnitType.soldierTroop, 12, 0, other, 'far'),
        ]);

    test('AI attacks too goes for an enemy far from home', () {
      final turn = play(siege(), defendOnly: false);
      expect(reachedEast(turn.orders), greaterThan(7));
    });

    test('AI defends stays at home', () {
      final turn = play(siege(), defendOnly: true);
      expect(reachedEast(turn.orders), lessThanOrEqualTo(7));
      expect(turn.orders.whereType<Attack>(), isEmpty);
    });

    test('AI defends fights an enemy that is just past the border', () {
      final start = world(units: [
        unit(UnitType.tank, 4, 0, me, 'tank'),
        unit(UnitType.soldierTroop, 6, 0, other, 'near'),
      ]);
      expect(Territory.of(start).claimedBy(me, pos(6, 0)), isFalse, reason: 'it is abroad');
      expect(play(start, defendOnly: true).orders.whereType<Attack>(), isNotEmpty);
    });

    for (final civilian in [UnitType.spy, UnitType.settler]) {
      test('a ${civilian.name} far from home does not draw the army out', () {
        final turns = playRounds(
            world(units: [
              for (var i = 0; i < 6; i++) unit(UnitType.tank, 2, i - 3, me, 'tank$i'),
              for (var i = 0; i < 4; i++) unit(UnitType.tank, 24, 0, other, 'garrison$i'),
              unit(civilian, 20, 0, me, 'civilian'),
            ]),
            8);
        expect(reachedEast([for (final o in turns.orders) if (o is MoveUnit && o.unitId.startsWith('tank')) o]),
            lessThanOrEqualTo(7));
        expect(turns.orders.whereType<Attack>(), isEmpty);
      });
    }

    test('units in an enemy city are not attacked, and a unit beside it leaves', () {
      final turns = playRounds(
          world(units: [
            unit(UnitType.soldierTroop, 23, 0, me, 'mine'),
            for (var i = 0; i < 4; i++) unit(UnitType.tank, 24, 0, other, 'garrison$i'),
          ]),
          3);
      expect(turns.orders.whereType<Attack>(), isEmpty);
      expect(turns.state.units.singleWhere((u) => u.id == 'mine').position.x, lessThan(21));
    });

    test('a unit abroad beside an enemy goes home instead of fighting there', () {
      final turn = play(
          world(units: [unit(UnitType.soldierTroop, 16, 0, me, 'mine'), unit(UnitType.soldierTroop, 17, 0, other, 'foe')]),
          defendOnly: true);
      expect(turn.orders.whereType<Attack>(), isEmpty);
      expect(turn.state.units.singleWhere((u) => u.id == 'mine').position.x, lessThan(16));
    });

    test('a threat a unit cannot hit does not keep it abroad', () {
      final turn = play(
          world(units: [unit(UnitType.tank, 18, 6, me, 'tank'), unit(UnitType.bomber, 3, 3, other, 'bomber')]),
          defendOnly: true);
      final tank = turn.state.units.singleWhere((u) => u.id == 'tank');
      expect(tank.position.manhattanDistance(pos(0, 0)), lessThan(pos(18, 6).manhattanDistance(pos(0, 0))));
    });

    test('paratroopers come home and defend like other soldiers', () {
      final away = play(world(units: [unit(UnitType.paratrooper, 16, 6, me, 'para')]), defendOnly: true);
      final para = away.state.units.singleWhere((u) => u.id == 'para');
      expect(para.position.manhattanDistance(pos(0, 0)), lessThan(pos(16, 6).manhattanDistance(pos(0, 0))));
      final home = play(
          world(units: [unit(UnitType.paratrooper, 4, 0, me, 'para'), unit(UnitType.soldierTroop, 6, 0, other, 'foe')]),
          defendOnly: true);
      expect(home.orders.whereType<Attack>(), isNotEmpty);
    });

    test('a loaded boat puts its troops ashore at home', () {
      var start = world(
        sea: {for (var y = -10; y <= 10; y++) for (var x = 3; x <= 9; x++) (x, y)},
        units: [unit(UnitType.cruiser, 3, 0, me, 'boat'), unit(UnitType.soldierTroop, 2, 0, me, 'soldier')],
      );
      final boarded = executeCommand(start, Embark(me, 'soldier', 'boat'));
      expect(boarded.ok, isTrue, reason: '${boarded.error}');
      start = boarded.state;
      final turns = playRounds(start, 3);
      expect(turns.orders.whereType<Disembark>(), isNotEmpty);
      expect(turns.state.isEmbarked('soldier'), isFalse);
    });

    test('a garrison shoots on when an enemy it may not hit stands nearby', () {
      final start = world(
        buildings: [built(BuildingType.defensiveTower, 6, 0, me), built(BuildingType.fortress, 9, 0, other)],
        units: [
          unit(UnitType.archer, 6, 0, me, 'archer'),
          unit(UnitType.tank, 9, 0, other, 'inside'),
          unit(UnitType.soldierTroop, 7, 1, other, 'foe'),
        ],
      );
      expect(Territory.of(start).claimedBy(me, pos(9, 0)), isFalse);
      final turn = play(start, defendOnly: true);
      expect(turn.orders.whereType<Attack>().map((o) => o.target), contains(pos(7, 1)));
      expect(turn.orders.whereType<Attack>().map((o) => o.target), isNot(contains(pos(9, 0))));
    });

    test('a loaded plane lets its troops out at home', () {
      var start = world(
        buildings: [built(BuildingType.airfield, 2, 2, me)],
        units: [unit(UnitType.transportPlane, 2, 2, me, 'plane'), unit(UnitType.paratrooper, 2, 2, me, 'para')],
      );
      final boarded = executeCommand(start, Embark(me, 'para', 'plane'));
      expect(boarded.ok, isTrue, reason: '${boarded.error}');
      final turns = playRounds(boarded.state, 2);
      expect(turns.state.isEmbarked('para'), isFalse);
    });

    test('a loaded boat finds its way round a coast', () {
      // Sea east of the land and along its southern side; only the southern shore belongs to me.
      final sea = {
        for (var x = -4; x <= 20; x++) (x, 6),
        for (var y = -10; y <= 6; y++) for (var x = 10; x <= 12; x++) (x, y),
      };
      var start = world(sea: sea, units: [unit(UnitType.cruiser, 10, -8, me, 'boat'), unit(UnitType.soldierTroop, 9, -8, me, 'soldier')]);
      final boarded = executeCommand(start, Embark(me, 'soldier', 'boat'));
      expect(boarded.ok, isTrue, reason: '${boarded.error}');
      final turns = playRounds(boarded.state, 8);
      expect(turns.state.isEmbarked('soldier'), isFalse);
      final soldier = turns.state.units.singleWhere((u) => u.id == 'soldier');
      expect(Territory.of(turns.state).claimedBy(me, soldier.position), isTrue);
    });

    test('a loaded boat far out on the sea sails for home', () {
      var start = world(
        sea: {for (var y = -10; y <= 10; y++) for (var x = 10; x <= 30; x++) (x, y)},
        units: [unit(UnitType.cruiser, 90, 0, me, 'boat'), unit(UnitType.soldierTroop, 91, 0, me, 'soldier')],
      );
      var map = start.map;
      for (var x = 31; x <= 92; x++) {
        for (var y = -3; y <= 3; y++) {
          map = map.withTile(Tile(position: pos(x, y), type: x == 91 && y == 0 ? TileType.grass : TileType.water));
        }
      }
      start = start.copyWith(map: map);
      final boarded = executeCommand(start, Embark(me, 'soldier', 'boat'));
      expect(boarded.ok, isTrue, reason: '${boarded.error}');
      final turn = play(boarded.state, defendOnly: true);
      expect(turn.state.units.singleWhere((u) => u.id == 'boat').position.x, lessThan(90));
    });

    test('AI defends brings a unit abroad home', () {
      final turn = play(world(units: [unit(UnitType.tank, 16, 6, me, 'tank')]), defendOnly: true);
      final tank = turn.state.units.singleWhere((u) => u.id == 'tank');
      expect(tank.position.manhattanDistance(pos(0, 0)), lessThan(pos(16, 6).manhattanDistance(pos(0, 0))));
    });
  });
}
