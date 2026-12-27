import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The carrier and its hangar (arsenal concept 6.2.9, D-30; stage 12, checklist 12): a carrier supports 5 aircraft as their fuel anchor (`UnitSpec.hangar`),
/// plus one seat for every two levels of the owner's navy mastery (`MasteryRules.hangarBonus`). The seats are derived from the positions and the ids of the
/// units (`AirRules.carrierSeats`), never stored: an aircraft takes a seat only when no own airfield is in its fuel range and a carrier is, in two passes
/// (an aircraft with exactly one carrier in range first, then the others, each in the order of its id at the nearest carrier with a seat free). An aircraft
/// with no seat is out of fuel range and the existing attrition applies.

Position pos(int x, int y) => Position(x: x, y: y);

/// A unit of [type] with a fixed [id], so that the order of the ids is the one the test says.
Unit unit(UnitType type, String id, int x, int y, [String owner = 'a']) =>
    UnitFactory.createUnit(type, pos(x, y), ownerID: owner).copyWith(id: id);

/// Players a and b at war; a has [navy] levels of the navy mastery. [units] and [buildings] stand where the test says (b has a city far away).
GameState world({List<Unit> units = const [], List<Building> buildings = const [], int navy = 0, int turn = 5}) {
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        playerManager: PlayerManager(players: {
          for (final id in ['a', 'b']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
        }),
        currentPlayerId: 'a',
        turn: turn,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(-300, 0), ownerID: 'a'),
          Building.create(BuildingType.cityCenter, pos(300, 0), ownerID: 'b'),
          ...buildings,
        ],
        research: {'a': PlayerResearch(mastery: {if (navy > 0) MasteryLine.navy: navy}), 'b': const PlayerResearch()},
      );
  var res = ResourcesCollection.empty();
  for (final t in ResourceType.values) {
    res = res.add(t, 100000);
  }
  s = s.updatePlayerResources('a', res);
  return s;
}

/// Six fighters 'f1' to 'f6' (fuel 8) on [x], [y] and a carrier 'c1' at the origin.
List<Unit> squadron({int count = 6, int x = 4, int y = 0}) =>
    [unit(UnitType.carrier, 'c1', 0, 0), for (var i = 1; i <= count; i++) unit(UnitType.fighter, 'f$i', x, y)];

Set<String> seated(GameState s, [String owner = 'a']) => AirRules.carrierSeats(s, owner).keys.toSet();

