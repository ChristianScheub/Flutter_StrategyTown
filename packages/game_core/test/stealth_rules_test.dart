import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The detection rules of the arsenal concept (6.2.2, stage 2, PR 2.1): range minus signature with a minimum of 1, adjacency, the sharing of
/// a side, the technology bonus, the building detectors, the exposure window, the fast path and the one-slot-per-side cache of 11.4 (2).
/// The filtered perception (`Perception.of`, the tracker) is PR 2.2 and has its own tests.
const me = 'me', foe = 'foe', friend = 'friend';

Position pos(int x, int y) => Position(x: x, y: y);

Unit make(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

/// A state of three players: [me] and [friend] allied (when [allied]), [foe] at peace with both, with the given units, buildings and research.
GameState world({
  List<Unit> units = const [],
  List<Building> buildings = const [],
  Map<String, Set<String>> done = const {},
  bool allied = false,
  int turn = 5,
}) {
  var s = GameState.empty().copyWith(
    turn: turn,
    units: units,
    buildings: buildings,
    research: {for (final e in done.entries) e.key: PlayerResearch(completed: e.value)},
  );
  if (allied) s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, friend, const Relation(DiplomaticStatus.alliance, since: 0)));
  return s;
}

Set<String> sideOf(GameState s, String p) => Vision.sideOf(s, p);

