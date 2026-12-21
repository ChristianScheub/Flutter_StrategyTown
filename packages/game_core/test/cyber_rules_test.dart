import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The derived drag of a hack, the tick pattern and the carry-through of `hackedUntil` (arsenal concept 6.2.5, stage 4): what
/// `CyberRules` and `ResearchRules.advance` do with the one stored value. The technologies are made here (`resistant`, `plain`), so the
/// tests hold whatever era VI holds; the real `cryptography` and `firewalls` are checked in `hack_command_test`.

Technology tech(String id, {int resistance = 0}) =>
    Technology(id: id, name: id, description: '', turns: 4, hackResistance: resistance);

/// A tree with a resistance of 500 ('crypto'), 250 ('wall'), 900 ('big') and none ('plain').
final tree = TechTree([tech('plain'), tech('crypto', resistance: 500), tech('wall', resistance: 250), tech('big', resistance: 900)]);

Position pos(int x, int y) => Position(x: x, y: y);

/// 'victim' with a library and [universities] universities that research a long technology each, hacked until [hackedUntil].
GameState world({
  int universities = 3,
  int hackedUntil = 0,
  String hackedBy = '',
  Set<String> known = const {},
  bool library = true,
  int turn = 1,
  int turnsLeft = 100,
}) {
  final unis = [for (var i = 0; i < universities; i++) Building.create(BuildingType.university, pos(2 + i, 0), ownerID: 'victim')];
  return GameState.empty().copyWith(
    turn: turn,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'victim',
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'victim'),
      if (library) Building.create(BuildingType.library, pos(1, 0), ownerID: 'victim'),
      ...unis,
    ],
    research: {
      'victim': PlayerResearch(
        completed: known,
        active: {for (final u in unis) u.id: ActiveResearch('long_${u.id}', turnsLeft)},
        hackedUntil: hackedUntil,
        hackedBy: hackedBy,
      ),
    },
  );
}

/// The ticks every university of 'victim' applies over the ten rounds from [from] on (the `turnsLeft` decrements of `advance`).
List<int> windowTicks(GameState start, int from, {int rounds = 10}) {
  var s = start.copyWith(turn: from);
  final before = {for (final e in s.researchOf('victim').active.entries) e.key: e.value.turnsLeft};
  for (var i = 0; i < rounds; i++) {
    s = ResearchRules.advance(s.copyWith(turn: from + i), tree: tree);
  }
  final after = s.researchOf('victim').active;
  return [for (final e in before.entries) e.value - after[e.key]!.turnsLeft];
}