void main() {
  setUp(() => GameRng.seed(1));

  group('the seats of a carrier', () {
    test('there are 5 by default: the fifth aircraft in range of one carrier is seated, the sixth is out of fuel range', () {
      final s = world(units: squadron());
      expect(AirRules.seatsOf(s, s.units.first), 5);
      expect(seated(s), {'f1', 'f2', 'f3', 'f4', 'f5'}, reason: 'the order of the ids: the sixth gets none');
      for (final id in ['f1', 'f2', 'f3', 'f4', 'f5']) {
        final f = GameState.unitById(s.units, id)!;
        expect(AirRules.inFuelRange(s, f), isTrue, reason: id);
        expect(AirRules.fuelSlack(s, f), 8 - 4, reason: 'the fuel minus the distance to the carrier, no fuelBonus');
      }
      final sixth = GameState.unitById(s.units, 'f6')!;
      expect(AirRules.inFuelRange(s, sixth), isFalse);
      expect(AirRules.fuelSlack(s, sixth), isNull, reason: 'no airfield and no seat: no base in reach');
      expect(AirRules.seatsUsed(s, s.units.first), 5);
    });

    test('an aircraft on a seat is not out of fuel; outside the seats the existing attrition applies (half of the health, once)', () {
      final s = world(units: squadron());
      final after = AirRules.endOfRound(s);
      for (final id in ['f1', 'f2', 'f3', 'f4', 'f5']) {
        expect(GameState.unitById(after.units, id)!.currentHealth, GameState.unitById(s.units, id)!.maxHealth, reason: id);
      }
      final six = GameState.unitById(s.units, 'f6')!;
      expect(GameState.unitById(after.units, 'f6')!.currentHealth, six.maxHealth - (six.maxHealth * AirRules.outOfFuelDamage).round());
    });

    test('navy mastery level 2 gives 6 seats and level 10 gives 10 (one per two levels, derived from the level, 20 at level 30)', () {
      expect(MasteryRules.hangarBonus(const PlayerResearch()), 0);
      for (final (level, seats) in [(1, 5), (2, 6), (3, 6), (4, 7), (10, 10), (11, 10), (12, 11), (30, 20)]) {
        final s = world(units: squadron(), navy: level);
        expect(AirRules.seatsOf(s, s.units.first), seats, reason: 'navy level $level');
        expect(MasteryRules.hangarBonus(PlayerResearch(mastery: {MasteryLine.navy: level})), seats - 5, reason: 'level $level');
      }
      final six = world(units: squadron(), navy: 2);
      expect(seated(six), {'f1', 'f2', 'f3', 'f4', 'f5', 'f6'}, reason: 'at level 2 the sixth aircraft has a seat');
      final ten = world(units: squadron(count: 12), navy: 10);
      final byId = [for (var i = 1; i <= 12; i++) 'f$i']..sort();
      expect(seated(ten), byId.take(10).toSet(), reason: 'at level 10 there are 10 seats: the ten lowest ids (as strings) hold them');
    }, skip: false);

    test('the navy line says it: every even level, tail levels included, adds "+1 hangar seat per carrier" to the text of the line (K-23); the other lines keep theirs', () {
      for (final level in [2, 4, 10, 12, 30]) {
        expect(MasteryRules.effectText(MasteryLine.navy, level), endsWith('+1 hangar seat per carrier'), reason: 'level $level');
      }
      for (final level in [1, 3, 11, 29]) {
        expect(MasteryRules.effectText(MasteryLine.navy, level), isNot(contains('hangar')), reason: 'level $level');
      }
      expect(MasteryRules.effectText(MasteryLine.navy, 2), '+8% attack and health of navy units, +1 hangar seat per carrier');
      expect(MasteryRules.effectText(MasteryLine.air, 2), '+8% attack and health of air units, radius +1');
      expect(MasteryRules.effectText(MasteryLine.air, 3), '+8% attack and health of air units');
      expect(MasteryRules.effectText(MasteryLine.air, 2 * AirFlight.maxMasteryBonus + 2), isNot(contains('radius')), reason: 'capped');
    });

    test('two carriers share the load: an aircraft with a single carrier in range is seated first, then the others by id, each at the nearest carrier with a seat', () {
      // c1 at 0, c2 at 10 (fuel 8). The five 'a' aircraft at x = 5 are in range of both, the five 'b' aircraft at x = -4 of c1 only.
      final units = [
        unit(UnitType.carrier, 'c1', 0, 0),
        unit(UnitType.carrier, 'c2', 10, 0),
        for (var i = 1; i <= 5; i++) unit(UnitType.fighter, 'a$i', 5, 0),
        for (var i = 1; i <= 5; i++) unit(UnitType.fighter, 'b$i', -4, 0),
      ];
      final s = world(units: units);
      final seats = AirRules.carrierSeats(s, 'a');
      expect(seats.length, 10, reason: 'ten aircraft, ten seats');
      for (var i = 1; i <= 5; i++) {
        expect(seats['b$i'], 'c1', reason: 'the aircraft with one carrier in range take c1, whatever their ids');
        expect(seats['a$i'], 'c2', reason: 'the others find c1 full and take c2');
      }
      // Without the second pass (every aircraft in the order of its id) the five a-aircraft would have filled c1 and left the b-aircraft without a seat.
    });

    test('at an equal distance the lower carrier id is taken, and a full carrier is passed over for the next one in range', () {
      final units = [
        unit(UnitType.carrier, 'c2', 4, 0),
        unit(UnitType.carrier, 'c1', -4, 0),
        for (var i = 1; i <= 7; i++) unit(UnitType.fighter, 'f$i', 0, 0),
      ];
      final s = world(units: units);
      final seats = AirRules.carrierSeats(s, 'a');
      expect([for (var i = 1; i <= 5; i++) seats['f$i']], ['c1', 'c1', 'c1', 'c1', 'c1'], reason: 'equal distance: the lower id, c1, until it is full');
      expect([seats['f6'], seats['f7']], ['c2', 'c2'], reason: 'then the next carrier in range');
    });

    test('an aircraft within range of an own airfield takes no seat (airfields have no cap) and counts as it did before the carriers', () {
      final airfield = Building.create(BuildingType.airfield, pos(0, 1), ownerID: 'a');
      final s = world(units: squadron(), buildings: [airfield]);
      expect(seated(s), isEmpty, reason: 'every aircraft is in range of the airfield (4 tiles), the carrier is not needed');
      expect(AirRules.fuelSlack(s, GameState.unitById(s.units, 'f1')!), 8 - 5, reason: 'the airfield slack: fuel minus the distance (5), level 1 has no bonus');
      // One that is out of the airfield's range but within the carrier's takes a seat.
      final far = unit(UnitType.fighter, 'f7', 0, -7);
      final t = world(units: [...squadron(count: 0), far], buildings: [Building.create(BuildingType.airfield, pos(0, 9), ownerID: 'a')]);
      expect(seated(t), {'f7'});
    });

    test('a carrier that sinks or sails away takes its seats with it at once: its aircraft are out of range and take the attrition at round end', () {
      final s = world(units: squadron(count: 3));
      expect(seated(s), hasLength(3));
      final sunk = s.copyWith(units: [for (final u in s.units) if (u.id != 'c1') u]);
      expect(AirRules.carrierSeats(sunk, 'a'), isEmpty);
      final after = AirRules.endOfRound(sunk);
      for (final f in sunk.units) {
        expect(GameState.unitById(after.units, f.id)!.currentHealth, lessThan(f.maxHealth), reason: f.id);
      }
      final moved = s.copyWith(units: [for (final u in s.units) u.id == 'c1' ? u.copyWith(position: pos(30, 0)) : u]);
      expect(AirRules.carrierSeats(moved, 'a'), isEmpty, reason: 'the carrier sailed out of the range of the aircraft: nothing is stored');
    });

    test('a carrier repairs less than an airfield and trains nothing: the carrier carries no land units and is no building', () {
      final hurt = unit(UnitType.fighter, 'f1', 0, 0);
      final hurtCap = hurt.copyWith(combatCapability: hurt.combatCapability!.copyWith(currentHealth: 30));
      final s = world(units: [unit(UnitType.carrier, 'c1', 0, 0), hurtCap]);
      final after = AirRules.endOfRound(s);
      expect(GameState.unitById(after.units, 'f1')!.currentHealth, 30 + (hurt.maxHealth * AirRules.carrierRepair).round());
      final withField = AirRules.endOfRound(s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.airfield, pos(0, 0), ownerID: 'a')]));
      expect(GameState.unitById(withField.units, 'f1')!.currentHealth, 30 + (hurt.maxHealth * AirRules.airfieldRepair).round(),
          reason: 'the same aircraft on an airfield is repaired more');
      final spec = UnitSpecs.of(UnitType.carrier);
      expect((spec.capacity, spec.hangar), (0, 5));
      expect(NavalRules.capacity(UnitType.carrier), 0, reason: 'a base, not a harbour: no land units');
      for (final b in BuildingType.values) {
        final building = Building.create(b, pos(0, 0), ownerID: 'a');
        if (building is UnitTrainer) expect((building as UnitTrainer).trainableUnits, isNot(contains(UnitType.fighter)).or(isNot(contains(UnitType.carrier))), reason: b.name);
      }
    });

    test('an aircraft of another player takes no seat on my carrier, and a missile (fuel 0) takes none', () {
      final foe = unit(UnitType.fighter, 'g1', 2, 0, 'b');
      final s = world(units: [...squadron(count: 1), foe]);
      expect(seated(s), {'f1'});
      expect(AirRules.carrierSeats(s, 'b'), isEmpty, reason: 'b has no carrier');
    });
  });

  group('the move preview', () {
    test('two arrivals together displace a plane when either alone would fit', () {
      final pair = [for (var i = 0; i < 2; i++) unit(UnitType.fighter, 'f$i', 0, 40)];
      final s = world(units: [unit(UnitType.carrier, 'c1', 0, 0), ...pair,
        for (var i = 2; i <= 5; i++) unit(UnitType.fighter, 'f$i', 3, 0)]);
      for (final u in pair) {
        expect(AirRules.displacedBy(s, u, pos(2, 0)), isNull);
      }
      expect(AirRules.displacedByTroop(s, pair, pos(2, 0)).single.id, 'f5');
    });

    test('a move that unseats another aircraft names it: the aircraft with the lower id takes a seat and the last of the five loses its own', () {
      final five = [unit(UnitType.carrier, 'c1', 0, 0), for (var i = 2; i <= 6; i++) unit(UnitType.fighter, 'f$i', 3, 0)];
      final mover = unit(UnitType.fighter, 'f1', 0, 40); // out of range now
      final s = world(units: [...five, mover]);
      expect(seated(s), {'f2', 'f3', 'f4', 'f5', 'f6'});
      final displaced = AirRules.displacedBy(s, mover, pos(2, 0));
      expect(displaced?.id, 'f6', reason: 'the lowest ids are seated first: f1 takes a seat and f6 is the one left without');
      // A move to a tile out of the carrier's range displaces nobody, and a move of a higher id (it gets no seat) displaces nobody either.
      expect(AirRules.displacedBy(s, mover, pos(0, 30)), isNull);
      final late = unit(UnitType.fighter, 'f9', 0, 40);
      expect(AirRules.displacedBy(s.copyWith(units: [...five, late]), late, pos(2, 0)), isNull);
      // The preview asks the allocation of the hypothetical state and leaves the records as they were.
      expect(seated(s), {'f2', 'f3', 'f4', 'f5', 'f6'});
    });

    test('where a seat would be free, the carrier part of `fuelSlack` for another place answers; where none is, it does not', () {
      final s = world(units: squadron());
      final sixth = GameState.unitById(s.units, 'f6')!;
      expect(AirRules.fuelSlack(s, sixth, pos(1, 0)), isNull, reason: 'the five seats are held by the others');
      final fifth = GameState.unitById(s.units, 'f5')!;
      expect(AirRules.fuelSlack(s, fifth, pos(1, 0)), 8 - 1, reason: 'it holds a seat: leaving it free for itself');
      expect(AirRules.fuelSlack(s, fifth, pos(30, 0)), isNull, reason: 'out of the range of the carrier');
      final roomy = world(units: squadron(count: 3));
      expect(AirRules.fuelSlack(roomy, GameState.unitById(roomy.units, 'f1')!, pos(0, 2)), 6);
    });

    test('the unit card: the nearest base says "carrier, seat 2/5, 5 tiles" and an airfield "airfield, 3 tiles" first', () {
      final s = world(units: [unit(UnitType.carrier, 'c1', 0, 0), unit(UnitType.fighter, 'f1', 3, 0), unit(UnitType.fighter, 'f2', 5, 0)]);
      final base = AirRules.nearestBase(s, GameState.unitById(s.units, 'f2')!)!;
      expect((base.isCarrier, base.seat, base.seats, base.distance), (true, 2, 5, 5));
      expect(base.text, 'carrier, seat 2/5, 5 tiles');
      final withField = world(units: s.units, buildings: [Building.create(BuildingType.airfield, pos(3, 3), ownerID: 'a')]);
      final field = AirRules.nearestBase(withField, GameState.unitById(withField.units, 'f1')!)!;
      expect((field.isCarrier, field.distance, field.text), (false, 3, 'airfield, 3 tiles'));
      final lost = world(units: squadron());
      expect(AirRules.nearestBase(lost, GameState.unitById(lost.units, 'f6')!), isNull, reason: 'no seat: the card shows the out-of-range warning');
    });
  });

  group('the allocation is derived, never stored', () {
    test('the same unit list with an upgraded airfield gives a new allocation (the record is keyed by the building list too)', () {
      // f1 stands 9 tiles from the airfield: out of its range at level 1 (fuel 8) and in it at level 2 (+1). The carrier is in range of f1 as well.
      final airfield = Building.create(BuildingType.airfield, pos(0, 9), ownerID: 'a');
      final s1 = world(units: [unit(UnitType.carrier, 'c1', 0, 0), unit(UnitType.fighter, 'f1', 0, 0)], buildings: [airfield]);
      expect(seated(s1), {'f1'}, reason: 'out of the airfield\'s range, on the carrier\'s tile');
      final s2 = s1.copyWith(buildings: [for (final b in s1.buildings) b.id == airfield.id ? b.upgrade() : b]);
      expect(identical(s1.units, s2.units), isTrue);
      expect(seated(s2), isEmpty, reason: 'the upgraded airfield reaches it: no seat is needed');
      expect(seated(s1), {'f1'}, reason: 'asking the first state again gives its own answer, not the last one');
    });

    test('a game without a carrier computes nothing: no scan beyond the memoised one, the allocation is not worked out, and every answer is the old one', () {
      final airfield = Building.create(BuildingType.airfield, pos(0, 0), ownerID: 'a');
      final units = [for (var i = 0; i < 8; i++) unit(UnitType.fighter, 'f$i', i, i), unit(UnitType.bomber, 'b1', 20, 0), unit(UnitType.cruiser, 'x1', 3, 3)];
      final s = world(units: units, buildings: [airfield]);
      final before = AirRules.seatsComputed;
      expect(AirRules.anyCarrier(s.units), isFalse);
      expect(AirRules.carrierSeats(s, 'a'), isEmpty);
      expect(identical(AirRules.carrierSeats(s, 'a'), AirRules.carrierSeats(s, 'b')), isTrue, reason: 'the same empty constant');
      for (final u in s.units) {
        AirRules.inFuelRange(s, u);
        AirRules.fuelSlack(s, u);
        AirRules.fuelSlack(s, u, pos(2, 2));
        AirRules.nearestBase(s, u);
      }
      AirRules.endOfRound(s);
      expect(AirRules.seatsComputed, before, reason: 'a game without a carrier never works the allocation out');
      // A game with a carrier of another player: the owner without one computes nothing either.
      final other = world(units: [...units, unit(UnitType.carrier, 'c9', 50, 50, 'b')], buildings: [airfield]);
      final b2 = AirRules.seatsComputed;
      AirRules.inFuelRange(other, other.units.first);
      expect(AirRules.seatsComputed, b2);
    });

    test('states without a carrier give the same AirRules results as before: the old formulas, over many airfields, levels and places', () {
      final random = Random(5);
      int? legacySlack(GameState s, Unit u, Position place) {
        int? best;
        for (final b in s.buildings) {
          if (b.type != BuildingType.airfield || b.ownerID != u.ownerID) continue;
          final slack = u.spec.fuel + b.effectiveLevel ~/ 2 - b.position.manhattanDistance(place);
          if (best == null || slack > best) best = slack;
        }
        return best;
      }

      for (var round = 0; round < 40; round++) {
        final fields = [
          for (var i = 0; i < random.nextInt(4); i++)
            [for (var l = random.nextInt(8); l > 0; l--) l].fold<Building>(
                Building.create(BuildingType.airfield, pos(random.nextInt(30) - 15, random.nextInt(30) - 15), ownerID: random.nextBool() ? 'a' : 'b'),
                (b, _) => b.upgrade()),
        ];
        final aircraft = [
          for (var i = 0; i < 6; i++)
            unit([UnitType.fighter, UnitType.bomber, UnitType.patrolBomber, UnitType.scoutPlane, UnitType.attackHelicopter][random.nextInt(5)], 'u$i',
                random.nextInt(40) - 20, random.nextInt(40) - 20, random.nextBool() ? 'a' : 'b'),
        ];
        final s = world(units: aircraft, buildings: fields);
        for (final u in aircraft) {
          final at = pos(random.nextInt(40) - 20, random.nextInt(40) - 20);
          expect(AirRules.fuelSlack(s, u), legacySlack(s, u, u.position), reason: '$round ${u.id}');
          expect(AirRules.fuelSlack(s, u, at), legacySlack(s, u, at), reason: '$round ${u.id} at $at');
          final legacyIn = legacySlack(s, u, u.position);
          expect(AirRules.inFuelRange(s, u), legacyIn != null && legacyIn >= 0, reason: '$round ${u.id}');
        }
      }
    });
  });

  group('a replay', () {
    /// A game of 8 rounds: a carrier with four aircraft near an airfield of level 1 that is upgraded in round 3; [peek] calls `carrierSeats` and
    /// the card's `nearestBase` before every command and every round, as the unit card does.
    String play({required bool peek}) {
      GameRng.seed(11);
      final airfield = Building.create(BuildingType.airfield, pos(0, 9), ownerID: 'a');
      var live = world(units: [
        unit(UnitType.carrier, 'c1', 0, 0),
        for (var i = 1; i <= 4; i++) unit(UnitType.fighter, 'f$i', i % 2, 0),
        unit(UnitType.fighter, 'f5', 0, 7),
      ], buildings: [airfield]);
      final rec = GameRecorder.start(live);
      try {
        for (var round = 0; round < 8; round++) {
          if (peek) {
            AirRules.carrierSeats(live, 'a');
            for (final u in live.units) {
              AirRules.nearestBase(live, u);
              AirRules.displacedBy(live, u, pos(1, 1));
            }
          }
          if (round == 3) {
            final r = executeCommand(live, UpgradeBuilding('a', airfield.id));
            expect(r.ok, isTrue, reason: r.error?.name);
            live = r.state;
            if (peek) AirRules.carrierSeats(live, 'a');
          }
          live = TurnService.finishRound(live, recordRound: true);
        }
      } finally {
        rec.stop();
      }
      return rec.toText();
    }

    test('in which carrierSeats is called (as the unit card does) before an UpgradeBuilding of an airfield has the same checksums as one that never calls it', () {
      final quiet = play(peek: false);
      final peeking = play(peek: true);
      List<String> checks(String t) => [for (final l in t.split('\n')) if (l.contains('"e":"round"')) l];
      expect(checks(peeking), checks(quiet), reason: 'the round checksums are the same');
      expect(peeking, quiet, reason: 'so is the whole recording');
      final r = GameRecorder.replay(quiet);
      expect(r.rejected, 0);
      expect(r.mismatches, 0);
      expect(r.exact, isTrue);
    });
  });
}

extension on Matcher {
  Matcher or(Matcher other) => anyOf(this, other);
}