void main() {
  group('the detection range: base range plus technology bonus minus signature, at least 1', () {
    test('the worked ranges of 6.3 without technology: a destroyer (6) finds a signature 2 submarine from 4 tiles, one of signature 4 from 2', () {
      expect(StealthRules.rangeOf(6, 0, 2), 4);
      expect(StealthRules.rangeOf(6, 0, 4), 2);
      expect(StealthRules.rangeOf(4, 0, 2), 2, reason: 'a harbour');
      expect(StealthRules.rangeOf(4, 0, 4), 1, reason: 'never below 1: next to it');
      expect(StealthRules.rangeOf(1, 0, 4), 1);
      expect(StealthRules.rangeOf(6, 2, 2), 6, reason: 'sonar adds 2 to the base range');
    });

    test('a destroyer finds the submarine from 4 tiles and not from 5; a unit next to it finds it whatever it is', () {
      final sub = make(UnitType.submarine, 0, 0, foe);
      Set<String> concealed(Unit hunter) => StealthRules.concealedFrom(world(units: [sub, hunter]), sideOf(world(), me));
      expect(concealed(make(UnitType.destroyer, 4, 0, me)), isEmpty, reason: '4 tiles: found');
      expect(concealed(make(UnitType.destroyer, 5, 0, me)), {sub.id}, reason: '5 tiles: concealed');
      expect(concealed(make(UnitType.destroyer, 3, 1, me)), isEmpty, reason: 'Manhattan distance 4');
      expect(concealed(make(UnitType.destroyer, 3, 2, me)), {sub.id}, reason: 'Manhattan distance 5');
      // A settler has no detection range, but a unit next to the submarine always finds it.
      expect(concealed(make(UnitType.settler, 1, 0, me)), isEmpty);
      expect(concealed(make(UnitType.settler, 2, 0, me)), {sub.id});
      expect(concealed(make(UnitType.fishingBoat, 0, 1, me)), isEmpty);
    });

    test('a unit of the same medium only: a detector of another medium finds nothing beyond adjacency', () {
      // `Detectors` lists the airfield for lowObservable only: it does not see a submarine two tiles away.
      final sub = make(UnitType.submarine, 0, 0, foe);
      final s = world(units: [sub], buildings: [Building.create(BuildingType.airfield, pos(2, 0), ownerID: me)]);
      expect(StealthRules.concealedFrom(s, sideOf(s, me)), {sub.id});
    });

    test('the ASW helicopter (4) and the patrol bomber (6) detect submerged units on patrol only; an ordinary warship does not', () {
      final sub = make(UnitType.submarine, 0, 0, foe);
      bool found(UnitType hunter, int d, {bool patrol = true}) {
        final plane = make(hunter, d, 0, me);
        var s = world(units: [sub, plane]);
        if (patrol && AirBases.isBased(plane)) s = s.copyWith(patrols: [Patrol(unitId: plane.id, ownerId: me, centre: plane.position)]);
        return StealthRules.concealedFrom(s, sideOf(world(), me)).isEmpty;
      }

      expect(found(UnitType.aswHelicopter, 2), isTrue, reason: '4 - 2');
      expect(found(UnitType.aswHelicopter, 3), isFalse);
      expect(found(UnitType.patrolBomber, 4), isTrue, reason: '6 - 2');
      expect(found(UnitType.patrolBomber, 5), isFalse);
      expect(found(UnitType.patrolBomber, 2, patrol: false), isFalse, reason: 'a parked aircraft has no detection of its own');
      expect(found(UnitType.patrolBomber, 1, patrol: false), isTrue, reason: 'next to it');
      expect(found(UnitType.warship, 2), isFalse);
      expect(found(UnitType.warship, 1), isTrue, reason: 'next to it');
    });
  });

  group('the sources of detection', () {
    test('the technologies of the detector\'s owner add to every detector of the medium: sonar gives the destroyer 6 + 2 - 2 = 6 tiles', () {
      final sub = make(UnitType.submarine, 0, 0, foe), destroyer = make(UnitType.destroyer, 6, 0, me);
      expect(StealthRules.concealedFrom(world(units: [sub, destroyer]), {me}), {sub.id});
      final withSonar = world(units: [sub, destroyer], done: {me: {'sonar'}});
      expect(StealthRules.bonusOf(withSonar, me, StealthMedium.submerged), 2);
      expect(StealthRules.bonusOf(withSonar, me, StealthMedium.lowObservable), 0);
      expect(StealthRules.bonusOf(withSonar, foe, StealthMedium.submerged), 0, reason: 'the bonus is the detector owner\'s, not the target\'s');
      expect(StealthRules.concealedFrom(withSonar, {me}), isEmpty);
      // The stealth unit's own technology does nothing for it; the detector's bonus applies to the harbour too (4 + 2 - 2 = 4).
      final harbour = world(units: [sub], buildings: [Building.create(BuildingType.harbour, pos(4, 0), ownerID: me)], done: {me: {'sonar'}});
      expect(StealthRules.concealedFrom(harbour, {me}), isEmpty);
      final harbourWithout = world(units: [sub], buildings: [Building.create(BuildingType.harbour, pos(4, 0), ownerID: me)]);
      expect(StealthRules.concealedFrom(harbourWithout, {me}), {sub.id});
    });

    test('a harbour finds a signature 2 submarine from 2 tiles, a lighthouse from 3; the buildings of another player do not count', () {
      final sub = make(UnitType.submarine, 0, 0, foe);
      GameState with_(BuildingType t, int d, String owner) => world(units: [sub], buildings: [Building.create(t, pos(d, 0), ownerID: owner)]);
      expect(StealthRules.concealedFrom(with_(BuildingType.harbour, 2, me), {me}), isEmpty);
      expect(StealthRules.concealedFrom(with_(BuildingType.harbour, 3, me), {me}), {sub.id});
      expect(StealthRules.concealedFrom(with_(BuildingType.lighthouse, 3, me), {me}), isEmpty);
      expect(StealthRules.concealedFrom(with_(BuildingType.lighthouse, 4, me), {me}), {sub.id});
      expect(StealthRules.concealedFrom(with_(BuildingType.harbour, 2, 'other'), {me}), {sub.id});
      expect(Detectors.baseRange(BuildingType.harbour, StealthMedium.submerged), 4);
      expect(Detectors.baseRange(BuildingType.harbour, StealthMedium.lowObservable), 0);
      expect(Detectors.baseRange(BuildingType.farm, StealthMedium.submerged), 0);
    });

    test('detection is shared by the side: an ally\'s destroyer finds it for both, a player at peace does not', () {
      final sub = make(UnitType.submarine, 0, 0, foe), destroyer = make(UnitType.destroyer, 3, 0, friend);
      final allied = world(units: [sub, destroyer], allied: true);
      expect(sideOf(allied, me), {me, friend});
      expect(StealthRules.concealedFrom(allied, sideOf(allied, me)), isEmpty);
      expect(StealthRules.concealedFrom(allied, sideOf(allied, friend)), isEmpty);
      final apart = world(units: [sub, destroyer]);
      expect(StealthRules.concealedFrom(apart, sideOf(apart, me)), {sub.id});
      expect(StealthRules.concealedFrom(apart, sideOf(apart, friend)), isEmpty);
    });

    test('a stealth unit of the side is never concealed from it, and an ordinary unit never is', () {
      final mine = make(UnitType.submarine, 0, 0, me), foreign = make(UnitType.warship, 9, 9, foe);
      final s = world(units: [mine, foreign]);
      expect(StealthRules.concealedFrom(s, {me}), isEmpty);
      expect(StealthRules.isConcealed(s, mine, {me}), isFalse);
      expect(StealthRules.isConcealed(s, foreign, {me}), isFalse);
      expect(StealthRules.isConcealed(s, mine, {foe}), isTrue, reason: 'concealed from the other player');
    });
  });

  group('exposure: a strike, a mine or a bump shows the unit for two rounds', () {
    test('an exposed unit is not concealed; the exposure ends with the round', () {
      final sub = make(UnitType.submarine, 0, 0, foe);
      final far = make(UnitType.destroyer, 9, 0, me);
      var s = world(units: [sub, far], turn: 5);
      expect(StealthRules.concealedFrom(s, {me}), {sub.id});
      expect(StealthRules.isExposed(s, sub), isFalse);
      s = StealthRules.expose(s, [sub.id]);
      final exposed = s.units.firstWhere((u) => u.id == sub.id);
      expect(exposed.combatCapability!.exposedRound, 5 + StealthRules.exposeRounds);
      expect(StealthRules.isExposed(s, exposed), isTrue);
      expect(StealthRules.concealedFrom(s, {me}), isEmpty, reason: 'every player sees it while it is exposed');
      // Round 6 is the second round of the exposure, round 7 the first without it.
      expect(StealthRules.concealedFrom(s.copyWith(turn: 6), {me}), isEmpty);
      expect(StealthRules.concealedFrom(s.copyWith(turn: 7), {me}), {sub.id});
    });

    test('an unarmed unit has no capability and cannot be exposed; an ordinary unit is left alone; exposing again changes nothing new', () {
      final warship = make(UnitType.warship, 0, 0, foe), sub = make(UnitType.submarine, 3, 3, foe);
      final s = world(units: [warship, sub]);
      expect(identical(StealthRules.expose(s, [warship.id]), s), isTrue, reason: 'no stealth, no exposure');
      expect(identical(StealthRules.expose(s, ['nobody']), s), isTrue);
      final once = StealthRules.expose(s, [sub.id]);
      expect(identical(StealthRules.expose(once, [sub.id]), once), isTrue, reason: 'already exposed for as long');
      expect(once.units.firstWhere((u) => u.id == warship.id).combatCapability!.exposedRound, 0);
    });

    test('the stealth strike factor is 1.25 for an un-exposed stealth unit and 1 for every other attacker', () {
      final sub = make(UnitType.submarine, 0, 0, foe), warship = make(UnitType.warship, 1, 0, foe);
      final s = world(units: [sub, warship]);
      expect(StealthRules.strikeFactor(s, sub), 1.25);
      expect(StealthRules.strikeFactor(s, warship), 1.0);
      final exposed = StealthRules.expose(s, [sub.id]);
      expect(StealthRules.strikeFactor(exposed, exposed.units.first), 1.0);
      expect(StealthRules.strikeFactor(exposed.copyWith(turn: 7), exposed.units.first), 1.25, reason: 'two rounds later');
    });

    test('exposedRound is saved only when above 0, read back with a default of 0 and hashed by the checksum like the text of the save', () {
      final sub = make(UnitType.submarine, 0, 0, foe);
      final plain = world(units: [sub]);
      expect(sub.toJson().containsKey('exposedRound'), isFalse, reason: 'a game without exposure serialises as before');
      final exposed = StealthRules.expose(plain, [sub.id]);
      final unit = exposed.units.single;
      expect(unit.toJson()['exposedRound'], 7);
      expect(UnitFactory.fromJson(unit.toJson()).combatCapability!.exposedRound, 7);
      expect(UnitFactory.fromJson(sub.toJson()).combatCapability!.exposedRound, 0);
      expect(GameRecorder.checksum(exposed), GameRecorder.checksumOfText(exposed));
      expect(GameRecorder.checksum(plain), GameRecorder.checksumOfText(plain));
      expect(GameRecorder.checksum(exposed), isNot(GameRecorder.checksum(plain)));
      // Two units that differ only in exposedRound are not equal (the lists compare units by their props).
      expect(unit, isNot(sub));
    });
  });

  group('the fast path and the cache of the concealed set', () {
    setUp(() {
      Perception.measure = true;
      Perception.perceptionScans = Perception.concealTiles = 0;
    });
    tearDown(() => Perception.measure = false);

    test('with no stealth unit on the map nothing is scanned and the answer is the same empty set', () {
      final s = world(units: [make(UnitType.warship, 0, 0, foe), make(UnitType.destroyer, 1, 1, me)]);
      expect(StealthRules.anyStealth(s.units), isFalse);
      final a = StealthRules.concealedFrom(s, {me}), b = StealthRules.concealedFrom(s, {foe});
      expect(identical(a, b), isTrue);
      expect(a, isEmpty);
      expect(Perception.perceptionScans, 0);
      expect(Perception.concealTiles, 0);
    });

    test('one scan of a state serves every side: a second viewer asks for nothing, and each side keeps its own set', () {
      final sub = make(UnitType.submarine, 0, 0, foe), destroyer = make(UnitType.destroyer, 9, 0, me);
      final s = world(units: [sub, destroyer]);
      final first = StealthRules.concealedFrom(s, {me});
      expect(Perception.perceptionScans, 1);
      expect(identical(StealthRules.concealedFrom(s, {me}), first), isTrue);
      expect(Perception.perceptionScans, 1, reason: 'a second ask for the same side and state is a hit');
      // Another viewer: derived from the same scan (it covers every player), so no new scan.
      final other = StealthRules.concealedFrom(s, {foe});
      expect(other, isEmpty, reason: 'its own submarine is never concealed from it');
      expect(Perception.perceptionScans, 1);
      // Two viewers alternating on one state: no scan on the second pass, the same sets (identities) for each.
      final again = [StealthRules.concealedFrom(s, {me}), StealthRules.concealedFrom(s, {foe}), StealthRules.concealedFrom(s, {me})];
      expect(Perception.perceptionScans, 1);
      expect(identical(again.first, first), isTrue);
      expect(identical(again.last, first), isTrue);
    });

    test('two states asked in turns (the real one and the one an agent sees) keep a scan each', () {
      final sub = make(UnitType.submarine, 0, 0, foe), destroyer = make(UnitType.destroyer, 9, 0, me);
      final mine = make(UnitType.submarine, 20, 20, me);
      final real = world(units: [sub, destroyer, mine]);
      final seen = real.copyWith(units: [destroyer, mine]); // what the viewer sees: the foreign submarine is not in the list
      for (var pass = 0; pass < 3; pass++) {
        StealthRules.concealedFrom(real, {me});
        StealthRules.concealedFrom(seen, {me});
      }
      expect(Perception.perceptionScans, 2, reason: 'one for each state, not one for every ask');
    });

    test('a new unit list, a new round or a new research map is a new scan; a side in another order is the same set', () {
      final sub = make(UnitType.submarine, 0, 0, foe), destroyer = make(UnitType.destroyer, 9, 0, me);
      final s = world(units: [sub, destroyer]);
      StealthRules.concealedFrom(s, {me});
      expect(Perception.perceptionScans, 1);
      StealthRules.concealedFrom(s.copyWith(units: [...s.units]), {me});
      expect(Perception.perceptionScans, 2, reason: 'a new list: the units may have moved');
      StealthRules.concealedFrom(s.copyWith(turn: s.turn + 1), {me});
      expect(Perception.perceptionScans, 3, reason: 'an exposure ends with the round');
      StealthRules.concealedFrom(s.copyWith(research: {me: const PlayerResearch(completed: {'sonar'})}), {me});
      expect(Perception.perceptionScans, 4, reason: 'a detection bonus may have arrived');
      final both = StealthRules.concealedFrom(s, {me, friend});
      expect(identical(StealthRules.concealedFrom(s, {friend, me}), both), isTrue);
      expect(Perception.perceptionScans, 4, reason: 'the first state is still kept: a side is derived from its scan, in either order');
    });

    test('a scan looks at most S x (2r^2 + 2r + 1) tiles: the diamond of the largest detection range of the medium', () {
      final s = world(units: [make(UnitType.submarine, 0, 0, foe), make(UnitType.submarine, 20, 0, foe), make(UnitType.destroyer, 99, 99, me)]);
      StealthRules.concealedFrom(s, {me});
      // r = the largest base range of the medium (6, the destroyer and the patrol bomber) less the signature 2 = 4: 41 tiles for each unit.
      final r = StealthRules.rangeOf(StealthRules.maxBase(StealthMedium.submerged), 0, 2);
      expect(r, 4);
      expect(Perception.concealTiles, lessThanOrEqualTo(2 * (2 * r * r + 2 * r + 1)));
      expect(Perception.perceptionScans, 1);
    });

    test('a unit list that has no stealth unit is scanned once and remembered', () {
      final s = world(units: [make(UnitType.warship, 0, 0, foe)]);
      expect(StealthRules.anyStealth(s.units), isFalse);
      expect(StealthRules.anyStealth(s.units), isFalse);
      final with_ = s.copyWith(units: [...s.units, make(UnitType.submarine, 5, 5, foe)]);
      expect(StealthRules.anyStealth(with_.units), isTrue);
    });
  });

  group('the other readers of the real state (6.2.2 rule 8)', () {
    GameState fogWorld(List<Unit> units, {List<Building> buildings = const []}) =>
        GameState.empty().withEveryoneAtWar().copyWith(
          fogOfWar: true,
          turn: 5,
          units: units,
          buildings: buildings,
          playerManager: PlayerManager.withDefaultPlayersAndAI(),
        );

    test('a rival with only a concealed submarine in sight is not a visible rival; exposed, found or with a building in sight it is', () {
      const viewer = 'player', rival = 'ai_player';
      final mine = make(UnitType.warship, 0, 0, viewer), hidden = make(UnitType.submarine, 8, 0, rival);
      final s = fogWorld([mine, hidden]);
      expect(EraRules.visibleRivals(s, viewer), isNot(contains(rival)), reason: 'it is in sight and concealed: no catch-up, no era comparison');
      expect(EraRules.visibleRivals(StealthRules.expose(s, [hidden.id]), viewer), contains(rival));
      final found = fogWorld([make(UnitType.destroyer, 5, 0, viewer), hidden]);
      expect(EraRules.visibleRivals(found, viewer), contains(rival));
      final withBuilding = fogWorld([mine, hidden], buildings: [Building.create(BuildingType.farm, pos(6, 0), ownerID: rival)]);
      expect(EraRules.visibleRivals(withBuilding, viewer), contains(rival), reason: 'seen through its buildings in sight, as today');
      // Without fog of war every rival is visible, as today.
      expect(EraRules.visibleRivals(s.copyWith(fogOfWar: false), viewer), contains(rival));
    });
  });

  group('the units of stage 2', () {
    test('every stealth type is a unit of the unit table with a signature of 1 to 4, and the detectors have a range', () {
      for (final t in UnitType.values) {
        final spec = UnitSpecs.of(t);
        if (spec.stealth != null) expect(spec.stealth!.signature, inInclusiveRange(1, 4), reason: t.name);
        for (final e in spec.detects.entries) {
          expect(e.value, greaterThan(0), reason: '${t.name} ${e.key.name}');
        }
      }
      expect(UnitSpecs.of(UnitType.submarine).stealth!.medium, StealthMedium.submerged);
      expect(UnitSpecs.of(UnitType.destroyer).stealth, isNull);
    });
  });
}
