import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// The answers of the AI to offers as they were written before they were
/// split into factors and vetoes: a private copy, kept as the reference the new
/// code must agree with in every state.
class LegacyDecision {
  final GameState state;
  final String me;
  final AiMemory mem;
  final AiProfile profile;

  LegacyDecision(this.state, this.me, this.mem, this.profile);

  bool get _full => profile.diplomacy != DiplomacyLevel.basic;
  bool get _smart => profile.diplomacy == DiplomacyLevel.smart;

  double _strengthOf(String id) {
    var sum = 0.0;
    var any = false;
    for (final u in state.units) {
      if (u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander) {
        sum += AiView.powerOf(state, u); // as the module counts (ranks included)
        any = true;
      }
    }
    return any ? sum : 0.0;
  }

  double get _mine => _strengthOf(me);

  Set<String> _warWith(String id) => {
        for (final other in state.playerManager.playerIds)
          if (other != id && !state.isEliminated(other) && DiplomacyRules.atWar(state, id, other)) other,
      };

  bool _traitor(String id) => state.diplomacy.traitors.contains(id);

  List<String> _outsiders() => [
        for (final id in state.activePlayerIds)
          if (id != me && !state.diplomacy.alliesOf(me).contains(id)) id,
      ];

  String? _planTarget() {
    final plan = AiPlan.decide(AiView(state, me, planning: true), mem, profile);
    return plan.phase == AiPhase.attack ? plan.targetOwner : null;
  }

  String? _targetFromBoredom() {
    final v = AiView(state, me, planning: true);
    if (v.army.length < 12 || state.turn < 80) return null;
    final outsiders = _outsiders();
    final lastOne = outsiders.length == 1;
    if (!lastOne && state.turn - mem.lastWarTurn < 30) return null;
    final target = v.weakestNeighbour(distanceWeight: mem.knobs.distanceWeight);
    if (target == null || !outsiders.contains(target)) return null;
    if (state.diplomacy.status(me, target) != DiplomaticStatus.peace) return null;
    return v.armyStrength >= 0.7 * v.defenceOf(target) ? target : null;
  }

  bool _wantsWarWith(String id) {
    final outsiders = _outsiders();
    if (outsiders.length == 1 && outsiders.first == id) return true;
    if (_mine < 1.2 * _strengthOf(id)) return false;
    return state.turn >= 40 && (id == _planTarget() || id == _targetFromBoredom());
  }

  bool _sharedEnemy(String a, String b) => _warWith(a).intersection(_warWith(b)).isNotEmpty;

  bool _aheadInLand(String other) {
    if (!profile.has(AiLevels.playsToWin) || !AiExperiment.on('holdLead')) return false;
    int cities(String id) =>
        state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
    return cities(me) >= 1.3 * cities(other) && cities(me) >= cities(other) + 3;
  }

  bool _lastFoe(String other) {
    if (!profile.has(AiLevels.playsToWin) || !AiExperiment.on('lastFoe')) return false;
    final outsiders = _outsiders();
    return outsiders.length == 1 && outsiders.first == other;
  }

  bool _fightsMyAlly(String id) {
    if (profile.coordination != Coordination.full || !AiExperiment.on('allies')) return false;
    final allies = state.diplomacy.alliesOf(me);
    return allies.isNotEmpty && _warWith(id).any(allies.contains);
  }

