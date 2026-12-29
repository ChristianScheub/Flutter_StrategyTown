import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'package:game_ai/internals.dart';
import '../../support/cyber.dart' as cyber;
import 'package:game_core/testing/cyber.dart' as cyber;
import '../../support/diplomacy.dart' show play;
import 'package:game_core/testing/diplomacy.dart' show world;
import '../../support/diplomacy.dart' show step;
import 'package:game_core/testing/era_rules.dart' as human;

void main() {
  setUp(() => GameRng.seed(15));
  const lead = PlayerResearch(completed: {'networks', 'agi_1'});
  const racing = PlayerResearch(completed: {'networks', 'agi_1'}, active: {'u': ActiveResearch('agi_2', 4)});

  test('a human can leave a new alliance only when the final chapter starts', () {
    final s = human.world().copyWith(turn: 30);
    final allied = s.copyWith(diplomacy: s.diplomacy.withRelation(
        'player', 'ai_player', const Relation(DiplomaticStatus.alliance, since: 29)));
    for (final r in [lead, racing]) {
      final state = allied.copyWith(research: {'ai_player': r});
      expect(DiplomacyRules.leaveAlliance(state, 'player').error, r == lead ? ActionError.allianceLocked : isNull);
    }
  });

  test('Medium and Hard decline and withhold alliances with research leaders', () {
    final shared = step(step(world(), const DeclareWar('a', 'd')), const DeclareWar('b', 'd'));
    for (final level in [AiDifficulty.medium, AiDifficulty.hardRules]) {
      final profile = level.profile;
      final proposal = step(shared, const Propose('b', 'a', ProposalKind.alliance));
      expect(play(proposal, profile).diplomacy.alliesOf('a'), contains('b'));
      for (final r in [lead, racing]) {
        final known = {'b': r};
        expect(play(proposal.copyWith(research: known), profile).diplomacy.alliesOf('a'), isNot(contains('b')));
        final offers = play(shared.copyWith(research: known), profile).diplomacy.proposals;
        expect(offers.any((p) => p.from == 'a' && p.to == 'b' && p.kind == ProposalKind.alliance), isFalse);
      }
    }
  });

  test('the nearest-neighbour alliance path also excludes research leaders', () {
    final s = world();
    final profile = AiDifficulty.hardRules.profile;
    final ordinary = play(s, profile).diplomacy.proposals.where((p) => p.kind == ProposalKind.alliance);
    expect(ordinary, isNotEmpty);
    final leaders = s.copyWith(research: {for (final id in ['b', 'c', 'd']) id: lead});
    expect(play(leaders, profile).diplomacy.proposals.where((p) => p.kind == ProposalKind.alliance), isEmpty);
  });

  test('a final chapter overrides the betrayal floor without hacking an ally', () {
    final base = cyber.world(peace: true, turn: 41);
    final s = base.copyWith(diplomacy: base.diplomacy.withRelation(
        cyber.me, 'foe', const Relation(DiplomaticStatus.alliance, since: 40)).copyWith(incidents: const [
      Incident(IncidentKind.allianceLeft, cyber.me, 'other', 38),
      Incident(IncidentKind.allianceLeft, cyber.me, 'foe', 39),
    ]), research: {...base.research, 'foe': racing});
    final profile = AiDifficulty.hardRules.profile;
    expect(DiplomacyOpinion.reputationOf(s, cyber.me, memory: profile.diplomacyMemory),
        lessThan(DiplomacyModule.betrayalReputationFloor));
    expect(cyber.planOf(s, AiDifficulty.hardRules).targetOwner, 'foe');
    expect(CyberRules.check(s, cyber.me, 'foe'), ActionError.hackTargetInvalid);
    final session = cyber.turn(s, AiDifficulty.hardRules);
    expect(session.state.researchOf('foe').hackedUntil, 0);
    DiplomacyModule(TurnContext(session, AiMemory(), profile)).run();
    expect(DiplomacyRules.atWar(session.state, cyber.me, 'foe'), isTrue);
  });
}