void main() {
  setUp(() => GameRng.seed(1));

  group('skipsTick: the integer pattern', () {
    int skipped(int drag, {int from = 1, int rounds = 100}) =>
        [for (var r = from; r < from + rounds; r++) if (CyberRules.skipsTick(r, drag)) r].length;

    test('at a drag of 300 it skips 30 of 100 rounds, wherever the hundred start', () {
      for (final from in [1, 2, 7, 50, 333, 1000]) {
        expect(skipped(300, from: from), inInclusiveRange(29, 31), reason: 'from round $from');
      }
      expect(skipped(300), 30);
    });

    test('any ten rounds in a row skip three at 300, and one or two at 150: the skips are spread evenly', () {
      for (var from = 1; from < 120; from++) {
        expect(skipped(300, from: from, rounds: 10), 3, reason: 'from round $from');
        expect(skipped(150, from: from, rounds: 10), inInclusiveRange(1, 2), reason: 'from round $from');
        expect(skipped(75, from: from, rounds: 10), inInclusiveRange(0, 1), reason: 'from round $from');
      }
      // Never two skips in a row at 300 (a third of the ticks, one at a time).
      for (var r = 1; r < 300; r++) {
        expect(CyberRules.skipsTick(r, 300) && CyberRules.skipsTick(r + 1, 300), isFalse, reason: 'round $r');
      }
    });

    test('no drag skips nothing, and it uses no random number', () {
      expect(skipped(0), 0);
      final before = GameRng.idCalls;
      for (var r = 1; r < 50; r++) {
        CyberRules.skipsTick(r, 300);
      }
      expect(GameRng.idCalls, before);
      // The same answer asked twice.
      expect([for (var r = 1; r < 40; r++) CyberRules.skipsTick(r, 300)], [for (var r = 1; r < 40; r++) CyberRules.skipsTick(r, 300)]);
    });
  });

  group('dragOf: derived from hackedUntil and the resistance', () {
    test('zero for a player that was never hacked, and once the hack is over (the round of hackedUntil is the first free one)', () {
      expect(CyberRules.dragOf(world(), 'victim', tree: tree), 0);
      final hacked = world(hackedUntil: 20);
      expect(CyberRules.dragOf(hacked.copyWith(turn: 10), 'victim', tree: tree), 300);
      expect(CyberRules.dragOf(hacked.copyWith(turn: 19), 'victim', tree: tree), 300);
      expect(CyberRules.dragOf(hacked.copyWith(turn: 20), 'victim', tree: tree), 0);
      expect(CyberRules.dragOf(hacked.copyWith(turn: 99), 'victim', tree: tree), 0);
      expect(CyberRules.dragOf(hacked, 'nobody', tree: tree), 0, reason: 'a player with no research record is not hacked');
    });

    test('a technology of 500 halves the drag, a second of 250 takes it to 75, and the drag is never above 300', () {
      GameState hackedWith(Set<String> known) => world(hackedUntil: 50, known: known, turn: 10);
      expect(CyberRules.dragOf(hackedWith({}), 'victim', tree: tree), 300);
      expect(CyberRules.dragOf(hackedWith({'plain'}), 'victim', tree: tree), 300);
      expect(CyberRules.dragOf(hackedWith({'crypto'}), 'victim', tree: tree), 150, reason: 'cryptography halves the drag');
      expect(CyberRules.dragOf(hackedWith({'crypto', 'wall'}), 'victim', tree: tree), 75, reason: 'firewalls come on top');
      expect(CyberRules.dragOf(hackedWith({'wall'}), 'victim', tree: tree), 225);
      expect(CyberRules.dragOf(hackedWith({'crypto', 'wall', 'big'}), 'victim', tree: tree), 0, reason: 'the sum stops at 1000');
      expect(CyberRules.resistanceOf(hackedWith({'crypto', 'wall', 'big'}).researchOf('victim'), tree: tree), 1000);
      expect(CyberRules.resistanceOf(hackedWith({'unknown_id'}).researchOf('victim'), tree: tree), 0);
    });

    test('over every resistance from 0 to 1000 the drag is at most 300, it never rises, and it is 300 at no resistance', () {
      final every = TechTree([for (var r = 0; r <= 1000; r++) tech('r$r', resistance: r)]);
      var last = 1 << 30;
      for (var r = 0; r <= 1000; r++) {
        final research = PlayerResearch(completed: {'r$r'}, hackedUntil: 9);
        final drag = CyberRules.dragFor(research, 1, tree: every);
        expect(drag, lessThanOrEqualTo(CyberRules.baseDragPermille), reason: 'resistance $r');
        expect(drag, greaterThanOrEqualTo(0), reason: 'resistance $r');
        expect(drag, lessThanOrEqualTo(last), reason: 'resistance $r');
        last = drag;
      }
      expect(CyberRules.dragFor(const PlayerResearch(hackedUntil: 9), 1, tree: every), 300);
      expect(CyberRules.baseDragPermille, 300);
    });
  });

  group('the ticks of a hack window', () {
    test('a hacked player applies 70 % of the unhacked ticks over ten rounds, in every university and from any round', () {
      for (final from in [1, 2, 3, 10, 37, 100]) {
        final free = windowTicks(world(universities: 3), from);
        expect(free, [10, 10, 10], reason: 'unhacked, from round $from');
        final hacked = windowTicks(world(universities: 3, hackedUntil: from + 10), from);
        expect(hacked, [7, 7, 7], reason: 'drag 300 over ten rounds skips exactly three, from round $from');
      }
    });

    test('with a technology of 500 the window gives 85 % within one tick: eight or nine of ten', () {
      for (final from in [1, 2, 3, 10, 37, 100]) {
        final ticks = windowTicks(world(known: {'crypto'}, hackedUntil: from + 10), from);
        for (final t in ticks) {
          expect(t, inInclusiveRange(8, 9), reason: 'from round $from');
        }
      }
    });

    test('with both technologies the drag is 75 and the window gives 9 or 10 of ten', () {
      final ticks = windowTicks(world(known: {'crypto', 'wall'}, hackedUntil: 11), 1);
      for (final t in ticks) {
        expect(t, inInclusiveRange(9, 10));
      }
    });

    test('a hack that is over takes nothing: the research of a player that is not hacked runs at one tick a round', () {
      expect(windowTicks(world(hackedUntil: 5), 5), [10, 10, 10], reason: 'the hack ended at round 5');
      expect(windowTicks(world(hackedUntil: 1), 50), [10, 10, 10]);
      // The ticks of a player that was never hacked equal those of one whose hack is over.
      final a = ResearchRules.advance(world(turn: 40), tree: tree);
      final b = ResearchRules.advance(world(turn: 40, hackedUntil: 12), tree: tree);
      expect(a.researchOf('victim').active.values.map((r) => r.turnsLeft), b.researchOf('victim').active.values.map((r) => r.turnsLeft));
    });

    test('only the ticks that fall inside the window are lost: the rounds after it run at full speed', () {
      final from = 4;
      final s = world(hackedUntil: from + 10, universities: 1);
      expect(windowTicks(s, from, rounds: 20), [20 - 3], reason: 'three skips in the ten rounds of the hack, none in the ten after it');
    });

    test('a research that a skipped tick delays finishes later, never earlier', () {
      // One round left: the tick at a skipped round does not finish it; the next free round does.
      var s = world(universities: 1, hackedUntil: 100, turnsLeft: 1);
      final skipRound = [for (var r = 1; r < 10; r++) if (CyberRules.skipsTick(r, 300)) r].first;
      s = ResearchRules.advance(s.copyWith(turn: skipRound), tree: tree);
      expect(s.researchOf('victim').active, hasLength(1), reason: 'the tick of round $skipRound is skipped');
      s = ResearchRules.advance(s.copyWith(turn: skipRound + 1), tree: tree);
      expect(s.researchOf('victim').active, isEmpty);
      expect(s.researchOf('victim').completed, contains('long_${s.buildings.firstWhere((b) => b.type == BuildingType.university).id}'));
    });

    test('a university without research loses nothing, and the ticks of mastery are not skipped', () {
      final s = world(universities: 1, hackedUntil: 100);
      final id = s.buildings.firstWhere((b) => b.type == BuildingType.university).id;
      final idle = s.copyWith(research: {'victim': s.researchOf('victim').copyWith(active: const {})});
      expect(ResearchRules.advance(idle, tree: tree).researchOf('victim').active, isEmpty);
      // A mastery level runs at a university too and is not research of a technology: it ticks every round.
      final mastery = s.copyWith(research: {
        'victim': s.researchOf('victim').copyWith(active: const {}, masteryActive: {id: ActiveMastery(MasteryLine.infantry, 1, 8)}),
      });
      var m = mastery;
      for (var r = 1; r <= 5; r++) {
        m = ResearchRules.advance(m.copyWith(turn: r), tree: tree);
      }
      expect(m.researchOf('victim').masteryActive[id]!.turnsLeft, 3);
    });
  });

  group('hackedUntil is carried through', () {
    test('it survives advance for a player with a library, and for a player without one (the research is forgotten, the hack is not)', () {
      final withLibrary = ResearchRules.advance(world(hackedUntil: 30, known: {'crypto'}, turn: 5), tree: tree);
      expect(withLibrary.researchOf('victim').hackedUntil, 30);
      expect(withLibrary.researchOf('victim').completed, {'crypto'});
      final without = ResearchRules.advance(world(hackedUntil: 30, known: {'crypto'}, library: false, turn: 5), tree: tree);
      expect(without.researchOf('victim').hackedUntil, 30, reason: 'the rebuild of the record carries it');
      expect(without.researchOf('victim').completed, isEmpty);
      expect(without.researchOf('victim').active, isEmpty);
    });

    test('the author of the hack (D-70) is carried through the same way, with a library and without one', () {
      final withLibrary = ResearchRules.advance(world(hackedUntil: 30, hackedBy: 'ai_1', turn: 5), tree: tree);
      expect(withLibrary.researchOf('victim').hackedBy, 'ai_1');
      final without = ResearchRules.advance(world(hackedUntil: 30, hackedBy: 'ai_1', library: false, turn: 5), tree: tree);
      expect((without.researchOf('victim').hackedUntil, without.researchOf('victim').hackedBy), (30, 'ai_1'));
    });

    test('a record that only carries a hack is not dropped as empty, and one without a hack still is', () {
      expect(const PlayerResearch(hackedUntil: 3).isEmpty, isFalse);
      expect(const PlayerResearch(hackedBy: 'x').isEmpty, isFalse);
      expect(const PlayerResearch().isEmpty, isTrue);
      final only = ResearchRules.advance(world(hackedUntil: 30, library: false, universities: 0, turn: 5), tree: tree);
      expect(only.research.containsKey('victim'), isTrue);
      expect(ResearchRules.advance(world(library: false, universities: 0, turn: 5), tree: tree).research, isEmpty);
    });

    test('the other fields of the record stay with a hack: mastery, gifts, the era of the last gift', () {
      final base = world(hackedUntil: 30, library: false, turn: 5);
      final r = base.researchOf('victim').copyWith(mastery: {MasteryLine.infantry: 2}, giftEra: 3, giftsPending: 1);
      final out = ResearchRules.advance(base.copyWith(research: {'victim': r}), tree: tree).researchOf('victim');
      expect((out.mastery[MasteryLine.infantry], out.giftEra, out.hackedUntil), (2, 3, 30));
    });
  });

  group('the save and the checksum', () {
    test('hackedUntil is written only when above 0, and read back', () {
      expect(const PlayerResearch(completed: {'a'}).toJson().containsKey('hackedUntil'), isFalse);
      final json = const PlayerResearch(completed: {'a'}, hackedUntil: 42).toJson();
      expect(json['hackedUntil'], 42);
      expect(PlayerResearch.fromJson(json), const PlayerResearch(completed: {'a'}, hackedUntil: 42));
      expect(PlayerResearch.fromJson(const PlayerResearch(completed: {'a'}).toJson()).hackedUntil, 0);
      expect(const PlayerResearch(hackedUntil: 1), isNot(const PlayerResearch()));
      expect(const PlayerResearch().copyWith(hackedUntil: 7).hackedUntil, 7);
    });

    test('the author of a hack (hackedBy) is written only when set, and read back (D-70)', () {
      expect(const PlayerResearch(completed: {'a'}).toJson().containsKey('hackedBy'), isFalse);
      expect(const PlayerResearch(completed: {'a'}, hackedUntil: 42).toJson().containsKey('hackedBy'), isFalse, reason: 'a save of an older hack reads as before');
      final json = const PlayerResearch(completed: {'a'}, hackedUntil: 42, hackedBy: 'ai_1').toJson();
      expect(json['hackedBy'], 'ai_1');
      expect(PlayerResearch.fromJson(json), const PlayerResearch(completed: {'a'}, hackedUntil: 42, hackedBy: 'ai_1'));
      expect(PlayerResearch.fromJson(const PlayerResearch(completed: {'a'}).toJson()).hackedBy, '');
      expect(const PlayerResearch(hackedBy: 'x'), isNot(const PlayerResearch()));
      expect(const PlayerResearch().copyWith(hackedBy: 'x').hackedBy, 'x');
      expect(const PlayerResearch(hackedBy: 'x').copyWith(hackedUntil: 3).hackedBy, 'x', reason: 'copyWith keeps what it is not asked to change');
    });

    test('a state without a hack serialises with no mention of it, and a state with one round-trips', () {
      expect(jsonEncode(world().toJson()), isNot(contains('hackedUntil')));
      expect(jsonEncode(world().toJson()), isNot(contains('hackedBy')));
      final hacked = world(hackedUntil: 25, hackedBy: 'ai_1', turn: 9);
      final text = jsonEncode(hacked.toJson());
      expect(text, contains('"hackedUntil":25'));
      expect(text, contains('"hackedBy":"ai_1"'));
      final back = GameState.fromJson(jsonDecode(text) as Map<String, dynamic>);
      expect(back.researchOf('victim').hackedUntil, 25);
      expect(back.researchOf('victim').hackedBy, 'ai_1');
      expect(CyberRules.dragOf(back, 'victim', tree: tree), 300);
      expect(back.researchOf('victim'), hacked.researchOf('victim'));
    });

    test('the checksum sees the hack, and the fast checksum equals the one of the text', () {
      final free = world(turn: 9);
      final hacked = world(hackedUntil: 25, hackedBy: 'ai_1', turn: 9);
      expect(GameRecorder.checksum(hacked), GameRecorder.checksumOfText(hacked));
      expect(GameRecorder.checksum(free), GameRecorder.checksumOfText(free));
      expect(GameRecorder.checksum(hacked), isNot(GameRecorder.checksum(free)), reason: 'a state with a hack hashes differently on purpose');
    });
  });

  group('the rule itself: the price, the cooldown, no stacking', () {
    // 'a' (a data centre and `cyber_warfare`, a library, plenty of everything) and 'b' (`networks`, a library, a university at work).
    GameState duel({int turn = 30}) {
      final uni = Building.create(BuildingType.university, pos(101, 100), ownerID: 'b');
      var s = GameState.empty().copyWith(
        turn: turn,
        playerManager: PlayerManager(players: {
          for (final id in ['a', 'b']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
        }),
        currentPlayerId: 'a',
        buildings: [
          Building.create(BuildingType.cityCenter, pos(0, 100), ownerID: 'a'),
          Building.create(BuildingType.library, pos(0, 101), ownerID: 'a'),
          Building.create(BuildingType.dataCentre, pos(1, 100), ownerID: 'a'),
          Building.create(BuildingType.cityCenter, pos(100, 100), ownerID: 'b'),
          Building.create(BuildingType.library, pos(100, 101), ownerID: 'b'),
          uni,
        ],
        research: {
          'a': const PlayerResearch(completed: {'computers', 'networks', 'cyber_warfare'}),
          'b': PlayerResearch(completed: const {'networks'}, active: {uni.id: const ActiveResearch('artificial_intelligence', 100)}),
        },
      );
      var res = ResourcesCollection.empty();
      for (final t in ResourceType.values) {
        res = res.add(t, 100000);
      }
      return s.updatePlayerResources('a', res);
    }

    test('the price is 5 % of the scaled cost of cyber_warfare in each of its resources, and the rule charges exactly it', () {
      final cost = TechTree.standard.byId('cyber_warfare')!.cost;
      final price = CyberRules.priceOf();
      expect(price.keys, cost.keys);
      for (final e in cost.entries) {
        expect(price[e.key], e.value * 5 ~/ 100, reason: e.key.name);
      }
      final s = duel();
      final after = CyberRules.hack(s, 'a', 'b').state;
      for (final e in price.entries) {
        expect(s.getPlayerResources('a').getAmount(e.key) - after.getPlayerResources('a').getAmount(e.key), e.value, reason: e.key.name);
      }
      expect(CyberRules.hack(s.updatePlayerResources('a', ResourcesCollection.empty()), 'a', 'b').error, ActionError.notEnoughResources);
    });

    test('the cooldown of a target runs eight rounds from the hack, whoever asks, and is derived from hackedUntil', () {
      var s = duel(turn: 30);
      expect(CyberRules.cooldownLeft(s, 'b'), 0);
      s = CyberRules.hack(s, 'a', 'b').state;
      expect([for (final t in [30, 31, 37, 38, 40, 99]) CyberRules.cooldownLeft(s.copyWith(turn: t), 'b')], [8, 7, 1, 0, 0, 0]);
      expect(CyberRules.hack(s.copyWith(turn: 37), 'a', 'b').error, ActionError.hackCooldown);
      expect(CyberRules.hack(s.copyWith(turn: 38), 'a', 'b').error, isNull);
    });

    test('hacks do not stack: a hack within the duration refreshes hackedUntil and the drag stays what it was', () {
      var s = CyberRules.hack(duel(turn: 30), 'a', 'b').state;
      expect((s.researchOf('b').hackedUntil, CyberRules.dragOf(s, 'b')), (40, 300));
      s = CyberRules.hack(s.copyWith(turn: 38), 'a', 'b').state;
      expect((s.researchOf('b').hackedUntil, CyberRules.dragOf(s, 'b')), (48, 300));
    });
  });
}
