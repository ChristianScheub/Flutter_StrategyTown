import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// "AI defends" of the Combat AI. 'player' is the human with a city at (0, 0); 'ai_player' is at war with them, its city far
/// to the east. The player's land is the diamond round the city, so anything beyond x = 7 is abroad.
const me = 'player', other = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner, String id) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(id: id);

Building built(BuildingType t, int x, int y, String owner) => Building.create(t, pos(x, y), ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> buildings = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 30; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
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
  return s.updatePlayerResources(me, res).withEveryoneAtWar();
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
  RuleBasedAgent(profile: AiDifficulty.hardRules.profile).playTurn(session);
  return (state: live, orders: orders);
}

int reachedEast(List<GameCommand> orders) => [
      0,
      for (final o in orders)
        if (o is MoveUnit) o.target.x,
    ].reduce((a, b) => a > b ? a : b);

void main() {
  setUp(() => GameRng.seed(17));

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

    test('AI defends brings a unit abroad home', () {
      final turn = play(world(units: [unit(UnitType.tank, 16, 6, me, 'tank')]), defendOnly: true);
      final tank = turn.state.units.singleWhere((u) => u.id == 'tank');
      expect(tank.position.manhattanDistance(pos(0, 0)), lessThan(pos(16, 6).manhattanDistance(pos(0, 0))));
    });
  });
}
