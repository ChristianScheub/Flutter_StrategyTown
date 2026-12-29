import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// "I stand next to it and it attacks me": every rule level strikes an enemy beside one of its units, wherever that is and
/// whatever the side still owns. 'ai_player' moves; 'player' stands next to its soldier, far from every building of
/// 'ai_player'. Mostly without fog of war: with it a lone soldier is sent out to scout.
const me = 'ai_player', other = 'player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner, String id) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(id: id);

/// [u] with this [share] of its health left.
Unit hurt(Unit u, double share) {
  final cap = u.combatCapability!;
  return u.copyWith(combatCapability: cap.copyWith(currentHealth: (cap.maxHealth * share).round()));
}

Building built(BuildingType t, int x, int y, String owner) => Building.create(t, pos(x, y), ownerID: owner);

final farCity = [built(BuildingType.cityCenter, -10, 0, me)];

/// Unit 'mine', a soldier of 'ai_player' at (14, 0), and the [enemies] of it.
GameState world({
  required List<Unit> enemies,
  List<Unit> friends = const [],
  required List<Building> buildings,
  (int, int) at = (14, 0),
  double health = 1,
  bool war = true,
  bool fog = false,
}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 40; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  final soldier = unit(UnitType.soldierTroop, at.$1, at.$2, me, 'mine');
  final s = GameState.empty().copyWith(
    map: map,
    turn: 60,
    fogOfWar: fog,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: other,
    units: [
      health == 1 ? soldier : hurt(soldier, health),
      ...friends,
      ...enemies,
    ],
    buildings: [built(BuildingType.cityCenter, 36, 0, other), ...buildings],
  );
  return war ? s.withEveryoneAtWar() : s;
}

/// The attacks and moves of a computer player in one turn.
/// A session that writes down the commands that went through ([Watched.given]).
PlayerSession watched(GameState real, String playerId) {
  final given = <GameCommand>[];
  final session = PlayerSession(real, playerId, send: (session, command) {
    final result = PlayerSession.usualSend(session, command);
    if (result.ok) given.add(command);
    return result;
  });
  _given[session] = given;
  return session;
}

final _given = Expando<List<GameCommand>>();

extension Watched on PlayerSession {
  List<GameCommand> get given => _given[this]!;
  Set<Position> get attacked => {for (final c in given) if (c is Attack) c.target};
}

/// [rounds] turns of a computer player with [profile], the enemy standing still; the last turn is given back.
PlayerSession play(GameState start, AiProfile profile, {int rounds = 1}) {
  final agent = RuleBasedAgent(profile: profile);
  var state = start;
  late PlayerSession turn;
  for (var i = 0; i < rounds; i++) {
    turn = watched(state, me);
    agent.playTurn(turn, AiDirective.free);
    state = turn.real.copyWith(
      turn: turn.real.turn + 1,
      units: [for (final u in turn.real.units) u.ownerID == me ? u.copyWith(actionsLeft: u.maxActions) : u],
    );
  }
  return turn;
}