  ({bool yes, String why}) decide(String other, ProposalKind kind) {
    final theirs = _strengthOf(other);
    final mine = _mine;
    // No peace and no pact with whoever holds the own captured capital.
    if (kind != ProposalKind.alliance && CapitalRules.claimOf(state, me)?.holder == other) {
      return (yes: false, why: 'you hold their capital');
    }
    switch (kind) {
      case ProposalKind.peace:
        final since = state.diplomacy.relation(me, other).since;
        if (state.turn - since < 8) return (yes: false, why: 'the war is only ${state.turn - since} rounds old');
        if (_warWith(me).length >= 2) return (yes: true, why: 'they fight on two fronts');
        if (_aheadInLand(other) && mine >= 0.6 * theirs) return (yes: false, why: 'they hold more cities');
        if (_lastFoe(other)) {
          return mine < 0.8 * theirs
              ? (yes: true, why: 'they are losing')
              : (yes: false, why: 'you are their last rival');
        }
        return mine < 1.1 * theirs ? (yes: true, why: 'they are not winning') : (yes: false, why: 'they are winning');
      case ProposalKind.pact:
        if (!_full) return (yes: false, why: 'this AI makes no pacts');
        if (_traitor(other)) return (yes: false, why: 'you left an alliance');
        if (!mem.knobs.likesPacts) return (yes: false, why: 'their plan avoids pacts');
        if (_fightsMyAlly(other)) return (yes: false, why: 'you fight their ally');
        if (_wantsWarWith(other)) return (yes: false, why: 'they mean to fight you');
        if (_smart && theirs < 0.5 * mine && profile.aggressiveness > 0.5) {
          return (yes: false, why: 'you are much weaker');
        }
        return (yes: true, why: 'they want calm borders');
      case ProposalKind.alliance:
        if (!_full) return (yes: false, why: 'this AI makes no alliances');
        if (_traitor(other)) return (yes: false, why: 'you left an alliance');
        if (!mem.knobs.likesAlliances) return (yes: false, why: 'their plan avoids alliances');
        if (_wantsWarWith(other)) return (yes: false, why: 'they mean to fight you');
        if (_sharedEnemy(me, other)) return (yes: true, why: 'you share an enemy');
        return theirs > 1.2 * mine
            ? (yes: true, why: 'you are clearly stronger')
            : (yes: false, why: 'no shared enemy, and you are not clearly stronger');
      case ProposalKind.deal:
        throw StateError('a deal has no classic answer');
    }
  }
}

/// Plays a short game and hands the state to [visit] every [every] rounds.
void sample(
    {required int seed,
    required int players,
    required List<String> levels,
    required int turns,
    int from = 8,
    int every = 12,
    required void Function(GameState s, List<String> ids, int i) visit}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: StartDistance.near);
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  for (var i = 0; i < ids.length; i++) {
    final level = AiDifficulty.byName(levels[i % levels.length])!;
    notifier.setAiPlayerProfile(ids[i], level.profile);
    if (!level.profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
    }
  }
  var n = 0;
  for (var t = 0; t < turns; t++) {
    final s = c.read(gameStateProvider);
    if (s.isGameOver) break;
    if (t >= from && (t - from) % every == 0) visit(s, ids, n++);
    ctl.endTurn();
  }
  c.dispose();
}

