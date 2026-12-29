import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// `AirModule` counts and wishes by role, not by type (arsenal concept, 6.5, stage 1, PR 1.4): two aircraft of the role fighter are two
/// fighters whatever their type, the patrol bomber is the bomber that the water factor makes a ship hunter and is counted and wished for
/// on its own, and for the types of today the numbers are the ones that the counts by type gave (the golden choices of
/// `ai_counter_picker_test` pin the same thing at `ArsenalSkill.none`).

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const enemy = 'player';

GameState world({List<Unit> units = const [], Set<String> done = const {}, bool enemyCity = true}) {
  final tiles = [
    for (var x = -20; x <= 14; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1).withTiles(tiles),
        units: units,
        buildings: [
          Building.create(BuildingType.airfield, pos(-10, 0), ownerID: me),
          Building.create(BuildingType.farm, pos(-14, 6), ownerID: me),
          Building.create(BuildingType.lumberCamp, pos(-14, 8), ownerID: me),
          Building.create(BuildingType.mine, pos(-14, 4), ownerID: me),
          // With an enemy city in sight bombers are wanted.
          if (enemyCity) Building.create(BuildingType.cityCenter, pos(-3, 4), ownerID: enemy),
          for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
            if (id != enemy) Building.create(BuildingType.cityCenter, pos(-20, 10 - i * 3), ownerID: id),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 30,
        research: {me: PlayerResearch(completed: done)},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

/// An army on the ground: the air module wants a few aircraft per four soldiers.
List<Unit> soldiers(int n) => [for (var i = 0; i < n; i++) unit(UnitType.soldierTroop, -12 - i % 3, -4 + i ~/ 3)];

const air = {'tools', 'flight', 'fighters', 'bombers', 'maritime_patrol'};

/// The aircraft that the air module trains, in the order of the commands.
List<UnitType> trained(GameState s, AiDifficulty level, {Set<String>? only}) {
  GameRng.seed(1);
  final session = _recording(s, me);
  final plan = AiPlan.decide(AiView(session.state, me), AiMemory(), level.profile);
  AirModule(TurnContext.forPlan(session, AiMemory(), plan)).train();
  return session.trained;
}

/// A session that writes down what it trains ([_Trained.trained]).
PlayerSession _recording(GameState real, String playerId) {
  final trained = <UnitType>[];
  final session = PlayerSession(real, playerId, send: (session, command) {
    final result = PlayerSession.usualSend(session, command);
    if (command is TrainUnit && result.ok) trained.add(command.unitType);
    return result;
  });
  _trained[session] = trained;
  return session;
}

final _trained = Expando<List<UnitType>>();

extension _Trained on PlayerSession {
  List<UnitType> get trained => _trained[this]!;
}

void main() {
  setUp(() => GameRng.seed(1));

  test('jet fighters create a bomber wish and jet bombers count toward it', () {
    final jets = [for (var i = 0; i < 4; i++) unit(UnitType.jetFighter, -10, i)];
    final state = world(units: [...soldiers(32), ...jets], done: air);
    expect(trained(state, AiDifficulty.medium).first, UnitType.bomber);
    final v = AiView(world(units: [...jets, unit(UnitType.jetBomber, -9, 0)]), me);
    expect(v.roleCount(CombatRole.fighter), 4);
    expect(v.roleCount(CombatRole.bomber), 1);
  });

  group('the counts by role', () {
    test('two aircraft of the role fighter are two fighters, and an attack helicopter is none', () {
      final v = AiView(world(units: [unit(UnitType.fighter, -10, 0), unit(UnitType.fighter, -10, 1), unit(UnitType.attackHelicopter, -10, 2)]), me);
      expect(v.roleCount(CombatRole.fighter), 2);
      expect(v.roleCount(CombatRole.helicopter), 1);
      expect(v.roleCount(CombatRole.bomber), 0);
    });

    test('a bomber ratio counts the bombers by role: the bomber and the patrol bomber are both of the role bomber', () {
      final v = AiView(world(units: [unit(UnitType.bomber, -10, 0), unit(UnitType.patrolBomber, -10, 1)]), me);
      expect(v.roleCount(CombatRole.bomber), 2);
      expect(v.myUnits.where((u) => u.spec.role == CombatRole.bomber && (u.spec.strongAgainst[UnitDomain.water] ?? 1.0) >= 2), hasLength(1),
          reason: 'one of them, the patrol bomber, is the sea hunter and is counted apart');
    });
  });

  test('jet fighters create a bomber wish and jet bombers count toward it', () {
    final jets = [for (var i = 0; i < 4; i++) unit(UnitType.jetFighter, -10, i)];
    final state = world(units: [...soldiers(32), ...jets], done: air);
    expect(trained(state, AiDifficulty.medium).first, UnitType.bomber);
    final v = AiView(world(units: [...jets, unit(UnitType.jetBomber, -9, 0)]), me);
    expect(v.roleCount(CombatRole.fighter), 4);
    expect(v.roleCount(CombatRole.bomber), 1);
  });

  group('the counts by role equal the counts by type for the 31 types of today (6.5)', () {
    test('for every legacy type alone and for a mix of all of them', () {
      bool seaHunter(Unit u) => u.spec.role == CombatRole.bomber && (u.spec.strongAgainst[UnitDomain.water] ?? 1.0) >= 2;
      final legacy = [for (final t in UnitType.values.take(31)) if (t != UnitType.virtualTower) t]; // the virtual tower cannot be created
      final mixes = [
        for (final t in legacy) [unit(t, -10, 0), unit(t, -10, 1)],
        [for (final (i, t) in legacy.indexed) unit(t, -10, i % 8)],
      ];
      for (final units in mixes) {
        final v = AiView(world(units: units), me);
        final hunters = v.myUnits.where(seaHunter).length;
        final reason = units.map((u) => u.type.name).toSet().join(',');
        expect(v.roleCount(CombatRole.fighter), v.unitCount(UnitType.fighter), reason: reason);
        expect(v.roleCount(CombatRole.bomber) - hunters, v.unitCount(UnitType.bomber), reason: reason);
        expect(hunters, v.unitCount(UnitType.patrolBomber), reason: reason);
        expect(v.roleCount(CombatRole.helicopter), 0, reason: reason);
      }
    });
  });

  group('the wishes, for the types of today, as before (ArsenalSkill.none and basic alike)', () {
    for (final level in [AiDifficulty.easy, AiDifficulty.medium]) {
      test('${level.name}: against an enemy city the first aircraft is a bomber, even with a patrol bomber already flying', () {
        final s = world(units: [...soldiers(16), unit(UnitType.patrolBomber, -10, 0)], done: air);
        expect(trained(s, level).first, UnitType.bomber, reason: 'a patrol bomber is not a bomber for the bomber wish');
      });

      test('${level.name}: against enemy aircraft the first aircraft is a fighter while there are fewer than two', () {
        final s = world(units: [...soldiers(16), unit(UnitType.fighter, -10, 0), unit(UnitType.bomber, -6, 2, enemy)], done: air);
        expect(trained(s, level).first, UnitType.fighter);
      });

      test('${level.name}: with two fighters and the bombers in step the air force goes on with the plain list', () {
        final s = world(units: [...soldiers(16), unit(UnitType.fighter, -10, 0), unit(UnitType.fighter, -10, 1), unit(UnitType.bomber, -6, 2, enemy)], done: air);
        expect(trained(s, level), isNot(contains(UnitType.patrolBomber)));
      });
    }

    test('enemy ships in sight wish for patrol bombers until two fly, and then no more', () {
      final ships = [unit(UnitType.warship, 1, 1, enemy)];
      expect(trained(world(units: [...soldiers(16), ...ships], done: air, enemyCity: false), AiDifficulty.easy), contains(UnitType.patrolBomber));
      final two = world(units: [...soldiers(16), ...ships, unit(UnitType.patrolBomber, -10, 0), unit(UnitType.patrolBomber, -10, 1)], done: air, enemyCity: false);
      expect(trained(two, AiDifficulty.easy), isNot(contains(UnitType.patrolBomber)));
    });
  });

  group('the candidates by level', () {
    test('Very easy and Easy never train an aircraft of a type outside the 31 of today, whatever they know', () {
      final s = world(units: [...soldiers(16), unit(UnitType.tank, -4, 0, enemy)], done: {...air, 'rotorcraft', 'armoured_warfare'});
      for (final level in [AiDifficulty.veryEasy, AiDifficulty.easy]) {
        for (final t in trained(s, level)) {
          expect(UnitType.values.indexOf(t), lessThan(31), reason: '${level.name} trained ${t.name}');
        }
      }
    });

    test('Medium and up train no attack helicopter and no patrol bomber that nothing wishes for (no armour, no ships in sight)', () {
      // The ranking puts the helicopter first against footmen (x1.2) and the patrol bomber well up; only the wishes with their limits may
      // train them, not the fall-back list.
      final s = world(units: [...soldiers(16), unit(UnitType.soldierTroop, -4, 0, enemy), unit(UnitType.soldierTroop, -4, 1, enemy)], done: {...air, 'rotorcraft'});
      for (final level in [AiDifficulty.medium, AiDifficulty.hardRules, AiDifficulty.veryHard]) {
        final got = trained(s, level);
        expect(got, isNotEmpty, reason: level.name);
        expect(got, isNot(contains(UnitType.attackHelicopter)), reason: level.name);
        expect(got, isNot(contains(UnitType.patrolBomber)), reason: level.name);
      }
    });

    test('Medium and up may train the attack helicopter against armour, the rest of the list is ranked by the picker', () {
      final s = world(units: [...soldiers(16), unit(UnitType.tank, -4, 0, enemy), unit(UnitType.tank, -4, 1, enemy)], done: {...air, 'rotorcraft'}, enemyCity: false);
      expect(trained(s, AiDifficulty.medium), contains(UnitType.attackHelicopter));
      expect(trained(s, AiDifficulty.hardRules), contains(UnitType.attackHelicopter));
    });
  });
}