void main() {
  final low = {'Very easy': AiLevels.veryEasy, 'Easy': AiLevels.easy};
  final levels = {...low, 'Medium': AiLevels.medium, 'Hard': AiLevels.hard, 'Very hard': AiLevels.veryHard};
  final owned = {
    'a city far away': farCity,
    'a tower far away': [built(BuildingType.defensiveTower, -10, 0, me)],
    'no building': <Building>[],
  };

  for (final MapEntry(key: name, value: profile) in levels.entries) {
    group(name, () {
      for (final MapEntry(key: what, value: buildings) in owned.entries) {
        for (final (distance, where) in [(1, 'beside me'), (2, 'one step away')]) {
          test('with $what strikes an enemy $where', () {
            final s = world(buildings: buildings, enemies: [unit(UnitType.soldierTroop, 14 + distance, 0, other, 'theirs')]);
            expect(play(s, profile).attacked, contains(pos(14 + distance, 0)));
          });
        }
      }

      test('leaves a neighbour in peace that it is not at war with', () {
        final s = world(war: false, buildings: farCity, enemies: [unit(UnitType.soldierTroop, 15, 0, other, 'theirs')]);
        expect(play(s, profile).attacked, isEmpty);
      });
    });
  }

  for (final MapEntry(key: name, value: profile) in low.entries) {
    group('$name (basic tactics)', () {
      for (final MapEntry(key: whom, value: behind) in {
        'farmer': unit(UnitType.farmer, 16, 0, other, 'behind'),
        'badly hurt soldier': hurt(unit(UnitType.soldierTroop, 16, 0, other, 'behind'), 0.1),
      }.entries) {
        for (final MapEntry(key: what, value: buildings) in owned.entries) {
          test('with $what strikes the soldier beside it although a $whom it cannot get at stands behind', () {
            final s = world(buildings: buildings, enemies: [
              unit(UnitType.soldierTroop, 15, 0, other, 'theirs'),
              unit(UnitType.soldierTroop, 14, 1, other, 'left'),
              unit(UnitType.soldierTroop, 14, -1, other, 'right'),
              behind,
            ]);
            expect(play(s, profile).attacked, isNotEmpty);
          });
        }
      }

      test('strikes while the rest of the army defends a city', () {
        final s = world(buildings: farCity, friends: [
          for (var i = 0; i < 3; i++) unit(UnitType.soldierTroop, -10, 1, me, 'home$i'),
        ], enemies: [
          unit(UnitType.soldierTroop, 15, 0, other, 'theirs'),
          for (var i = 0; i < 4; i++) unit(UnitType.knight, -5, 0, other, 'raider$i'),
        ]);
        expect(play(s, profile, rounds: 2).attacked, contains(pos(15, 0)));
      });

      test('a whole stack strikes', () {
        final s = world(buildings: farCity, friends: [
          for (var i = 0; i < 2; i++) unit(UnitType.soldierTroop, 14, 0, me, 'friend$i'),
        ], enemies: [unit(UnitType.knight, 15, 0, other, 'theirs')]);
        final given = play(s, profile).given;
        expect({for (final c in given) if (c is Attack) c.unitId}, {'mine', 'friend0', 'friend1'});
      });

      test('the guard on a city is not lured off it, but strikes whom it reaches from there', () {
        final city = [built(BuildingType.cityCenter, 14, 0, me)];
        final lure = play(world(buildings: city, enemies: [unit(UnitType.farmer, 16, 0, other, 'lure')]), profile);
        expect([for (final c in lure.given) if (c is MoveUnit) c.unitId], isNot(contains('mine')));
        final gate = play(world(buildings: city, enemies: [unit(UnitType.soldierTroop, 15, 0, other, 'theirs')]), profile);
        expect(gate.attacked, contains(pos(15, 0)));
      });

      test('with fog of war strikes too, while another unit scouts', () {
        final s = world(fog: true, buildings: farCity, friends: [unit(UnitType.knight, -10, 0, me, 'a scout')], enemies: [
          unit(UnitType.soldierTroop, 15, 0, other, 'theirs'),
        ]);
        expect(play(s, profile).attacked, contains(pos(15, 0)));
      });

      test('does not step into the reach of a tower for it', () {
        final tower = built(BuildingType.defensiveTower, 20, 0, other);
        final s = world(buildings: [...farCity, tower], enemies: [unit(UnitType.soldierTroop, 16, 0, other, 'theirs')]);
        final v = AiView(s, me);
        expect((v.inTowerRange(pos(14, 0)), v.inTowerRange(pos(15, 0))), (false, true));
        final mine = play(s, profile).real.units.firstWhere((u) => u.id == 'mine');
        expect(v.inTowerRange(mine.position), isFalse);
      });

      test('a badly hurt unit goes home instead', () {
        final s = world(health: 0.2, buildings: farCity, enemies: [unit(UnitType.soldierTroop, 15, 0, other, 'theirs')]);
        final turn = play(s, profile);
        expect(turn.attacked, isEmpty);
        expect(turn.real.units.firstWhere((u) => u.id == 'mine').position.x, lessThan(14));
      });
    });
  }
}
