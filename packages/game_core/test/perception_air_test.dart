import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/list_changes.dart';
import 'package:test/test.dart';

/// `PerceptionTracker` while patrols and scouting flights move the eyes: every answer is what `Perception.of` gives
/// (the tracker's `check` mode compares units, buildings and what is told of the air war), and it follows along instead
/// of looking at everything anew.
const me = 'player', foe = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building building(BuildingType t, int x, int y, [String owner = me]) => Building.create(t, pos(x, y), ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> buildings = const [], bool fog = true}) {
  var map = TileMap(seed: 1);
  for (var x = -30; x <= 50; x++) {
    for (var y = -20; y <= 20; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: buildings,
        fogOfWar: fog,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
      );
}

GameState run(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

bool sees(GameState seen, Unit u) => GameState.unitById(seen.units, u.id) != null;

/// Whether [now] was made by following [before] (a look made anew has a list of its own).
bool followed(GameState before, GameState now) => ListChanges.between(before.units, now.units) != null;

void main() {
  setUp(() {
    GameRng.seed(1);
    PerceptionTracker.check = true;
  });
  tearDown(() => PerceptionTracker.check = false);

  final home = building(BuildingType.airfield, 0, 0);

  group('the tracker follows', () {
    test('a patrol that begins, ends with the next turn, and a round that passes', () {
      final fighter = unit(UnitType.fighter, 0, 0);
      final near = unit(UnitType.legionary, -6, 0, foe), far = unit(UnitType.legionary, 24, 0, foe);
      var real = world(units: [fighter, near, far], buildings: [home]);
      final tracker = PerceptionTracker(me);
      var seen = tracker.of(real);
      expect(sees(seen, far), isFalse);

      // The patrol alone, over an empty part of the map (an air order makes a new list of units: all is looked at anew).
      real = real.copyWith(patrols: [Patrol(unitId: fighter.id, ownerId: me, centre: pos(0, 8))]);
      final patrolling = tracker.of(real);
      expect(followed(seen, patrolling), isTrue);

      // It comes home.
      real = AirOrders.beginTurn(real, me);
      seen = tracker.of(real);
      expect(followed(patrolling, seen), isTrue);
      expect(seen.patrols, isEmpty);

      // A round later over the far enemy: it comes into sight, and is lost again when the patrol ends.
      real = real.copyWith(turn: real.turn + 1, units: [for (final u in real.units) u.copyWith(actionsLeft: u.maxActions)]);
      tracker.of(real);
      real = run(real, AirPatrol(me, [fighter.id], pos(14, 0)));
      expect(sees(tracker.of(real), far), isTrue);
      real = AirOrders.beginTurn(real, me);
      expect(sees(tracker.of(real), far), isFalse);
    });

    test('a patrolling aircraft that is lost', () {
      final fighter = unit(UnitType.fighter, 0, 0), other = unit(UnitType.fighter, 0, 0);
      final target = unit(UnitType.legionary, 24, 0, foe);
      var real = world(units: [fighter, other, target], buildings: [home]);
      final tracker = PerceptionTracker(me);
      tracker.of(real);
      real = run(real, AirPatrol(me, [fighter.id], pos(14, 0)));
      expect(sees(tracker.of(real), target), isTrue);
      final left = real.units.where((u) => u.id != fighter.id).toList();
      real = AirOrders.prunePatrols(real.copyWith(units: left));
      expect(real.patrols, isEmpty);
      expect(sees(tracker.of(real), target), isFalse);
    });

    test('an enemy patrol whose centre comes into sight, and goes out of it, and is lost', () {
      final flak = unit(UnitType.mobileFlak, 6, 0);
      final enemyHome = building(BuildingType.airfield, 30, 0, foe);
      final guard = unit(UnitType.fighter, 30, 0, foe);
      var real = run(world(units: [flak, guard], buildings: [enemyHome]).copyWith(currentPlayerId: foe),
          AirPatrol(foe, [guard.id], pos(20, 0)));
      real = real.copyWith(currentPlayerId: me, shotsUsed: const {});
      final tracker = PerceptionTracker(me);
      expect(sees(tracker.of(real), guard), isFalse);
      real = run(real, MoveUnit(me, flak.id, pos(8, 0)));
      expect(GameState.unitById(tracker.of(real).units, guard.id)!.position, pos(20, 0), reason: 'its base is out of sight');
      real = run(real, MoveUnit(me, flak.id, pos(7, 0)));
      expect(sees(tracker.of(real), guard), isFalse);
      real = run(real, MoveUnit(me, flak.id, pos(8, 0)));
      tracker.of(real);
      real = AirOrders.prunePatrols(real.copyWith(units: [for (final u in real.units) if (u.id != guard.id) u]));
      expect(sees(tracker.of(real), guard), isFalse);
    });

    test('a scouting flight and the end of what it uncovered', () {
      final scout = unit(UnitType.scoutPlane, 0, 0);
      final far = unit(UnitType.legionary, 16, 6, foe);
      var real = world(units: [scout, far], buildings: [home]);
      final tracker = PerceptionTracker(me);
      expect(sees(tracker.of(real), far), isFalse);
      real = run(real, AirScout(me, [scout.id], pos(16, 0)));
      expect(real.reveals, isNotEmpty);
      final seen = tracker.of(real);
      expect(sees(seen, far), isTrue);
      real = AirOrders.beginTurn(real, me);
      expect(sees(tracker.of(real), far), isFalse);
      // The uncovered tiles alone, over an empty part of the map.
      final hidden = tracker.of(real);
      real = real.copyWith(reveals: [Reveal(playerId: me, centre: pos(-20, 0), radius: 4)]);
      expect(followed(hidden, tracker.of(real)), isTrue);
    });

    test('a memory that changes out of sight: a unit comes to the base of a patrolling AWACS', () {
      // What is remembered after a command counts the far sight of the aircraft of that tile, which see elsewhere.
      final awacs = unit(UnitType.awacs, 0, 0);
      final rider = unit(UnitType.rider, 1, 0);
      final barracks = building(BuildingType.barracks, 20, 0, foe);
      var real = world(units: [awacs, rider], buildings: [home, barracks]);
      real = run(real, AirPatrol(me, [awacs.id], pos(-12, 0)));
      final tracker = PerceptionTracker(me);
      expect(tracker.of(real).buildings.map((b) => b.id), isNot(contains(barracks.id)));
      real = run(real, MoveUnit(me, rider.id, pos(0, 0)));
      expect(tracker.of(real).buildings.map((b) => b.id), contains(barracks.id));
    });

    test('shots used are told of what is known only', () {
      final flak = building(BuildingType.flakTower, 5, 0, foe);
      final hidden = building(BuildingType.flakTower, 40, 0, foe);
      final mine = unit(UnitType.mobileFlak, 1, 1);
      final real = world(units: [mine], buildings: [home, flak, hidden])
          .copyWith(shotsUsed: {flak.id: 1, hidden.id: 1, mine.id: 1});
      expect(PerceptionTracker(me).of(real).shotsUsed.keys, unorderedEquals([flak.id, mine.id]));
    });
  });

  group('random walks of air forces', () {
    const flyers = [
      UnitType.fighter,
      UnitType.fighter,
      UnitType.bomber,
      UnitType.scoutPlane,
      UnitType.awacs,
      UnitType.attackHelicopter,
    ];
    const ground = [UnitType.legionary, UnitType.mobileFlak, UnitType.rider, UnitType.soldierTroop];

    for (final fog in [true, false]) {
      for (var seed = 1; seed <= 6; seed++) {
        test('${fog ? 'fog on' : 'fog off'}, seed $seed: moves, air orders, losses and turns', () {
          final rng = Random(seed);
          Position any() => pos(rng.nextInt(70) - 25, rng.nextInt(30) - 15);
          final fields = {me: pos(-10, 0), foe: pos(24, 0)};
          var real = world(fog: fog, units: [
            for (final e in fields.entries) ...[
              for (final t in flyers) unit(t, e.value.x, e.value.y, e.key),
              for (var i = 0; i < 10; i++) unit(ground[rng.nextInt(ground.length)], any().x, any().y, e.key),
            ],
          ], buildings: [
            for (final e in fields.entries) ...[
              building(BuildingType.airfield, e.value.x, e.value.y, e.key),
              for (var i = 0; i < 6; i++) building(BuildingType.farm, e.value.x + rng.nextInt(30) - 15, i * 4 - 12, e.key),
              building(BuildingType.flakTower, e.value.x + 5, 3, e.key),
            ],
          ]);
          final trackers = {me: PerceptionTracker(me), foe: PerceptionTracker(foe)};
          var owner = me;
          var patrols = 0, reveals = 0, losses = 0, rounds = 0;
          for (var step = 0; step < 500; step++) {
            if (step % 25 == 24) {
              // The other side's turn, now and then a new round.
              owner = owner == me ? foe : me;
              if (owner == me) {
                real = TurnService.finishRound(real);
                rounds++;
              }
              real = AirOrders.beginTurn(real, owner).copyWith(currentPlayerId: owner);
              real = real.copyWith(units: [for (final u in real.units) u.ownerID == owner ? u.copyWith(actionsLeft: u.maxActions) : u]);
            }
            var mine = [for (final u in real.units) if (u.ownerID == owner) u];
            // Half of the steps are an aircraft's.
            final air = [for (final u in mine) if (u.isAir) u];
            if (air.isNotEmpty && rng.nextBool()) mine = air;
            if (mine.isEmpty) break;
            final u = mine[rng.nextInt(mine.length)];
            final what = rng.nextInt(12);
            if (what == 0 && rng.nextBool()) {
              // A unit of either side is gone (a patrolling one too, more often than not).
              final ids = real.patrols.isNotEmpty && rng.nextInt(3) > 0
                  ? real.patrols[rng.nextInt(real.patrols.length)].unitId
                  : real.units[rng.nextInt(real.units.length)].id;
              real = AirOrders.prunePatrols(real.copyWith(units: [for (final x in real.units) if (x.id != ids) x]));
              losses++;
            } else if (what == 1 && u.isAir) {
              // A patrol or an uncovered area that begins or ends without anything else happening.
              final at = pos(u.position.x + rng.nextInt(25) - 12, u.position.y + rng.nextInt(9) - 4);
              final patrolling = real.patrols.any((p) => p.unitId == u.id);
              real = rng.nextBool()
                  ? real.copyWith(patrols: [
                      for (final p in real.patrols) if (p.unitId != u.id) p,
                      if (!patrolling && u.spec.airOrders.contains(AirOrder.patrol)) Patrol(unitId: u.id, ownerId: owner, centre: at),
                    ])
                  : real.copyWith(reveals: [
                      ...real.reveals.skip(rng.nextInt(2)),
                      Reveal(playerId: owner, centre: at, radius: 4 + rng.nextInt(8)),
                    ]);
            } else {
              final GameCommand command;
              if (u.isAir) {
                final at = pos(u.position.x + rng.nextInt(25) - 12, u.position.y + rng.nextInt(9) - 4);
                command = switch (what % 4) {
                  0 || 1 => u.spec.airOrders.contains(AirOrder.patrol) ? AirPatrol(owner, [u.id], at) : AirScout(owner, [u.id], at),
                  2 => AirAttack(owner, [u.id], at),
                  _ => AirScout(owner, [u.id], at),
                };
              } else {
                final enemies = [for (final e in real.units) if (e.ownerID != owner && e.position.manhattanDistance(u.position) <= 2) e];
                command = enemies.isNotEmpty && what < 4
                    ? Attack(owner, u.id, enemies.first.position)
                    : MoveUnit(owner, u.id, pos(u.position.x + rng.nextInt(5) - 2, u.position.y + rng.nextInt(5) - 2));
              }
              final result = executeCommand(real, command);
              if (result.ok) {
                real = result.state;
                if (command is AirPatrol) patrols++;
                if (command is AirScout) reveals++;
              }
            }
            // The side whose turn it is is asked after every step (and checked by the tracker), the other now and then.
            trackers[owner]!.of(real);
            if (step % 7 == 0) trackers[owner == me ? foe : me]!.of(real);
          }
          expect(patrols, greaterThan(1));
          expect(reveals, greaterThan(1));
          expect(losses, greaterThan(3));
          expect(rounds, greaterThan(5));
        });
      }
    }
  });

  test('a new aircraft that is on patrol at the next look sees from the centre of its patrol', () {
    PerceptionTracker.check = true;
    addTearDown(() => PerceptionTracker.check = false);
    var real = world(units: [unit(UnitType.legionary, 0, 0), unit(UnitType.legionary, 24, 0, foe), unit(UnitType.legionary, 12, 0, foe)], buildings: [building(BuildingType.airfield, 0, 0)]);
    final tracker = PerceptionTracker(me)..of(real);
    final fighter = unit(UnitType.fighter, 0, 0);
    real = real.copyWith(units: [...real.units, fighter]);
    final sent = executeCommand(real, AirPatrol(me, [fighter.id], pos(14, 0)));
    expect(sent.ok, isTrue);
    expect(tracker.of(sent.state).units.length, Perception.of(sent.state, me).units.length);
  });

  test('an ally refreshing the round of a remembered building changes whose memory is shown', () {
    final theirs = building(BuildingType.barracks, 20, 0, foe);
    final mine = theirs.copyWith(level: 3);
    final awacs = unit(UnitType.awacs, 0, 0, 'pal'), rider = unit(UnitType.rider, 1, 0, 'pal');
    var real = world(units: [awacs, rider, unit(UnitType.rider, -8, 0)], buildings: [building(BuildingType.airfield, 0, 0, 'pal'), theirs]);
    real = real.copyWith(
        currentPlayerId: 'pal',
        turn: 5,
        playerManager: real.playerManager.addPlayer(Player.ai(id: 'pal', name: 'Pal', resources: ResourcesCollection.initial())),
        diplomacy: real.diplomacy.withRelation(me, 'pal', const Relation(DiplomaticStatus.alliance, since: 1)),
        fogMemory: {me: FogMemory({mine.id: RememberedBuilding(mine, 4)}), 'pal': FogMemory({theirs.id: RememberedBuilding(theirs, 4)})});
    real = executeCommand(real, AirPatrol('pal', [awacs.id], pos(-12, 0))).state;
    final tracker = PerceptionTracker(me)..of(real);
    final moved = executeCommand(real, MoveUnit('pal', rider.id, pos(0, 0)));
    expect(moved.ok, isTrue);
    int level(GameState s) => s.buildings.firstWhere((b) => b.id == theirs.id).level;
    expect(level(tracker.of(moved.state)), level(Perception.of(moved.state, me)));
  });
}