void main() {
  setUp(() => GameRng.seed(1));

  group('the factors give the answer of the written rules, plus the opinion', () {
    final knobSets = [
      StrategyKnobs.neutral,
      const StrategyKnobs(pacts: -0.8, alliances: -0.8),
      const StrategyKnobs(pacts: 0.7, alliances: 0.7, aggression: 0.5),
    ];
    final levelNames = ['veryEasy', 'easy', 'medium', 'hardRules', 'mediumEnhanced', 'mediumNext'];
    var compared = 0;
    var yes = 0, vetoed = 0;
    var kindsSeen = <String>{};

    for (final seed in [3, 11, 52]) {
      test('seed $seed: every answer of every AI is what its factors say', () {
        // Wars and alliances are set up by hand now and then, so that every
        // branch is reached (a short game is mostly at peace).
        sample(
            seed: seed,
            players: 3,
            turns: 110,
            levels: [levelNames[seed % 6], levelNames[(seed + 2) % 6], levelNames[(seed + 4) % 6]],
            visit: (s0, ids, n) {
              final variants = <GameState>[s0];
              final a = ids[0], b = ids[1], c = ids[2];
              GameState rel(GameState s, String x, String y, DiplomaticStatus st, int since) =>
                  s.copyWith(diplomacy: s.diplomacy.withRelation(x, y, Relation(st, since: since)));
              variants.add(rel(s0, a, b, DiplomaticStatus.war, s0.turn - 3));
              variants.add(rel(s0, a, b, DiplomaticStatus.war, s0.turn - 30));
              variants.add(rel(rel(s0, a, b, DiplomaticStatus.war, s0.turn - 30), a, c, DiplomaticStatus.war, 1));
              variants.add(rel(rel(s0, b, c, DiplomaticStatus.war, 1), a, c, DiplomaticStatus.war, 1));
              variants.add(rel(s0, a, b, DiplomaticStatus.alliance, s0.turn - 5));
              variants.add(rel(rel(s0, a, b, DiplomaticStatus.alliance, 1), b, c, DiplomaticStatus.war, 1));
              variants.add(s0.copyWith(diplomacy: s0.diplomacy.copyWith(traitors: {b})));
              for (final s in variants) {
                for (final me in ids) {
                  final mem = AiMemory()
                    ..knobs = knobSets[(n + ids.indexOf(me)) % knobSets.length]
                    ..lastWarTurn = (n * 7) % 60;
                  final level = AiDifficulty.byName(levelNames[(seed + ids.indexOf(me) * 2) % 6])!.profile;
                  // The written rules know no coalition against a leader (see coalition_test.dart).
                  final profile = level.copyWith(coalitions: false);
                  for (final other in ids.where((o) => o != me)) {
                    for (final kind in const [ProposalKind.peace, ProposalKind.pact, ProposalKind.alliance]) {
                      final now = DiplomacyModule.prognosis(s, me, other, kind, profile: profile, memory: mem);
                      // prognosis dials the profile by the knobs: compare with the same dials.
                      final effective = profile.copyWith(
                        aggressiveness: (profile.aggressiveness + 0.4 * mem.knobs.aggression).clamp(0.05, 1.0),
                        caution: (profile.caution + 0.4 * mem.knobs.caution).clamp(0.05, 1.0),
                      );
                      final ref = LegacyDecision(s, me, mem, effective).decide(other, kind);
                      final where = 'round ${s.turn} $me<-$other ${kind.name} (${now.why})';
                      // The reference knows no opinions: without that one factor the answer is the old one.
                      final opinion = now.factors.where((f) => f.label == 'Opinion of you').fold(0.0, (a, f) => a + f.value);
                      expect(!now.vetoed && now.sum - opinion > DiplomacyAnswer.threshold, ref.yes, reason: where);
                      // The numbers say the same as the yes: a veto is a no, else the sum decides.
                      expect(now.yes, !now.vetoed && now.sum > DiplomacyAnswer.threshold, reason: where);
                      // With the coalition, where the level has it, the numbers still say what the answer says.
                      if (level.coalitions) {
                        final joined = DiplomacyModule.prognosis(s, me, other, kind, profile: level, memory: mem);
                        expect(joined.yes, !joined.vetoed && joined.sum > DiplomacyAnswer.threshold,
                            reason: 'round ${s.turn} $me<-$other ${kind.name} (${joined.why})');
                      }
                      compared++;
                      if (now.yes) yes++;
                      if (now.vetoed) vetoed++;
                      kindsSeen.add('${kind.name}:${now.yes}:${now.vetoed}');
                    }
                  }
                }
              }
            });
      });
    }

    tearDownAll(() {
      print('compared $compared answers ($yes yes, $vetoed vetoed); branches $kindsSeen');
      expect(compared, greaterThan(2000));
    });

    test('the factor table adds up to the answer', () {
      final s = GameState.empty();
      final a = DiplomacyAnswer(yes: true, why: 'x', factors: const [DiplomacyFactor('a', 30), DiplomacyFactor('b', -10)]);
      expect(a.sum, 20);
      expect(a.chance, 'likely yes');
      const close = DiplomacyAnswer(yes: false, why: 'x', factors: [DiplomacyFactor('a', -4)]);
      expect(close.chance, 'unsure');
      expect(s.turn, 1);
    });
  });
}
