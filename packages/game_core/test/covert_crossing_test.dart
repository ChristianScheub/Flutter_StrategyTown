import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The covert crossing of closed land (arsenal concept 6.2.3, stage 2, PR 2.3): the flag of `MoveUnit`, the covert variant of the closed land, the
/// covert bits of the path finder's caches, the round-end settlement of intruders (`CovertRules.settle`), the check of a path that crossed closed land
/// (`CovertRules.checkPath`) and the incident `IncidentKind.covertIntrusion`. 'player' is the crosser, 'ai_player' the land owner: a city on a small
/// island of an otherwise empty sea, its land the diamond of radius 5 round (0, 0), the building tiles (0, 0) and (1, 0).
const me = 'player', owner = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String who, {int actions = 24}) {
  final u = UnitFactory.createUnit(t, pos(x, y), ownerID: who);
  return u.copyWith(actionsLeft: actions);
}

GameState world({
  List<Unit> units = const [],
  List<Building> extra = const [],
  bool deep = true,
  bool war = false,
  int turn = 5,
  Map<String, Set<String>> done = const {},
}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      final land = x >= -1 && x <= 1 && y >= -1 && y <= 1;
      map = map.withTile(Tile(position: pos(x, y), type: land ? TileType.grass : TileType.water));
    }
  }
  final s = GameState.empty().copyWith(
    map: map,
    turn: turn,
    diplomacyDeep: deep,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    units: units,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: owner),
      Building.create(BuildingType.harbour, pos(1, 0), ownerID: owner),
      ...extra,
    ],
    research: {for (final e in done.entries) e.key: PlayerResearch(completed: e.value)},
  );
  return war ? s.withEveryoneAtWar() : s;
}

Unit get(GameState s, Unit u) => s.units.firstWhere((x) => x.id == u.id);

List<Incident> covertIncidents(GameState s) => [for (final i in s.diplomacy.incidents) if (i.kind == IncidentKind.covertIntrusion) i];

