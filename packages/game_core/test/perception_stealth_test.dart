import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/list_changes.dart';
import 'package:test/test.dart';

/// The concealment layer of the perception (arsenal concept 6.2.2 rule 7, stage 2, PR 2.2): `Perception.of` and `PerceptionTracker.of`
/// return the state without the units concealed from the viewer's side, with fog of war on and off, and exactly what they returned before
/// when nothing is concealed. The tracker's `check` mode is the oracle (it compares every answer with `Perception.of`), run here over seeded
/// random walks of units on a sea with submarines on both sides.
const me = 'player', foe = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

GameState sea({List<Unit> units = const [], List<Building> buildings = const [], bool fog = false, bool war = true, int turn = 5, Map<String, Set<String>> done = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -14; x <= 14; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.water));
    }
  }
  final s = GameState.empty().copyWith(
    map: map,
    turn: turn,
    units: units,
    buildings: buildings,
    fogOfWar: fog,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    research: {for (final e in done.entries) e.key: PlayerResearch(completed: e.value)},
  );
  return war ? s.withEveryoneAtWar() : s;
}

void main() {
  setUp(() {
    GameRng.seed(1);
    Perception.measure = true;
    Perception.perceptionScans = Perception.concealTiles = 0;
  });
  tearDown(() {
    Perception.measure = false;
    PerceptionTracker.check = false;
  });

  group('with no stealth unit on the map the perception is what it was before the layer', () {
    test('fog off: the real state itself, for `Perception.of` and for the tracker, and no scan beyond the check of the list', () {
      final s = sea(units: [unit(UnitType.warship, 0, 0, me), unit(UnitType.destroyer, 5, 0, foe)]);
      expect(identical(Perception.of(s, me), s), isTrue);
      expect(identical(PerceptionTracker(me).of(s), s), isTrue);
      expect(Perception.perceptionScans, 0);
      expect(Perception.concealTiles, 0);
    });

    test('fog on: the same fog state as before; the tracker repeats it for the same game', () {
      final s = sea(units: [unit(UnitType.warship, 0, 0, me), unit(UnitType.destroyer, 5, 0, foe)], fog: true);
      final tracker = PerceptionTracker(me);
      final first = tracker.of(s);
      expect(identical(tracker.of(s), first), isTrue);
      expect(first.units.map((u) => u.id).toSet(), {for (final u in s.units) u.id}, reason: 'both in sight');
      expect(Perception.perceptionScans, 0);
    });

    test('a stealth unit that is concealed from nobody changes nothing: it is of the viewer\'s side, or exposed, or found', () {
      final mine = unit(UnitType.submarine, 0, 0, me), theirs = unit(UnitType.submarine, 9, 0, foe);
      var s = sea(units: [mine, theirs]);
      final seen = Perception.of(s, me);
      expect(seen.units.map((u) => u.id), [mine.id], reason: 'the other submarine is concealed from the viewer');
      // Exposed, it is in the perception, which then holds every unit: the base state (same units) is returned.
      s = StealthRules.expose(s, [theirs.id]);
      expect(identical(Perception.of(s, me), s), isTrue);
    });
  });

  group('without fog of war the filtered state keeps who is in', () {
    test('a rival whose only unit is a concealed submarine and who has no base is not eliminated on the perception', () {
      final mine = unit(UnitType.warship, 0, 0, me), hidden = unit(UnitType.submarine, 9, 0, foe);
      final real = sea(units: [mine, hidden], turn: 5);
      expect(real.isEliminated(foe), isFalse, reason: 'the real game: it has a unit');
      final seen = Perception.of(real, me);
      expect(seen.units.map((u) => u.id), [mine.id]);
      expect(seen.playersIn, isNotNull);
      expect(seen.isEliminated(foe), isFalse, reason: 'elimination is public: playersIn is the real one');
      // Without playersIn the same list would read the rival as out (the reason for the rule).
      expect(real.copyWith(units: seen.units).isEliminated(foe), isTrue);
      expect(seen.activePlayerIds, real.activePlayerIds);
      expect(seen.isGameOver, real.isGameOver);
    });

    test('the filtered state is the same object while nothing changes, and its list is the same list', () {
      final real = sea(units: [unit(UnitType.warship, 0, 0, me), unit(UnitType.submarine, 9, 0, foe)]);
      final first = Perception.of(real, me);
      expect(identical(Perception.of(real, me), first), isTrue);
      final tracker = PerceptionTracker(me);
      expect(identical(tracker.of(real), tracker.of(real)), isTrue);
      expect(identical(tracker.of(real).units, first.units), isTrue, reason: 'the filtered list of one side is one list');
    });
  });

  group('after a move the filtered list is patched, not filtered again', () {
    test('the moved unit is replaced in a copy noted as one, the others are the same objects, the concealed one stays out', () {
      final ship = unit(UnitType.warship, 0, 0, me), other = unit(UnitType.destroyer, -9, 0, me);
      final hidden = unit(UnitType.submarine, 9, 0, foe);
      final real = sea(units: [hidden, ship, other]);
      final tracker = PerceptionTracker(me);
      final first = tracker.of(real);
      final moved = MovementRules.moveUnit(real, me, ship.id, pos(1, 0));
      expect(moved.ok, isTrue);
      final second = tracker.of(moved.state);
      expect(second.units.map((u) => u.id), [ship.id, other.id]);
      expect(second.units.first.position, pos(1, 0));
      expect(identical(second.units.last, first.units.last), isTrue);
      expect(ListChanges.between(first.units, second.units), [0]);
    });
  });

  group('with fog of war on the concealed units are left out of the fog state', () {
    test('a submarine in sight and not found is not in the perception; a destroyer next to it finds it', () {
      final destroyerFar = unit(UnitType.destroyer, 0, 0, me), hidden = unit(UnitType.submarine, 6, 0, foe);
      var real = sea(units: [destroyerFar, hidden], fog: true);
      expect(Perception.of(real, me).units.map((u) => u.id), [destroyerFar.id], reason: '6 tiles: the destroyer finds it from 4');
      expect(PerceptionTracker(me).of(real).units.map((u) => u.id), [destroyerFar.id]);
      real = sea(units: [unit(UnitType.destroyer, 3, 0, me), hidden], fog: true);
      expect(Perception.of(real, me).units, hasLength(2), reason: '3 tiles: found');
    });

    test('an ally\'s detector finds it for the side: detection is shared', () {
      final mine = unit(UnitType.warship, 0, 0, me), friend = unit(UnitType.destroyer, 6, 0, 'ai_player_1'), hidden = unit(UnitType.submarine, 8, 0, foe);
      var real = sea(units: [mine, friend, hidden], fog: true, war: false);
      real = real.copyWith(diplomacy: real.diplomacy.withRelation(me, 'ai_player_1', const Relation(DiplomaticStatus.alliance, since: 0)));
      real = real.copyWith(diplomacy: real.diplomacy.withRelation(me, foe, const Relation(DiplomaticStatus.war, since: 0)));
      expect(Perception.of(real, me).units.map((u) => u.id), containsAll([mine.id, friend.id, hidden.id]));
    });
  });

  group('two viewers on one state (N-02b)', () {
    test('one scan serves both on the first pass, none on the second, and the same list identities on the second pass', () {
      final real = sea(units: [unit(UnitType.destroyer, 0, 0, me), unit(UnitType.submarine, 9, 0, foe), unit(UnitType.submarine, -9, 2, me)]);
      final ta = PerceptionTracker(me), tb = PerceptionTracker(foe);
      final a1 = ta.of(real), b1 = tb.of(real);
      expect(Perception.perceptionScans, 1, reason: 'the scan of the state covers every player: at most one for each viewer, here one for both');
      final a2 = ta.of(real), b2 = tb.of(real);
      expect(Perception.perceptionScans, 1, reason: 'none on the second pass');
      expect(identical(a1.units, a2.units), isTrue);
      expect(identical(b1.units, b2.units), isTrue);
      // Alternating the viewers once more: still no scan, the identities hold.
      final a3 = ta.of(real);
      expect(identical(a3, a1), isTrue);
      expect(Perception.perceptionScans, 1);
      // Each side sees its own submarine and not the other's.
      expect(a1.units.map((u) => u.type), [UnitType.destroyer, UnitType.submarine]);
      expect(b1.units.where((u) => u.ownerID == me && u.spec.stealth != null), isEmpty, reason: 'the other side\'s submarine is concealed from it');
    });

    test('`Perception.of` alternating two viewers also scans once', () {
      final real = sea(units: [unit(UnitType.destroyer, 0, 0, me), unit(UnitType.submarine, 9, 0, foe)]);
      for (var pass = 0; pass < 3; pass++) {
        Perception.of(real, me);
        Perception.of(real, foe);
      }
      expect(Perception.perceptionScans, 1);
    });
  });

  test('the stealth units of lists asked in turns, each copied from its own, are those of the list', () {
    List<Unit> moved(List<Unit> list, int at) {
      final next = list.sublist(0)..[at] = list[at].copyWith(position: pos(list[at].position.x, list[at].position.y + 1));
      ListChanges.replaced(next, list, [at]);
      return next;
    }

    var real = [unit(UnitType.destroyer, 0, 0, me), unit(UnitType.submarine, 9, 0, foe), unit(UnitType.submarine, -9, 0, me)];
    var seen = [real[0], real[2]];
    for (var step = 0; step < 6; step++) {
      for (final list in [real, seen]) {
        expect(StealthRules.stealthUnits(list), list.where((u) => u.spec.stealth != null).toList());
      }
      real = moved(real, step % real.length);
      seen = moved(seen, step % seen.length);
    }
  });

  group('a building list that differs in nothing a detector reads keeps the scan', () {
    GameState replaced(GameState s, Building b) {
      final list = s.buildings.sublist(0)..[0] = b;
      ListChanges.replaced(list, s.buildings, [0]);
      return s.copyWith(buildings: list);
    }

    test('an upgraded or hit building: no new scan; another owner or tile: a new one', () {
      final harbour = Building.create(BuildingType.harbour, pos(-12, 0), ownerID: me);
      final real = sea(units: [unit(UnitType.destroyer, 0, 0, me), unit(UnitType.submarine, 9, 0, foe)], buildings: [harbour]);
      final side = {me};
      final before = StealthRules.concealedFrom(real, side);
      expect(before, hasLength(1));
      expect(Perception.perceptionScans, 1);
      for (final b in [harbour.upgrade(), harbour.copyWith(currentHealth: 1)]) {
        expect(identical(StealthRules.concealedFrom(replaced(real, b), side), before), isTrue);
        expect(Perception.perceptionScans, 1);
      }
      StealthRules.concealedFrom(replaced(real, harbour.copyWith(ownerID: foe)), side);
      expect(Perception.perceptionScans, 2);
      StealthRules.concealedFrom(replaced(real, harbour.copyWith(position: pos(9, 1))), side);
      expect(Perception.perceptionScans, 3);
    });
  });

  group('the tracker oracle over seeded random walks with submarines', () {
    // Both sides move ships and submarines at random on a sea with a harbour or two; every answer of the tracker is compared with
    // `Perception.of` (`PerceptionTracker.check`), the kept concealed set with one worked out from scratch (`StealthRules`), and the
    // hidden units are never in the answer.
    for (final fog in [false, true]) {
      for (final seed in [1, 2, 3]) {
        test('${fog ? 'fog on' : 'fog off'}, seed $seed: 60 rounds of moves, attacks and exposure', () {
          PerceptionTracker.check = true;
          final rng = Random(seed);
          const types = [UnitType.submarine, UnitType.submarine, UnitType.destroyer, UnitType.warship, UnitType.cruiser];
          final units = <Unit>[];
          for (final owner in [me, foe]) {
            for (var i = 0; i < 6; i++) {
              units.add(unit(types[rng.nextInt(types.length)], rng.nextInt(20) - 10, rng.nextInt(10) - 5, owner));
            }
          }
          var real = sea(units: units, fog: fog, buildings: [
            Building.create(BuildingType.harbour, pos(-12, 0), ownerID: me),
            Building.create(BuildingType.harbour, pos(12, 0), ownerID: foe),
          ]);
          final trackers = {me: PerceptionTracker(me), foe: PerceptionTracker(foe)};
          for (var step = 0; step < 240; step++) {
            final owner = step.isEven ? me : foe;
            final mine = real.units.where((u) => u.ownerID == owner).toList();
            if (mine.isEmpty) break;
            final u = mine[rng.nextInt(mine.length)];
            final target = pos((u.position.x + rng.nextInt(7) - 3).clamp(-13, 13), (u.position.y + rng.nextInt(5) - 2).clamp(-7, 7));
            // A plain move through the rules (a bump may stop it), now and then an attack on a tile with a visible enemy.
            if (rng.nextInt(4) == 0) {
              final enemies = real.units.where((e) => e.ownerID != owner && e.position.manhattanDistance(u.position) <= 3).toList();
              if (enemies.isNotEmpty) real = CombatRules.attack(real, owner, u.id, enemies.first.position).state;
            } else {
              real = MovementRules.moveUnit(real, owner, u.id, target).state;
            }
            if (step % 8 == 7) {
              // A new round: the actions are back, the exposures run out.
              real = real.copyWith(turn: real.turn + 1, units: [for (final x in real.units) x.copyWith(actionsLeft: x.maxActions)]);
            }
            for (final e in trackers.entries) {
              final seen = e.value.of(real);
              final side = Vision.sideOf(real, e.key);
              final hidden = StealthRules.concealedFrom(real, side);
              for (final h in hidden) {
                expect(seen.units.any((x) => x.id == h), isFalse, reason: 'step $step: ${e.key} must not see $h');
              }
              if (!fog) {
                expect(seen.units.length, real.units.length - hidden.length, reason: 'step $step: fog off, only the concealed are missing');
              }
            }
          }
        });
      }
    }
  });
}
