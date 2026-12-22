import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/deal_policy.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/agents/rule_based/passage_exit.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

/// The right of passage (concept ConceptBorder.md 6.2, D-22, P-09): a lasting deal term that opens the land of the other player
/// to both for exactly ten rounds, stands alone in its deal, excludes the guarantee and is rejected between allies. At its end
/// the troops that stayed are moved out and, if there are two of them, they are an offence.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';
const rival = 'ai_player';
const passage = DealTerms(passage: true, rounds: DealRules.passageRounds);

/// Grass, my city at (-10,0), the rival's at (10,0) (its land reaches x 5 to 15), deep diplomacy, peace.
GameState world({List<Unit> units = const [], DiplomaticStatus status = DiplomaticStatus.peace, bool deep = true, int turn = 20}) {
  var map = TileMap(seed: 1).withTiles([
    for (var x = -20; x <= 20; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: TileType.grass),
  ]);
  var s = GameState.empty().copyWith(
    map: map,
    units: units,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(-10, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(10, 0), ownerID: rival),
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: turn,
    diplomacyDeep: deep,
  );
  return s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(status, since: 1)));
}

Unit soldier(int x, int y, {String owner = me, UnitType type = UnitType.soldierTroop}) =>
    UnitFactory.createUnit(type, pos(x, y), ownerID: owner);

GameState agreed(GameState s, {DealTerms terms = passage}) {
  var r = executeCommand(s, Propose(me, rival, ProposalKind.deal, terms));
  expect(r.ok, isTrue, reason: 'propose: ${r.error}');
  r = executeCommand(r.state, const Respond(rival, me, true));
  expect(r.ok, isTrue, reason: 'respond: ${r.error}');
  return r.state;
}

ActionError? refused(GameState s, DealTerms terms) => DealRules.check(s, me, rival, ProposalKind.deal, terms);