void main() {
  setUp(() => GameRng.seed(1));

  group('a covert move through closed land', () {
    test('succeeds without a declaration of war, and the same move without the flag stays refused with borderClosed', () {
      final sub = unit(UnitType.submarine, -8, 0, me);
      final s = world(units: [sub]);
      expect(TerritoryRules.isClosedAt(s, me, pos(-3, 0)), isTrue, reason: 'the land of a player at peace is closed');
      final plain = MovementRules.moveUnit(s, me, sub.id, pos(8, 0));
      expect(plain.error, ActionError.borderClosed);
      final covert = MovementRules.moveUnit(s, me, sub.id, pos(8, 0), covert: true);
      expect(covert.ok, isTrue, reason: covert.error?.name);
      expect(get(covert.state, sub).position, pos(8, 0));
      expect(DiplomacyRules.atWar(covert.state, me, owner), isFalse, reason: 'the move never declares war');
      expect(covert.state.diplomacy.status(me, owner), s.diplomacy.status(me, owner));
    });

    test('goes through the command: the executor passes the flag on, the codec writes it only when true and reads a missing one as false', () {
      const plain = MoveUnit(me, 'u1', Position(x: 3, y: 4));
      const covert = MoveUnit(me, 'u1', Position(x: 3, y: 4), covert: true);
      expect(CommandCodec.toJson(plain).containsKey('covert'), isFalse);
      expect(CommandCodec.toJson(covert)['covert'], isTrue);
      expect((CommandCodec.fromJson(CommandCodec.toJson(plain)) as MoveUnit).covert, isFalse);
      expect((CommandCodec.fromJson(CommandCodec.toJson(covert)) as MoveUnit).covert, isTrue);
      final sub = unit(UnitType.submarine, -8, 0, me);
      final s = world(units: [sub]);
      expect(executeCommand(s, MoveUnit(me, sub.id, pos(8, 0))).error, ActionError.borderClosed);
      expect(executeCommand(s, MoveUnit(me, sub.id, pos(8, 0), covert: true)).ok, isTrue);
    });

    test('the flag is ignored for a unit without a stealth: a warship with covert: true is refused like any other', () {
      final ship = unit(UnitType.warship, -8, 0, me);
      final s = world(units: [ship]);
      expect(MovementRules.moveUnit(s, me, ship.id, pos(8, 0), covert: true).error, ActionError.borderClosed);
    });

    test('a covert unit may pass beside a city but never stand on a tile with a building of the land owner', () {
      final sub = unit(UnitType.submarine, -8, 0, me);
      final s = world(units: [sub], extra: [Building.create(BuildingType.lighthouse, pos(4, 0), ownerID: owner)]);
      // A building on the water: its tile is closed to the covert move, so the move to it is refused as a border, and the route goes round it.
      expect(TerritoryRules.isClosedAt(s, me, pos(4, 1)), isTrue);
      expect(MovementRules.moveUnit(s, me, sub.id, pos(4, 0), covert: true).ok, isFalse, reason: 'the tile of a building of the owner: closed to the covert move');
      final route = PathFinder.path(s, sub, pos(8, 0), covert: true)!;
      expect(route, isNot(contains(pos(4, 0))));
      // Beside it is open: the tile next to the building is land of the owner without a building.
      expect(MovementRules.moveUnit(s, me, sub.id, pos(4, 1), covert: true).ok, isTrue);
    });

    test('at war the border is open: the covert flag changes nothing, and no incident is made', () {
      final sub = unit(UnitType.submarine, -8, 0, me);
      final s = world(units: [sub], war: true);
      final plain = MovementRules.moveUnit(s, me, sub.id, pos(8, 0));
      expect(plain.ok, isTrue);
      final covert = MovementRules.moveUnit(s, me, sub.id, pos(8, 0), covert: true);
      expect(covert.ok, isTrue);
      expect(covertIncidents(covert.state), isEmpty);
    });
  });

  group('the caches of the path finder keep the covert and the ordinary answers apart', () {
    test('alternating covert and ordinary queries of one owner give the unmemoized answers, with memoize on and off', () {
      final sub = unit(UnitType.submarine, -8, 0, me);
      final ship = unit(UnitType.warship, -8, 2, me);
      final s = world(units: [sub, ship]);
      final targets = [pos(8, 0), pos(0, 7), pos(-4, 3), pos(3, 0)];
      List<Object?> run(bool memoize) {
        PathFinder.memoize = memoize;
        PathFinder.clearMemo();
        final out = <Object?>[];
        for (var round = 0; round < 3; round++) {
          for (final t in targets) {
            for (final covert in [false, true, false, true]) {
              out.add(PathFinder.path(s, sub, t, covert: covert)?.map((p) => p.hashCode).toList());
              out.add((PathFinder.reachable(s, sub, 24, covert: covert).entries.toList()..sort((a, b) => a.key.x != b.key.x ? a.key.x.compareTo(b.key.x) : a.key.y.compareTo(b.key.y))).map((e) => '${e.key.x},${e.key.y}:${e.value}').join(';'));
              // A unit without a stealth: the flag changes nothing, the answer is the ordinary one.
              out.add(PathFinder.path(s, ship, t, covert: covert)?.length);
            }
          }
        }
        return out;
      }

      addTearDown(() {
        PathFinder.memoize = false;
        PathFinder.clearMemo();
      });
      final plain = run(false), memoized = run(true);
      expect(memoized, plain);
      // The covert answers differ from the ordinary ones where the closed land matters (so the test is not vacuous): the way round the
      // land of the owner is longer than the unit goes, the covert way beside the city is not.
      PathFinder.memoize = false;
      final ordinary = PathFinder.path(s, sub, pos(8, 0))!.length, covert = PathFinder.path(s, sub, pos(8, 0), covert: true)!.length;
      expect(covert, lessThan(24), reason: 'beside the city: within the actions of the unit');
      expect(ordinary, greaterThan(24), reason: 'round the land of the owner: farther than the unit goes');
      expect(PathFinder.path(s, ship, pos(8, 0), covert: true), PathFinder.path(s, ship, pos(8, 0)), reason: 'no stealth, no effect');
    });

    test('a covert context is not handed to an ordinary query: the reach of the same unit differs by the flag', () {
      final sub = unit(UnitType.submarine, -8, 0, me);
      final s = world(units: [sub]);
      PathFinder.memoize = true;
      addTearDown(() {
        PathFinder.memoize = false;
        PathFinder.clearMemo();
      });
      final ordinary = PathFinder.reachable(s, sub, 24);
      final covert = PathFinder.reachable(s, sub, 24, covert: true);
      final again = PathFinder.reachable(s, sub, 24);
      expect(covert.containsKey(pos(8, 0)), isTrue);
      expect(ordinary.containsKey(pos(8, 0)), isFalse);
      expect(again.length, ordinary.length);
      expect(covert.length, greaterThan(ordinary.length));
    });
  });

  group('the end of the round: an intruder is judged once (6.2.3 rule 3)', () {
    Unit intruder(GameState s) => s.units.firstWhere((u) => u.ownerID == me);

    test('undetected stays quiet: no incident, no expulsion, and it may stay as long as nobody finds it', () {
      final sub = unit(UnitType.submarine, -8, 0, me);
      var s = MovementRules.moveUnit(world(units: [sub]), me, sub.id, pos(3, 2), covert: true).state;
      expect(TerritoryRules.isClosedAt(s, me, pos(3, 2)), isTrue);
      for (var round = 0; round < 4; round++) {
        s = DiplomacyRules.endOfRound(s).copyWith(turn: s.turn + 1);
      }
      expect(intruder(s).position, pos(3, 2), reason: 'nobody found it: it stays where it is');
      expect(covertIncidents(s), isEmpty);
      expect(s.events.expulsions, isEmpty);
    });

    test('detected gives one incident and an expulsion: the destroyer of the land owner finds it from 4 tiles', () {
      final sub = unit(UnitType.submarine, -8, 0, me), destroyer = unit(UnitType.destroyer, 3, 6, owner);
      var s = MovementRules.moveUnit(world(units: [sub, destroyer]), me, sub.id, pos(3, 2), covert: true).state;
      final after = DiplomacyRules.endOfRound(s);
      expect(TerritoryRules.isClosedAt(after, me, intruder(after).position), isFalse, reason: 'moved to the nearest open water');
      expect(intruder(after).position, isNot(pos(3, 2)));
      expect(covertIncidents(after), hasLength(1));
      final i = covertIncidents(after).single;
      expect((i.actor, i.victim, i.turn), (me, owner, 5));
      expect(after.events.expulsions, hasLength(1));
      expect(after.events.expulsions.single.unitId, sub.id);
    });

    test('without deep diplomacy a detected intruder is only expelled', () {
      final sub = unit(UnitType.submarine, -8, 0, me), destroyer = unit(UnitType.destroyer, 3, 6, owner);
      final s = MovementRules.moveUnit(world(units: [sub, destroyer], deep: false), me, sub.id, pos(3, 2), covert: true).state;
      final after = DiplomacyRules.endOfRound(s);
      expect(intruder(after).position, isNot(pos(3, 2)));
      expect(covertIncidents(after), isEmpty);
    });

    test('a squadron costs one incident per directed pair and window of 3 rounds; the next window costs another', () {
      final subs = [for (var i = 0; i < 3; i++) unit(UnitType.submarine, -8, i, me)];
      final inside = [pos(1, 2), pos(2, 2), pos(2, 3)];
      final destroyer = unit(UnitType.destroyer, 2, 5, owner);
      var s = world(units: [...subs, destroyer]);
      for (var i = 0; i < subs.length; i++) {
        s = MovementRules.moveUnit(s, me, subs[i].id, inside[i], covert: true).state;
        expect(TerritoryRules.isClosedAt(s, me, inside[i]), isTrue);
      }
      final after = DiplomacyRules.endOfRound(s);
      expect(covertIncidents(after), hasLength(1), reason: 'three submarines found at once: one incident');
      expect(after.events.expulsions, hasLength(3), reason: 'every detected unit is expelled');
      // The same pair again inside the window of 3 rounds (5, 6 and 7) records nothing more, and from round 8 it does.
      expect(DiplomacyRules.recordCovertIntrusion(after.copyWith(turn: 6), me, owner).diplomacy.incidents, hasLength(after.diplomacy.incidents.length));
      expect(DiplomacyRules.recordCovertIntrusion(after.copyWith(turn: 7), me, owner).diplomacy.incidents, hasLength(after.diplomacy.incidents.length));
      expect(DiplomacyRules.covertRecent(after.copyWith(turn: 8), me, owner), isFalse);
      expect(DiplomacyRules.recordCovertIntrusion(after.copyWith(turn: 8), me, owner).diplomacy.incidents, hasLength(after.diplomacy.incidents.length + 1));
      // The window is directed: the other way round is another key, and a squadron of the other player is its own incident.
      expect(DiplomacyRules.covertRecent(after, owner, me), isFalse);
      expect(DiplomacyRules.recordCovertIntrusion(after, owner, me).diplomacy.incidents, hasLength(after.diplomacy.incidents.length + 1));
    });

    test('a pass-through is recorded at move time and never twice for one intrusion', () {
      final sub = unit(UnitType.submarine, -8, 0, me), destroyer = unit(UnitType.destroyer, 3, 6, owner);
      final s = MovementRules.moveUnit(world(units: [sub, destroyer]), me, sub.id, pos(8, 0), covert: true).state;
      expect(get(s, sub).position, pos(8, 0), reason: 'it ended outside the closed land');
      expect(covertIncidents(s), hasLength(1), reason: 'the destroyer found it on the way: recorded at move time');
      final after = DiplomacyRules.endOfRound(s);
      expect(covertIncidents(after), hasLength(1), reason: 'the round end sees it on open water and adds nothing');
      expect(after.events.expulsions, isEmpty);
    });

    test('a pass-through that nobody could find is not recorded (and one that passes the harbour is: it finds a submarine from 2 tiles)', () {
      final far = unit(UnitType.submarine, -8, -4, me);
      final s = MovementRules.moveUnit(world(units: [far]), me, far.id, pos(8, -4), covert: true).state;
      expect(get(s, far).position, pos(8, -4));
      expect(covertIncidents(s), isEmpty, reason: 'four tiles from the harbour, no detector in range of the tiles it crossed');
      final near = unit(UnitType.submarine, -8, 0, me);
      final seen = MovementRules.moveUnit(world(units: [near]), me, near.id, pos(8, 0), covert: true).state;
      expect(covertIncidents(seen), hasLength(1), reason: 'the harbour of the owner stands beside that way');
    });

    test('a unit that ends its move on closed land is not recorded at move time: it is judged at the end of the round', () {
      final sub = unit(UnitType.submarine, -8, 0, me), destroyer = unit(UnitType.destroyer, 3, 6, owner);
      final s = MovementRules.moveUnit(world(units: [sub, destroyer]), me, sub.id, pos(3, 2), covert: true).state;
      expect(covertIncidents(s), isEmpty);
      expect(covertIncidents(DiplomacyRules.endOfRound(s)), hasLength(1));
    });

    test('a peace treaty after a war turns the land closed under a stealth unit: it is an intruder from then on, judged the same way', () {
      final sub = unit(UnitType.submarine, 3, 2, me), destroyer = unit(UnitType.destroyer, 3, 6, owner);
      final warTime = world(units: [sub, destroyer], war: true);
      expect(TerritoryRules.isClosedAt(warTime, me, pos(3, 2)), isFalse, reason: 'at war the land is open');
      final peace = warTime.copyWith(diplomacy: warTime.diplomacy.withRelation(me, owner, const Relation(DiplomaticStatus.peace, since: 5)));
      final after = DiplomacyRules.endOfRound(peace);
      expect(covertIncidents(after), hasLength(1));
      expect(get(after, sub).position, isNot(pos(3, 2)));
      // Undetected, it stays.
      final quiet = DiplomacyRules.endOfRound(peace.copyWith(units: [sub]));
      expect(get(quiet, sub).position, pos(3, 2));
      expect(covertIncidents(quiet), isEmpty);
    });

    test('an ordinary unit on closed land is moved out as before (TerritoryExpulsion.settle), a stealth unit is not touched by it', () {
      final ship = unit(UnitType.warship, 3, 2, me), sub = unit(UnitType.submarine, 3, 3, me);
      final s = world(units: [ship, sub]);
      final (after, report) = TerritoryExpulsion.settle(s);
      expect(report.map((e) => e.unitId), [ship.id], reason: 'the stealth unit is left to CovertRules.settle');
      expect(get(after, sub).position, pos(3, 3));
      expect(get(after, ship).position, isNot(pos(3, 2)));
    });

    test('a stealth unit whose right of passage ran out this round is moved out like any ship, as an overstay', () {
      final sub = unit(UnitType.submarine, 3, 2, me);
      final s = world(units: [sub]);
      final (after, report) = TerritoryExpulsion.settle(s, passageEnded: {Diplomacy.key(me, owner)});
      expect(report.map((e) => e.unitId), [sub.id]);
      expect(get(after, sub).position, isNot(pos(3, 2)));
      // CovertRules leaves that unit to it.
      final (kept, incidents, moved) = CovertRules.settle(s, {Diplomacy.key(me, owner)});
      expect(identical(kept, s), isTrue);
      expect(incidents, isEmpty);
      expect(moved, isEmpty);
    });

    test('an intruder can always walk out: a covert move from closed land over the open tiles between the buildings succeeds', () {
      final sub = unit(UnitType.submarine, 2, 1, me);
      final s = world(units: [sub]);
      // An ordinary move from closed land finds every neighbour closed.
      expect(MovementRules.moveUnit(s, me, sub.id, pos(12, 2)).ok, isFalse);
      expect(MovementRules.moveUnit(s, me, sub.id, pos(12, 2), covert: true).ok, isTrue);
    });

    test('the incident weighs -8 for 20 rounds and has no reputation weight', () {
      expect(IncidentKind.covertIntrusion.weight, -8);
      expect(IncidentKind.covertIntrusion.rounds, 20);
      expect(IncidentKind.covertIntrusion.repWeight, 0);
      expect(IncidentKind.covertWindow, 3);
    });
  });

  group('StealthRules.seenOnPath and detectedAt: a pure question about the real state (6.2.3 rule 4)', () {
    test('a tile of the path on closed land within the detection range of the land owner\'s side is seen; a path that never touches closed land is not', () {
      final sub = unit(UnitType.submarine, -8, 0, me);
      final destroyer = unit(UnitType.destroyer, 3, 6, owner);
      final s = world(units: [sub, destroyer]);
      expect(StealthRules.seenOnPath(s, sub, [pos(-2, 0), pos(-1, 2), pos(3, 2), pos(6, 2)]), isTrue, reason: '(3, 2) is closed land 4 tiles from the destroyer');
      expect(StealthRules.seenOnPath(s, sub, [pos(-2, 0), pos(-3, 0)]), isFalse, reason: 'closed land, but nobody of the owner within range of it');
      expect(StealthRules.seenOnPath(s, sub, [pos(8, 0), pos(9, 0)]), isFalse, reason: 'open water: not closed land');
      expect(StealthRules.seenOnPath(s, unit(UnitType.warship, -8, 0, me), [pos(2, 2)]), isFalse, reason: 'no stealth: nothing to find');
    });

    test('detectedAt: a unit of the side next to the place finds it, a destroyer from 4 tiles, the harbour from 2, never the owner\'s own units', () {
      final stealth = UnitSpecs.of(UnitType.submarine).stealth!;
      final s = world(units: [unit(UnitType.destroyer, 3, 6, owner), unit(UnitType.settler, 9, 9, owner)]);
      final side = Vision.sideOf(s, owner);
      expect(StealthRules.detectedAt(s, side, pos(3, 2), stealth), isTrue);
      expect(StealthRules.detectedAt(s, side, pos(3, 1), stealth), isFalse);
      expect(StealthRules.detectedAt(s, side, pos(9, 10), stealth), isTrue, reason: 'next to the settler');
      expect(StealthRules.detectedAt(s, side, pos(1, 2), stealth), isTrue, reason: 'two tiles from the harbour at (1, 0)');
      expect(StealthRules.detectedAt(s, side, pos(9, 10), stealth, owner: owner), isFalse, reason: 'the units of the stealth unit\'s own owner never find it');
    });
  });

  group('a recorded game with a covert crossing replays to its checksum', () {
    test('the command goes through the recorder and the codec: the recorded line, run again on the start, gives the same state', () {
      final sub = unit(UnitType.submarine, -8, 0, me), destroyer = unit(UnitType.destroyer, 3, 6, owner);
      final start = world(units: [sub, destroyer]);
      final recorder = GameRecorder.start(start);
      addTearDown(() => GameRecorder.active = null);
      final cmd = MoveUnit(me, sub.id, pos(8, 0), covert: true);
      final r = executeCommand(start, cmd); // an executed command reports itself to the running recording
      expect(r.ok, isTrue);
      expect(covertIncidents(r.state), hasLength(1));
      final line = recorder.lines.where((l) => l.contains('"e":"cmd"')).single;
      expect(line, contains('"covert":true'));
      // The command as the replay decodes it from the text gives the same state, bit for bit.
      final decoded = CommandCodec.fromJson((jsonDecode(line) as Map<String, dynamic>)['c'] as Map<String, dynamic>);
      expect((decoded as MoveUnit).covert, isTrue);
      final again = executeCommand(start, decoded);
      expect(GameRecorder.checksum(again.state), GameRecorder.checksum(r.state));
      expect(GameRecorder.checksum(r.state), GameRecorder.checksumOfText(r.state));
      // A move without the flag is another command and another state.
      final plain = executeCommand(start, MoveUnit(me, sub.id, pos(8, 0)));
      expect(plain.ok, isFalse);
    });
  });
}

/// The refusal that a covert move to a tile with a building of the land owner gets.
abstract final class ApprovedErrors {
  static const borderClosed = ActionError.borderClosed;
}