void main() {
  setUp(() => GameRng.seed(1));

  group('the term', () {
    test('is kept by every rebuild of the terms and by a save', () {
      expect(passage.lasts, isTrue);
      expect(passage.mirrored.passage, isTrue);
      expect(passage.lastingPart.passage, isTrue);
      expect(passage.copyWith(rounds: 10).passage, isTrue);
      expect(passage.copyWith(passage: false).passage, isFalse);
      expect(passage.withTrade(ResourceType.iron, 1, ResourceType.food, 1).passage, isTrue);
      expect(passage, isNot(const DealTerms(rounds: 10, sight: true)));
      expect(DealTerms.fromJson(jsonDecode(jsonEncode(passage.toJson())) as Map<String, dynamic>), passage);
      expect(passage.toJson()['passage'], isTrue);
      expect(const DealTerms(sight: true, rounds: 5).toJson().containsKey('passage'), isFalse, reason: 'old saves have none');
      final deal = Deal(me, rival, passage.lastingPart, 5, 15);
      expect(Deal.fromJson(jsonDecode(jsonEncode(deal.toJson())) as Map<String, dynamic>).terms.passage, isTrue);
    });
  });

  group('who may offer it', () {
    test('in a deep game, for exactly ten rounds, alone in its deal', () {
      final s = world();
      expect(refused(s, passage), isNull);
      expect(refused(world(deep: false), passage), ActionError.diplomacyInvalid, reason: 'no deals without deep diplomacy');
      expect(refused(s, const DealTerms(passage: true, rounds: 9)), ActionError.diplomacyInvalid);
      expect(refused(s, const DealTerms(passage: true, rounds: 11)), ActionError.diplomacyInvalid);
      expect(refused(s, const DealTerms(passage: true, sight: true, rounds: 10)), ActionError.diplomacyInvalid);
      expect(refused(s, const DealTerms(passage: true, guarantee: true, rounds: 10)), ActionError.diplomacyInvalid);
      expect(refused(s, const DealTerms(passage: true, rounds: 10, techGet: 'gunpowder')), isNotNull, reason: 'no technology in a passage');
    });

    test('not at war (nothing to open), not between allies', () {
      expect(refused(world(status: DiplomaticStatus.war), passage), ActionError.diplomacyInvalid);
      expect(refused(world(status: DiplomaticStatus.alliance), passage), ActionError.diplomacyInvalid);
      expect(refused(world(status: DiplomaticStatus.pact), passage), isNull, reason: 'a pact blocks absolutely, a passage opens it');
    });

    test('a passage and a guarantee exclude each other, in either order; a second passage is no use', () {
      final guarded = agreed(world(), terms: const DealTerms(guarantee: true, rounds: 10));
      expect(refused(guarded, passage), ActionError.alreadyProposed);
      final open = agreed(world());
      expect(refused(open, const DealTerms(guarantee: true, rounds: 10)), ActionError.alreadyProposed);
      expect(refused(open, passage), ActionError.alreadyProposed);
      expect(refused(open, const DealTerms(sight: true, rounds: 10)), isNull, reason: 'sight and trade run beside it');
    });

    test('the answer checks it again (an alliance may have come in between)', () {
      var s = world();
      s = executeCommand(s, const Propose(me, rival, ProposalKind.deal, passage)).state;
      s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, const Relation(DiplomaticStatus.alliance)));
      expect(executeCommand(s, const Respond(rival, me, true)).ok, isFalse);
    });
  });

  group('while it runs', () {
    test('the land of the other is open to both, for every kind of unit', () {
      final walker = soldier(4, 0);
      final s = agreed(world(units: [walker]));
      expect(s.diplomacy.deals.single.terms.passage, isTrue);
      expect(s.diplomacy.deals.single.until, s.turn + 10);
      expect(TerritoryRules.closedOwners(s, me), isEmpty);
      expect(TerritoryRules.closedOwners(s, rival), isEmpty);
      expect(executeCommand(s, MoveUnit(me, walker.id, pos(6, 0))).ok, isTrue);
      // The pact is open too, and the passage ends with the deal.
      final pact = agreed(world(status: DiplomaticStatus.pact));
      expect(TerritoryRules.closedOwners(pact, me), isEmpty);
    });

    test('no border tension for troops that stand where they may', () {
      final s = agreed(world(units: [for (var i = 0; i < 3; i++) soldier(5 + i, 0)]));
      final next = DiplomacyRules.endOfRound(s.copyWith(turn: s.turn + 1));
      expect(next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), isEmpty);
      expect(next.events.expulsions, isEmpty);
    });
  });

  group('the borders follow the passage', () {
    test('open in its rounds and closed again from its last one (until)', () {
      final s = agreed(world());
      final until = s.diplomacy.deals.single.until;
      expect(s.diplomacy.hasPassage(me, rival, until - 1), isTrue);
      expect(s.diplomacy.hasPassage(rival, me, until - 1), isTrue, reason: 'both ways');
      expect(s.diplomacy.hasPassage(me, rival, until), isFalse);
      expect(TerritoryRules.isClosed(s.copyWith(turn: until), me, rival), isTrue);
    });

    test('sameBorders tells a passage that began or ended, not one that only went on', () {
      final without = world().diplomacy;
      final withIt = agreed(world()).diplomacy;
      expect(TerritoryRules.sameBorders(without, withIt), isFalse);
      expect(TerritoryRules.sameBorders(withIt, withIt), isTrue);
      expect(TerritoryRules.sameBorders(withIt, withIt.copyWith(deals: [...withIt.deals])), isTrue);
      expect(TerritoryRules.sameBorders(withIt, without), isFalse);
    });

    test('a payment may go with it, and is paid', () {
      final s = agreed(world(), terms: const DealTerms(passage: true, rounds: 10, get: {ResourceType.iron: 10}));
      expect(s.diplomacy.deals.single.terms.passage, isTrue);
      expect(s.getPlayerResources(me).getAmount(ResourceType.iron), world().getPlayerResources(me).getAmount(ResourceType.iron) + 10);
    });
  });

  group('a computer player', () {
    final medium = AiDifficulty.medium.profile;

    GameState turnOf(GameState s, String id) {
      final session = AgentSession(s.copyWith(currentPlayerId: id), id);
      DiplomacyModule(session, AiMemory(), medium).run();
      return session.state;
    }

    test('answers an offer of a passage like any other deal', () {
      var s = world();
      s = executeCommand(s, const Propose(me, rival, ProposalKind.deal, passage)).state;
      final answered = turnOf(s, rival);
      expect(answered.diplomacy.proposals.where((p) => p.to == rival), isEmpty, reason: 'it answered');
      expect(DealWeights.factors(passage).single.label, 'Right of passage');
      expect(DealWeights.factors(passage).single.value, DealWeights.passagePoints);
    });

    test('leaves the land of the partner to a tile that is no longer at its border; does not leave allies; and again after a walk back in', () {
      // In the land of the player (x -15 to -5), two from its edge; the unit has the actions to get out in one go.
      Unit stranger(String owner) => soldier(-7, 0, owner: owner).copyWith(actionsLeft: 12);
      GameState ending(Unit u, {DiplomaticStatus status = DiplomaticStatus.peace}) {
        var s = world(units: [u], status: status);
        return s.copyWith(diplomacy: s.diplomacy.copyWith(deals: [Deal(me, rival, passage.lastingPart, s.turn - 8, s.turn + 2)]));
      }

      final u = stranger(rival);
      final session = AgentSession(ending(u).copyWith(currentPlayerId: rival), rival);
      PassageExit.leave(session);
      final land = Territory.of(session.state);
      final out = session.state.units.single.position;
      expect(land.ownerAt(out), isNot(me));
      expect(out.x, greaterThanOrEqualTo(-2), reason: 'not at the border either: more than two tiles from the land of the player');
      // Walked back in by a later module: the second call at the end of the turn takes it out again.
      session.issue(MoveUnit(rival, u.id, pos(-6, 0)));
      expect(Territory.of(session.state).ownerAt(session.state.units.single.position), me, reason: 'back in');
      PassageExit.leave(session);
      expect(Territory.of(session.state).ownerAt(session.state.units.single.position), isNot(me));
      // Allies cross freely: nothing to leave.
      final allied = AgentSession(ending(stranger(rival), status: DiplomaticStatus.alliance).copyWith(currentPlayerId: rival), rival);
      PassageExit.leave(allied);
      expect(allied.state.units.single.position, pos(-7, 0));
    });

    test('leaves the land of the partner when the passage ends in two rounds, and stays while there is time', () {
      // The soldier of the rival stands in the land of the player (its city at (-10,0) holds x -15 to -5).
      GameState passageEnding(int roundsLeft, Unit u) {
        var s = world(units: [u]);
        return s.copyWith(diplomacy: s.diplomacy.copyWith(deals: [Deal(me, rival, passage.lastingPart, s.turn - 10 + roundsLeft, s.turn + roundsLeft)]));
      }

      final u = soldier(-6, 0, owner: rival);
      GameState exit(GameState s) {
        final session = AgentSession(s.copyWith(currentPlayerId: rival), rival);
        PassageExit.leave(session);
        return session.state;
      }

      for (final stride in [1, 2]) {
        final inside = soldier(-10, 0, owner: rival).copyWith(actionsLeft: 1);
        final s = passageEnding(2, inside).copyWith(research: {
          if (stride == 2) rival: const PlayerResearch(completed: {'exoskeletons'}),
        });
        expect(exit(s).units.single.position.manhattanDistance(inside.position), stride);
      }
      final leaving = exit(passageEnding(2, u));
      expect(Territory.of(leaving).ownerAt(leaving.units.single.position), isNot(me), reason: 'two rounds left: out of the land');
      final staying = exit(passageEnding(6, u));
      expect(staying.units.single.position, pos(-6, 0), reason: 'six rounds left: no hurry');
    });
  });

  group('the end, more cases', () {
    GameState inside(List<Unit> units) => agreed(world(units: units));

    test('both sides may overstay: an offence of each against the other', () {
      final s = inside([soldier(8, 0), soldier(8, 1), soldier(-8, 0, owner: rival), soldier(-8, 1, owner: rival)]);
      final next = DiplomacyRules.endOfRound(s.copyWith(turn: s.diplomacy.deals.single.until));
      final offences = next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderViolation).map((i) => (i.actor, i.victim)).toSet();
      expect(offences, {(me, rival), (rival, me)});
    });

    test('a unit that cannot be moved out is no offence (it is told of, not charged)', () {
      var map = TileMap(seed: 1).withTiles([
        for (var x = -40; x <= 50; x++)
          for (var y = -40; y <= 40; y++) Tile(position: pos(x, y), type: TileType.water),
      ]).withTile(Tile(position: pos(8, 0), type: TileType.grass)).withTile(Tile(position: pos(8, 1), type: TileType.grass));
      var s = agreed(world(units: [soldier(8, 0), soldier(8, 1)]).copyWith(map: map));
      final next = DiplomacyRules.endOfRound(s.copyWith(turn: s.diplomacy.deals.single.until));
      expect(next.events.expulsions.every((e) => e.to == null), isTrue);
      expect(next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderViolation), isEmpty);
    });

    test('the quiet round lasts one round: the troops at the border are a tension from the next on', () {
      final s = inside([soldier(4, 0), soldier(4, 1), soldier(3, 0)]);
      final ended = DiplomacyRules.endOfRound(s.copyWith(turn: s.diplomacy.deals.single.until));
      expect(ended.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), isEmpty);
      final next = DiplomacyRules.endOfRound(ended.copyWith(turn: ended.turn + 1));
      expect(next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), hasLength(1));
    });

    test('Expulsion.fights survives a save', () {
      final e = Expulsion(round: 3, unitId: 'u', unitType: UnitType.soldierTroop, owner: me, landOwner: rival, from: pos(1, 2), to: pos(3, 4), fights: true);
      expect(Expulsion.fromJson(jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>), e);
      expect(Expulsion.fromJson(jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>).fights, isTrue);
    });
  });

  group('the end', () {
    GameState inside(int n, {UnitType type = UnitType.soldierTroop}) =>
        agreed(world(units: [for (var i = 0; i < n; i++) soldier(8, i - 1, type: type)]));

    test('at its natural end the troops that stayed are moved out, two of them are an offence', () {
      final s = inside(2);
      final end = s.diplomacy.deals.single.until;
      final next = DiplomacyRules.endOfRound(s.copyWith(turn: end));
      expect(next.diplomacy.deals, isEmpty);
      expect(next.events.expulsions, hasLength(2));
      expect(next.units.every((u) => !TerritoryRules.isClosedAt(next, me, u.position)), isTrue);
      final offences = next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderViolation).toList();
      expect(offences.map((i) => (i.actor, i.victim)), [(me, rival)]);
      expect(next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), isEmpty,
          reason: 'the pair is left alone in the round the passage ended');
      expect(DiplomacyRules.hasCause(next, rival, me), isTrue, reason: 'an offence is a cause for war');
    });

    test('one soldier, commanders and units that are not combat units are no offence', () {
      for (final s in [inside(1), inside(3, type: UnitType.commander), inside(3, type: UnitType.settler)]) {
        final next = DiplomacyRules.endOfRound(s.copyWith(turn: s.diplomacy.deals.single.until));
        expect(next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderViolation), isEmpty);
        expect(next.events.expulsions, isNotEmpty);
      }
    });

    test('units that left in time are no offence', () {
      final s = agreed(world(units: [soldier(4, 0), soldier(4, 1)]));
      final next = DiplomacyRules.endOfRound(s.copyWith(turn: s.diplomacy.deals.single.until));
      expect(next.events.expulsions, isEmpty);
      expect(next.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderViolation), isEmpty);
    });

    test('EndDeal expels at once and is no offence; it costs the small incident of an ended deal', () {
      final s = inside(3);
      final r = executeCommand(s, const EndDeal(me, rival));
      expect(r.ok, isTrue);
      expect(r.state.events.expulsions, hasLength(3));
      expect(r.state.diplomacy.incidents.map((i) => i.kind), [IncidentKind.dealEnded]);
    });

    test('a declaration of war ends it and expels nobody: the army stays where it stands', () {
      final s = inside(3);
      final war = executeCommand(s, const DeclareWar(me, rival));
      expect(war.ok, isTrue);
      expect(war.state.diplomacy.deals, isEmpty);
      expect(war.state.events.expulsions, isEmpty);
      expect(war.state.units.where((u) => u.position.x == 8), hasLength(3));
    });
  });
}
