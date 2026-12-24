import 'dart:math';

import '../../rules/capital_rules.dart';
import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/game/deal.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/diplomacy_factors.dart';
import '../../models/game/game_state.dart';
import '../../models/game/text_ref.dart';
import '../../models/game/type_counts.dart';
import '../../models/resource/resource.dart';
import '../../rules/army_strengths.dart';
import '../../rules/diplomacy_deals.dart';
import '../../rules/diplomacy_opinion.dart';
import '../../models/research/player_research.dart';
import '../../models/research/technology.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/tech_trade_rules.dart';
import '../agent_session.dart';
import 'deal_policy.dart';
import 'idle_army.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_levels.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import '../../models/same_sort.dart';

/// What the AI says to the other players. One module for every level; the
/// profile's [DiplomacyLevel] decides which rules are on:
///  * basic: declares war when it would attack, accepts peace when it is not
///    winning, asks for peace when it is losing;
///  * full: also offers and accepts pacts and alliances, and does not trust
///    anyone who has betrayed an alliance;
///  * smart: also picks partners by their strength, agrees its war target
///    with its allies, and betrays an ally when that wins the game.
class DiplomacyModule {
  final AgentSession s;
  final AiMemory mem;
  final AiProfile profile;

  DiplomacyModule(this.s, this.mem, this.profile);

  String get me => s.playerId;
  bool get _full => profile.diplomacy != DiplomacyLevel.basic;
  bool get _smart => profile.diplomacy == DiplomacyLevel.smart;

  /// How long between two proposals of one kind to one player.
  static const int _cooldown = 4;

  // ---- strengths ------------------------------------------------------------------

  double _strengthOf(String id) {
    final seen = (_strengths[s.state.units] ??= ArmyStrengths.of(s.state))[id] ?? 0.0;
    if (id == me || !s.state.fogOfWar) return seen;
    return _guessed(id, seen);
  }

  /// With fog of war only part of an army is ever in sight: a player is taken
  /// to be at least as strong as I am (everybody started alike), or as strong
  /// as it was last seen when that was more (fading slowly). Judged by what
  /// is in sight alone, everybody far away looked defenceless: no pact or
  /// alliance seemed worth it and no war ever looked lost.
  double _guessed(String id, double seen) {
    final turn = s.state.turn;
    final last = mem.seenStrength[id];
    final remembered = last == null ? 0.0 : last.$2 * pow(strengthFade, turn - last.$1);
    if (seen >= remembered) mem.seenStrength[id] = (turn, seen);
    return max(max(seen, remembered), _mine);
  }

  /// The strength of [id] as seen or remembered,
  /// without the guess that it is at least mine.
  double _seenStrength(String id) {
    final seen = (_strengths[s.state.units] ??= ArmyStrengths.of(s.state))[id] ?? 0.0;
    final last = mem.seenStrength[id];
    final remembered = last == null ? 0.0 : last.$2 * pow(strengthFade, s.state.turn - last.$1);
    return max(seen, remembered);
  }

  /// Rounds between two offers of a stalemate peace.
  static const int stalemateCooldown = 40;

  /// How fast (per round) a strength seen with fog of war fades from memory.
  static const double strengthFade = 0.99;

  /// The strength of every owner, worked out once per unit list.
  static final Expando<Map<String, double>> _strengths = Expando();

  double get _mine => _strengthOf(me);

  /// The players still in that [id] is at war with, worked out once per state and player (to be read only).
  Set<String> _warWith(String id) {
    final state = _sync();
    return _wars[id] ??= state.diplomacy.hasNoWar(id)
        ? const {}
        : {
            for (final other in state.playerManager.playerIds)
              if (other != id && !state.isEliminated(other) && DiplomacyRules.atWar(state, id, other)) other,
          };
  }

  /// The game as the player knows it now; what was worked out for an earlier state is dropped.
  GameState _sync() {
    final state = s.state;
    if (!identical(_factsFor, state)) {
      _factsFor = state;
      _wars.clear();
      // An offer changes the state but nothing an opinion reads.
      if (!(_opinionsFrom?.holdsIn(state) ?? false)) {
        _opinions.clear();
        _opinionsFrom = _OpinionFacts(state);
      }
      _outsidersKept = null;
      _ralliedKnown = false;
    }
    return state;
  }

  GameState? _factsFor;
  final Map<String, Set<String>> _wars = {};
  final Map<String, DiplomacyOpinion> _opinions = {};
  _OpinionFacts? _opinionsFrom;
  List<String>? _outsidersKept;
  String? _ralliedKept;
  bool _ralliedKnown = false;

  /// Whether this AI holds opinions at all (the level remembers something).
  bool get _remembers => !profile.diplomacyMemory.isNone;

  /// What this AI thinks of [id] now. Worked out once per player for as long as what an opinion reads stays.
  DiplomacyOpinion _opinion(String id) {
    final state = _sync();
    return _opinions[id] ??= DiplomacyOpinion.of(state, me, id, memory: profile.diplomacyMemory);
  }

  /// How much the opinion of the one who asks counts in an answer (opinion points x this).
  static const double opinionWeight = 0.5;

  /// How much lower than the usual 1.2 its army may stand
  /// against that of a player it hates completely (opinion -100); less for
  /// less hate, nothing at [DiplomacyOpinion.hostile] (see [_revengeTarget]).
  static const double revengeEdge = 0.2;

  /// The AI does not leave an alliance when its reputation
  /// would fall to this or below by it.
  static const double betrayalReputationFloor = -25;

  bool _traitor(String id) => s.state.diplomacy.traitors.contains(id);

  // The two questions below are the entry of [id] in [ResearchRules.raceOf], worked out for that player alone (the
  // whole race holds every player).

  bool _researchLeader(String id) {
    if (!_races(id)) return false;
    final done = s.state.researchOf(id).completed;
    return done.contains(ResearchRules.victoryTech) || done.contains('agi_1') || _runningFinal(id);
  }

  bool _runningFinal(String id) {
    if (!_races(id)) return false;
    ActiveResearch? running;
    for (final a in s.state.researchOf(id).active.values) {
      if (a.techId != 'agi_1' && a.techId != ResearchRules.victoryTech) continue;
      if (running == null || a.turnsLeft < running.turnsLeft) running = a;
    }
    return running?.techId == ResearchRules.victoryTech;
  }

  /// Whether [id] has an entry in the race: there is one, and it is still in.
  bool _races(String id) {
    final state = s.state;
    return state.researchVictory && state.playerManager.playerIds.contains(id) && !state.isEliminated(id);
  }

  /// The players who are neither me nor allied with me and still in the game.
  /// Worked out once per state (to be read only).
  List<String> _outsiders() {
    final state = _sync();
    return _outsidersKept ??= [
      for (final id in state.activePlayerIds)
        if (id != me && !state.diplomacy.alliesOf(me).contains(id)) id,
    ];
  }

  /// Whether the AI means to beat [id]: the last one standing against it (always,
  /// however strong: a pact or an alliance with the last rival would only stop
  /// the game), or its chosen target while it is clearly the stronger.
  bool _wantsWarWith(String id) {
    // Never with one who stands against the same leader: it starts no war on that one (see [_declareWar]).
    if (_standsWithMe(id) && !_hardlyCounts(id)) return false;
    if (id == _idleTarget()) return true;
    final outsiders = _outsiders();
    if (outsiders.length == 1 && outsiders.first == id) return true;
    // The coalition: its leader is the one to fight.
    if (id == _rallied) return true;
    final theirs = _strengthOf(id);
    if (_mine < 1.2 * theirs) return false;
    return s.state.turn >= 40 && (id == _planTarget() || id == _targetFromBoredom());
  }

  /// Whether [a] and [b] have an enemy in common.
  bool _sharedEnemy(String a, String b) => _warWith(a).intersection(_warWith(b)).isNotEmpty;

  // ---- the turn ---------------------------------------------------------------------

  void run() {
    if (_remembers) _learnFromAnswers();
    // Before answering: offers are judged knowing whom it stands against.
    _noteLeader();
    _answer();
    if (profile.arsenal == ArsenalSkill.advanced && s.state.researchVictory) {
      final leaders = s.state.activePlayerIds.where((id) => id != me && _runningFinal(id)).toList();
      if (leaders.isNotEmpty) {
        final rival = leaders.first;
        if (s.state.diplomacy.alliesOf(me).contains(rival)) s.issue(LeaveAlliance(me));
        if (!DiplomacyRules.atWar(s.state, me, rival)) s.issue(DeclareWar(me, rival));
        return;
      }
    }
    _fightForCapital();
    _makePeace();
    _freeTheArmy();
    if (_smart) _betrayIfWinning();
    // War before pacts: whoever it wants to fight is not offered a pact.
    _declareWar();
    if (_full) _offerPactsAndAlliances();
    _offerDeals();
  }

  /// Whether [id] holds the captured capital of this player (see `CapitalRules`).
  bool _holdsMyCapital(String id) => CapitalRules.claimOf(s.state, me)?.holder == id;

  /// The holder of the captured capital is fought when a new one cannot be paid for: a peace does not stop the countdown.
  void _fightForCapital() {
    final claim = CapitalRules.claimOf(s.state, me);
    if (claim == null || DiplomacyRules.atWar(s.state, me, claim.holder)) return;
    if (s.state.getPlayerResources(me).hasEnoughMultiple(CapitalRules.moveCost(s.state, me))) return;
    s.issue(DeclareWar(me, claim.holder));
  }

  // ---- answering --------------------------------------------------------------------

  void _answer() {
    for (final p in s.state.diplomacy.proposals.where((p) => p.to == me).toList()) {
      s.issue(Respond(me, p.from, _accepts(p)));
    }
  }

  bool _accepts(Proposal p) => _decide(p.from, p.kind, p.terms).yes;

  /// Weights of the decisive factors (in "points"; see [DiplomacyAnswer]).
  /// A rule that decides by itself counts this much for its side; a
  /// comparison of strengths counts its margin as a percentage of the larger
  /// army, so a close call is a small number.
  static const double twoFrontsWeight = 40;
  static const double sharedEnemyWeight = 40;
  static const double calmBordersWeight = 20;

  /// The margin of [lead] over [other] strengths as points: positive when
  /// [lead] is above zero. The sign is exactly the sign of [lead].
  static double _margin(double lead, double a, double b) {
    final scale = a > b ? a : b;
    return scale > 0 ? lead / scale * 100 : 0.0;
  }

  /// How the AI answers [kind] from [other], and why, in words for [other]
  /// (the one who asks), with the factors and vetoes behind it. The answer is
  /// the one [_answer] gives; the rules are those of the AI as ever, only
  /// written as numbers: the first veto or deciding rule that applies ends the
  /// check, and the sum of the factors above zero is a yes.
  DiplomacyAnswer _decide(String other, ProposalKind kind, [DealTerms? terms]) {
    final theirs = _strengthOf(other);
    final mine = _mine;
    final factors = <DiplomacyFactor>[];

    DiplomacyAnswer veto(String why, TextRef? whyRef, [String? hint, TextRef? hintRef]) => DiplomacyAnswer(
        yes: false, why: why, whyRef: whyRef, factors: factors, vetoes: [DiplomacyVeto(why, hint, whyRef, hintRef)]);

    DiplomacyAnswer conclude(String yesWhy, TextRef? yesRef, String noWhy, TextRef? noRef) {
      // What the offer carries (payment, trade, sight, guarantee) in points.
      if (terms != null) {
        factors.addAll(
            _remembers ? DealWeights.factors(terms, stock: _stock()) : DealWeights.factors(terms, scale: _paymentScale));
      }
      // Improved logic: a demand from a clearly stronger player is weighed against
      // a war with it, as a person would (paying can be cheaper than fighting).
      if (terms != null && _remembers && terms.getTotal > terms.giveTotal && theirs > DealWeights.fearFrom * mine) {
        final fear = min(DealWeights.fearMax, (theirs / max(mine, 1.0) - 1) * DealWeights.fearPoints);
        factors.add(DiplomacyFactor('Your army is stronger', fear, 'paying is cheaper than a war with you',
            const TextRef('diplomacyFactor:strongerArmy'), const TextRef('diplomacyFactor:strongerArmyHint')));
      }
      final base = factors.fold(0.0, (a, f) => a + f.value) > DiplomacyAnswer.threshold;
      if (_remembers) {
        // What the AI thinks of the one who asks is one more
        // summand (the hard reasons above stay what they are).
        final opinion = _opinion(other);
        factors.add(DiplomacyFactor(
            'Opinion of you',
            opinion.value * opinionWeight,
            '${opinion.value.round()} (${opinion.word}) x $opinionWeight',
            const TextRef('diplomacyFactor:opinionOfYou'),
            TextRef(_opinionHintKey(opinion.word), {'opinion': opinion.value.round(), 'weight': opinionWeight})));
      }
      final yes = factors.fold(0.0, (a, f) => a + f.value) > DiplomacyAnswer.threshold;
      final why = yes == base ? (yes ? yesWhy : noWhy) : (yes ? 'they think well of you' : 'they think badly of you');
      final whyRef = yes == base
          ? (yes ? yesRef : noRef)
          : TextRef(yes ? 'diplomacyWhy:thinkWell' : 'diplomacyWhy:thinkBadly');
      // A no that a payment would turn into a yes says how much (only for AIs that take payments).
      final shortfall = -factors.fold(0.0, (a, f) => a + f.value);
      final units = !yes && _remembers && profile.dealPolicy.acceptsPayments
          ? DealWeights.paymentFor(shortfall, scale: _paymentScale)
          : null;
      return DiplomacyAnswer(yes: yes, why: why, whyRef: whyRef, factors: factors, paymentUnits: units);
    }

    // Terms: which AIs take them at all, and whether it could pay what is asked.
    if (terms != null) {
      if (!profile.dealPolicy.acceptsPayments) {
        return veto('this AI makes no deals', const TextRef('diplomacyWhy:noDeals'));
      }
      if (terms.lasts && !profile.dealPolicy.acceptsLasting) {
        return veto('this AI only takes simple payments', const TextRef('diplomacyWhy:simplePaymentsOnly'));
      }
      if (terms.hasTech) {
        if (!profile.dealPolicy.acceptsLasting) {
          return veto('this computer player does not trade technologies', const TextRef('diplomacyWhy:noTechTrade'));
        }
        // The rules for a technology (read from the side of the one who asks).
        final problem = TechTradeRules.problem(s.state, other, me, terms);
        if (problem != null) return veto(problem.reason, problem.reasonRef);
      }
      final available = _stock();
      if (terms.get.entries.any((e) => e.value > (available[e.key] ?? 0))) {
        return veto('they cannot pay that', const TextRef('diplomacyWhy:cannotPay'));
      }
      final stock = s.state.getPlayerResources(me);
      if (!stock.hasEnoughMultiple({
        for (final e in terms.get.entries)
          if (e.value > 0) e.key: e.value
      })) {
        return veto('they cannot pay that', const TextRef('diplomacyWhy:cannotPay'));
      }
    }

    switch (kind) {
      case ProposalKind.peace:
        if (_holdsMyCapital(other)) return veto('you hold their capital', const TextRef('diplomacyWhy:holdCapital'));
        // Those against the same leader stop fighting each other at once, unless one of them is nearly beaten.
        if (_standsWithMe(other) && !_hardlyCounts(other)) {
          factors.add(const DiplomacyFactor('Coalition', coalitionWeight, 'you stand against the same leader',
              TextRef('diplomacyFactor:coalition'), TextRef('diplomacyFactor:sameLeader')));
          return conclude('you stand against the same leader', const TextRef('diplomacyWhy:sameLeader'), '', null);
        }
        final since = s.state.diplomacy.relation(me, other).since;
        final age = s.state.turn - since;
        if (age < 8) {
          // a war is not over after a few rounds
          return veto('the war is only $age rounds old', TextRef('diplomacyWhy:warTooYoung', {'age': age}),
              'peace is possible from round ${since + 8}', TextRef('diplomacyWhy:peaceFromRound', {'round': since + 8}));
        }
        factors.add(DiplomacyFactor('War age', 0, '$age rounds, old enough', const TextRef('diplomacyFactor:warAge'),
            TextRef('diplomacyFactor:warAgeHint', {'age': age})));
        // The coalition holds together: no peace with its leader unless this side is losing there, or another war
        // that counts ties it down.
        if (other == _rallied && !_losingToLeader() && _warWith(me).every((id) => id == other || _hardlyCounts(id))) {
          return veto('you are too far ahead: they side against you', const TextRef('diplomacyWhy:sideAgainst'));
        }
        // Losing, or fighting on two fronts: peace is welcome. Winning: not yet.
        final fronts = _warWith(me).length;
        if (fronts >= 2) {
          factors.add(DiplomacyFactor('Two-front war', twoFrontsWeight, 'they fight $fronts wars at once',
              const TextRef('diplomacyFactor:twoFrontWar'), TextRef('diplomacyFactor:twoFrontWarHint', {'wars': fronts})));
          return conclude('they fight on two fronts', const TextRef('diplomacyWhy:twoFronts'), '', null);
        }
        factors.add(const DiplomacyFactor('Two-front war', 0, 'one war only', TextRef('diplomacyFactor:twoFrontWar'),
            TextRef('diplomacyFactor:oneWarOnly')));
        if (_aheadInLand(other) && mine >= _landHold * theirs) {
          return veto('they hold more cities', const TextRef('diplomacyWhy:moreCities'));
        }
        if (_lastFoe(other)) {
          // Against the last rival a peace is only for the clearly weaker.
          if (mine >= lastFoePeaceRatio * theirs) {
            return veto('you are their last rival', const TextRef('diplomacyWhy:lastRival'));
          }
          factors.add(DiplomacyFactor('Last rival', _margin(lastFoePeaceRatio * theirs - mine, mine, theirs),
              'they are losing', const TextRef('diplomacyFactor:lastRival'), const TextRef('diplomacyFactor:losing')));
          return conclude('they are losing', const TextRef('diplomacyWhy:losing'), '', null);
        }
        factors.add(const DiplomacyFactor('Last rival', 0, 'not the last one', TextRef('diplomacyFactor:lastRival'),
            TextRef('diplomacyFactor:notLastRival')));
        final lead = 1.1 * theirs - mine;
        factors.add(DiplomacyFactor(
            'Strength: you ${_ratio(theirs, mine)}',
            _margin(lead, mine, theirs),
            lead > 0 ? 'they are not winning' : 'they are winning',
            _ratioRef(theirs, mine),
            TextRef(lead > 0 ? 'diplomacyFactor:notWinning' : 'diplomacyFactor:winning')));
        return conclude('they are not winning', const TextRef('diplomacyWhy:notWinning'), 'they are winning',
            const TextRef('diplomacyWhy:winning'));
      case ProposalKind.pact:
        if (_holdsMyCapital(other)) return veto('you hold their capital', const TextRef('diplomacyWhy:holdCapital'));
        if (!_full) return veto('this AI makes no pacts', const TextRef('diplomacyWhy:noPacts'));
        if (_traitor(other)) return veto('you left an alliance', const TextRef('diplomacyWhy:leftAlliance'));
        if (other == _rallied) {
          return veto('you are too far ahead: they side against you', const TextRef('diplomacyWhy:sideAgainst'));
        }
        if (!mem.knobs.likesPacts) return veto('their plan avoids pacts', const TextRef('diplomacyWhy:planAvoidsPacts'));
        if (_fightsMyAlly(other)) return veto('you fight their ally', const TextRef('diplomacyWhy:fightAlly'));
        // A pact would only keep me from winning.
        if (_wantsWarWith(other)) return veto('they mean to fight you', const TextRef('diplomacyWhy:meanToFight'));
        // Not with the one it is about to attack (checked in _declareWar), and
        // not from a much weaker neighbour it could simply take.
        if (_smart && theirs < 0.5 * mine && profile.aggressiveness > 0.5) {
          return veto('you are much weaker', const TextRef('diplomacyWhy:muchWeaker'));
        }
        factors.add(const DiplomacyFactor('Calm borders', calmBordersWeight, 'no hard reason against',
            TextRef('diplomacyFactor:calmBorders'), TextRef('diplomacyFactor:noHardReason')));
        return conclude('they want calm borders', const TextRef('diplomacyWhy:calmBorders'), '', null);
      case ProposalKind.alliance:
        if (!_full) return veto('this AI makes no alliances', const TextRef('diplomacyWhy:noAlliances'));
        if (profile.arsenal.watchesResearchRace && _researchLeader(other)) {
          return veto('they are in the research race', const TextRef('diplomacyWhy:researchRace'));
        }
        if (_traitor(other)) return veto('you left an alliance', const TextRef('diplomacyWhy:leftAlliance'));
        if (other == _rallied) {
          return veto('you are too far ahead: they side against you', const TextRef('diplomacyWhy:sideAgainst'));
        }
        // Those who stand against the same leader ally, whatever their plans say.
        if (_standsWithMe(other)) {
          factors.add(const DiplomacyFactor('Coalition', coalitionWeight, 'you stand against the same leader',
              TextRef('diplomacyFactor:coalition'), TextRef('diplomacyFactor:sameLeader')));
          return conclude('you stand against the same leader', const TextRef('diplomacyWhy:sameLeader'), '', null);
        }
        if (!mem.knobs.likesAlliances) {
          return veto('their plan avoids alliances', const TextRef('diplomacyWhy:planAvoidsAlliances'));
        }
        if (_wantsWarWith(other)) return veto('they mean to fight you', const TextRef('diplomacyWhy:meanToFight'));
        if (_sharedEnemy(me, other)) {
          factors.add(const DiplomacyFactor('Shared enemy', sharedEnemyWeight, 'you fight the same player',
              TextRef('diplomacyFactor:sharedEnemy'), TextRef('diplomacyFactor:sharedEnemyHint')));
          return conclude('you share an enemy', const TextRef('diplomacyWhy:sharedEnemy'), '', null);
        }
        factors.add(const DiplomacyFactor('Shared enemy', 0, 'none', TextRef('diplomacyFactor:sharedEnemy'),
            TextRef('diplomacyFactor:noSharedEnemy')));
        // Without a common enemy: only with someone clearly stronger.
        final lead = theirs - 1.2 * mine;
        factors.add(DiplomacyFactor(
            'Strength: you ${_ratio(theirs, mine)}',
            _margin(lead, mine, theirs),
            lead > 0 ? 'you are clearly stronger' : 'not clearly stronger',
            _ratioRef(theirs, mine),
            TextRef(lead > 0 ? 'diplomacyFactor:clearlyStronger' : 'diplomacyFactor:notClearlyStronger')));
        return conclude('you are clearly stronger', const TextRef('diplomacyWhy:clearlyStronger'),
            'no shared enemy, and you are not clearly stronger', const TextRef('diplomacyWhy:noSharedEnemyNotStronger'));
      case ProposalKind.deal:
        // A deal stands on what it carries and on what they think of you; a
        // traitor or somebody they mean to fight gets none.
        if (_traitor(other)) return veto('you left an alliance', const TextRef('diplomacyWhy:leftAlliance'));
        if (other == _rallied) {
          return veto('you are too far ahead: they side against you', const TextRef('diplomacyWhy:sideAgainst'));
        }
        if (_wantsWarWith(other)) return veto('they mean to fight you', const TextRef('diplomacyWhy:meanToFight'));
        // A guarantee keeps the troops two tiles off the border: the staging of this AI does not know that yet (it would break its
        // own promise and give the other side a cause for war).
        if (terms != null && terms.guarantee) {
          return veto('they cannot yet keep their troops off your border', const TextRef('diplomacyWhy:noGuarantee'));
        }
        // Improved logic: no technology for a rival that is stronger already or
        // runs away with the game; an edge is not for sale to them.
        if (terms != null && terms.techGet != null && _remembers && (theirs > techGuardRatio * mine || _runaway(other))) {
          return veto('they will not arm a stronger rival', const TextRef('diplomacyWhy:noArming'));
        }
        return conclude(
            'the deal is worth it to them',
            const TextRef('diplomacyWhy:dealWorthIt'),
            terms != null && terms.hasTech
                ? 'price too low: the technology is worth more to them'
                : 'the deal is not worth it to them',
            TextRef(terms != null && terms.hasTech ? 'diplomacyWhy:techPriceTooLow' : 'diplomacyWhy:dealNotWorthIt'));
    }
  }

  /// "1.4x" of the asker's strength [theirs] to the AI's [mine], for a label.
  static String _ratio(double asker, double ai) => ai > 0 ? '${(asker / ai).toStringAsFixed(1)}x' : 'unarmed';

  /// The key and values of the label "Strength: you ${_ratio(asker, ai)}".
  static TextRef _ratioRef(double asker, double ai) => ai > 0
      ? TextRef('diplomacyFactor:strengthRatio', {'ratio': (asker / ai).toStringAsFixed(1)})
      : const TextRef('diplomacyFactor:strengthUnarmed');

  /// The key of the hint "Opinion of you", one for each [DiplomacyOpinion.word].
  static String _opinionHintKey(String word) => switch (word) {
        'hostile' => 'diplomacyFactor:opinionHostile',
        'unfriendly' => 'diplomacyFactor:opinionUnfriendly',
        'neutral' => 'diplomacyFactor:opinionNeutral',
        'friendly' => 'diplomacyFactor:opinionFriendly',
        _ => 'diplomacyFactor:opinionDevoted',
      };

  /// What the AI [ai] would answer if [from] offered [kind] now: the same
  /// decision it makes at the end of the round (it does not use chance), with
  /// a reason in words for [from]. [memory] is the AI's own (its doctrine's
  /// dials); without it the neutral dials are assumed.
  static DiplomacyAnswer prognosis(GameState state, String ai, String from, ProposalKind kind,
      {AiProfile profile = AiProfile.balanced, AiMemory? memory, DealTerms? terms}) {
    final mem = memory ?? AiMemory();
    final knobs = mem.knobs;
    final effective = profile.copyWith(
      aggressiveness: (profile.aggressiveness + 0.4 * knobs.aggression).clamp(0.05, 1.0),
      caution: (profile.caution + 0.4 * knobs.caution).clamp(0.05, 1.0),
    );
    // A question of the player leaves no trace in what the AI keeps.
    final made = mem.warPlanTurn, target = mem.warPlanTarget;
    final answer = DiplomacyModule(AgentSession(state, ai), mem, effective)._decide(from, kind, terms);
    mem.warPlanTurn = made;
    mem.warPlanTarget = target;
    return answer;
  }

  // ---- peace --------------------------------------------------------------------------

  /// How much stronger (improved logic) a player must be to refuse a stalemate peace.
  static const pressOnRatio = 1.5;

  /// Next logic: a war in which I hold clearly more cities than [other] is
  /// being won, even with armies of about the same size. A peace then only
  /// gives the rival time to rebuild and take the cities back; it ends the
  /// war only if I am losing it ([landHoldRatio]).
  bool _aheadInLand(String other) {
    if (!profile.has(AiLevels.playsToWin) || !AiExperiment.on('holdLead')) return false;
    return _cityCount(me) >= landLeadRatio * _cityCount(other) && _cityCount(me) >= _cityCount(other) + 3;
  }

  /// [other] holds the most cities of all and clearly more than this AI:
  /// it runs away with the game.
  bool _runaway(String other) => _runsAwayFrom(other, me);

  /// [leader] holds the most cities of all and clearly more than [other].
  bool _runsAwayFrom(String leader, String other) {
    if (!_outgrows(leader, other)) return false;
    final theirs = _cityCount(leader);
    return s.state.activePlayerIds.every((id) => id == leader || _cityCount(id) <= theirs);
  }

  bool _outgrows(String leader, String other) {
    final theirs = _cityCount(leader), mine = _cityCount(other);
    return theirs >= 1.3 * mine && theirs >= mine + 3;
  }

  /// No technology is sold to a player whose army is
  /// more than this times its own.
  static const double techGuardRatio = 1.2;

  /// How many more cities (as a ratio) count as a lead in land.
  static const landLeadRatio = 1.3;

  /// With such a lead, peace is refused while the army is at least this share
  /// of the rival's.
  static const landHoldRatio = 0.6;

  double get _landHold => landHoldRatio;

  /// Improved logic ('lastFoe'): against the last rival in the game a peace never
  /// ends anything. Both sides only grow their towers in it, and the war
  /// starts again thirty rounds later against higher walls. So against the
  /// last rival a peace is offered only when losing, and accepted only when
  /// clearly weaker ([lastFoePeaceRatio]).
  bool _lastFoe(String other) {
    if (!profile.has(AiLevels.playsToWin) || !AiExperiment.on('lastFoe')) return false;
    final outsiders = _outsiders();
    return outsiders.length == 1 && outsiders.first == other;
  }

  /// Against the last rival, peace is accepted only below this share of its strength.
  static const lastFoePeaceRatio = 0.8;

  void _makePeace() {
    for (final enemy in _warWith(me)) {
      // The coalition comes first: peace with whoever else keeps this army from the leader, once it has an ally or the
      // enemy trails that leader too.
      final target = _rallied;
      if (target != null &&
          enemy != target &&
          !_hardlyCounts(enemy) &&
          (_standsWithMe(enemy) || _partners().isNotEmpty)) {
        _propose(enemy, ProposalKind.peace);
        continue;
      }
      final since = s.state.diplomacy.relation(me, enemy).since;
      final duration = s.state.turn - since;
      // The war on the leader is judged by everybody who stands against it, not by one army.
      final losing = enemy == target ? _losingToLeader() : _strengthOf(enemy) > 1.3 * _mine;
      // Improved logic: a long war is no reason for peace while clearly stronger;
      // the war goes on until it is won.
      // With fog of war the rival is guessed at least
      // as strong as I am, so "clearly stronger" never held and every war
      // looked like a stalemate after 80 rounds; what was seen of it counts
      // instead, and a stalemate peace is offered seldom, not every few rounds.
      final theirs = s.state.fogOfWar ? _seenStrength(enemy) : _strengthOf(enemy);
      final stronger = profile.has(AiLevels.playsToWin) && AiExperiment.on('pressOn') && _mine > pressOnRatio * theirs;
      final stalemate = duration > 80 && !stronger && !_aheadInLand(enemy) && !_lastFoe(enemy) && enemy != _rallied;
      if (!(losing && duration >= 8) && !stalemate) continue;
      _propose(enemy, ProposalKind.peace,
          terms: _tribute(), cooldown: !(losing && duration >= 8) ? stalemateCooldown : _cooldown);
    }
  }

  /// An army that a third country shuts off from its war: asks that country for the right of passage, or else offers
  /// the enemy peace (see [IdleArmy]).
  void _freeTheArmy() {
    if (s.state.turn < 40 || !_due(freeArmyRounds)) return;
    final view = AiView(s.state, me);
    final through = IdleArmy.passageFrom(view, mem, profile);
    if (through != null) {
      _propose(through, ProposalKind.deal,
          terms: const DealTerms(passage: true, rounds: DealRules.passageRounds), cooldown: DealRules.passageRounds + 2);
    }
    for (final enemy in IdleArmy.shutByPeace(view, mem, profile)) {
      if (enemy == _rallied) continue;
      _propose(enemy, ProposalKind.peace, terms: _tribute(), cooldown: stalemateCooldown);
    }
  }

  // ---- deals --------------------------------------------------------------------------

  /// A small payment that goes with an offer of peace from a
  /// losing AI (a tribute), or null. Only for levels that offer deals.
  DealTerms? _tribute() {
    if (!_remembers || !profile.dealPolicy.offers) return null;
    final stock = _stock();
    final type = DealWeights.richest(stock);
    final amount =
        ((stock[type] ?? 0) * DealWeights.tributeShare).floor().clamp(0, DealRules.paymentCap(s.state, me, type));
    if (amount < DealWeights.tributeMin) return null;
    return DealTerms(give: {type: amount});
  }

  /// What payments are worth to this AI (see [DealWeights.paymentScale]): by
  /// its stores if it holds opinions, else every unit alike.
  double get _paymentScale {
    if (!_remembers) return 1;
    return DealWeights.paymentScale(_stock().values.fold(0, (a, b) => a + b));
  }

  Map<ResourceType, int> _stock() {
    final r = s.state.getPlayerResources(me);
    final reserve = AiPlan.agiReserve(AiView(s.state, me), profile);
    return {for (final t in ResourceType.values) t: max(0, r.getAmount(t) - (reserve[t] ?? 0))};
  }

  /// Offers of its own (levels that offer deals): a
  /// technology it lacks first, else what a trader would offer
  /// ([_offerDealsLikeATrader]). Everything it weighs is in [DealWeights].
  void _offerDeals() {
    if (!_remembers || !profile.dealPolicy.offers || s.state.turn < 10) return;
    if (_offerTechnology()) return;
    _offerDealsLikeATrader();
  }

  /// Improved logic: offers that a player who looks after its own
  /// interests would make, at most one a round and one to each player every
  /// [DealWeights.offerEvery] rounds, the most useful first:
  /// - shared sight with whoever fights the same enemy (or is an ally): both
  ///   see the enemy's army coming;
  /// - a trade of a surplus for what it is short of, sized to its stores,
  ///   with anybody it does not dislike;
  /// - from a much weaker player, a tribute of what it is short of;
  /// - when it is very short of something, buying it once for a surplus, at
  ///   a premium.

  void _offerDealsLikeATrader() {
    final state = s.state;
    final stock = _stock();
    final give = DealWeights.richest(stock);
    final need =
        ResourceType.values.where((t) => t != give).reduce((a, b) => (stock[a] ?? 0) <= (stock[b] ?? 0) ? a : b);
    final surplus = stock[give] ?? 0, short = stock[need] ?? 0;
    final others = [
      for (final id in state.activePlayerIds)
        if (id != me && state.diplomacy.status(me, id) != DiplomaticStatus.war && !_traitor(id)) id,
    ]..sortSame((a, b) {
        final byOpinion = _opinion(b).value.round().compareTo(_opinion(a).value.round());
        return byOpinion != 0 ? byOpinion : a.compareTo(b);
      });
    for (final id in others) {
      if (state.diplomacy.proposals.any((p) => p.from == me && p.to == id)) continue;
      if (_preparingWar(id)) continue;
      final opinion = _opinion(id).value;
      if (opinion < DealWeights.dislike) continue;
      final running = state.diplomacy.deals.where((d) => d.involves(me) && d.involves(id)).toList();
      DealTerms? terms;
      final ally = state.diplomacy.alliesOf(me).contains(id);
      if (!running.any((d) => d.terms.sight) && (ally || _sharedEnemy(me, id))) {
        terms = const DealTerms(sight: true, rounds: DealWeights.sightRounds);
      } else if (_strengthOf(id) * DealWeights.demandFrom < _mine) {
        // Much stronger: a tribute of what it is short of, the way a strong
        // neighbour asks (the other weighs it against a war).
        terms = DealTerms(get: {need: max(DealWeights.demandAmount, (surplus * DealWeights.sizeShare).round())});
      } else if (!running.any((d) => d.terms.hasTrade) &&
          surplus >= DealWeights.tradeSurplus &&
          short * DealWeights.tradeImbalance < surplus) {
        // Both sides move the same amount: it must fit the cap of each giver.
        final top = min(DealRules.tradeCap(state, me, give), DealRules.tradeCap(state, id, need));
        final amount = (surplus * DealWeights.tradeShare)
            .round()
            .clamp(DealWeights.tradeAmount, max(DealWeights.tradeAmount, top))
            .toInt();
        terms = DealTerms(rounds: DealWeights.traderRounds).withTrade(give, amount, need, amount);
      }
      if (terms == null && short < DealWeights.buyBelow && surplus >= DealWeights.tradeSurplus) {
        final want = max(DealWeights.buyAmount, (surplus * DealWeights.sizeShare).round());
        final pay = (want * DealWeights.buyPremium).round().clamp(1, DealRules.paymentCap(state, me, give));
        if (pay * 2 <= surplus) terms = DealTerms(give: {give: pay}, get: {need: want});
      }
      if (terms != null && _propose(id, ProposalKind.deal, terms: terms, cooldown: DealWeights.offerEvery)) return;
    }
  }

  // ---- technologies ------------------------------------------------------------------------

  /// It buys a technology it sees a player it thinks well of
  /// has and it lacks, for resources (see [TechTradeRules] for what may
  /// change hands, and [DealWeights] for the price). One offer at most, to
  /// the best liked first; a no is not asked again for [DealWeights.techOfferEvery]
  /// rounds. True if an offer was sent.
  bool _offerTechnology() {
    final state = s.state;
    if (state.turn < DealWeights.techOfferFrom || !ResearchRules.hasLibrary(state, me)) return false;
    final mine = state.researchOf(me);
    final visible = EraRules.visibleRivals(state, me);
    final others = [
      for (final id in state.activePlayerIds)
        if (id != me &&
            id != _rallied &&
            visible.contains(id) &&
            state.diplomacy.status(me, id) != DiplomaticStatus.war &&
            !_traitor(id) &&
            _opinion(id).value >= DealWeights.techFriendOpinion)
          id,
    ]..sortSame((a, b) {
        final byOpinion = _opinion(b).value.round().compareTo(_opinion(a).value.round());
        return byOpinion != 0 ? byOpinion : a.compareTo(b);
      });
    for (final id in others) {
      if (state.diplomacy.proposals.any((p) => p.from == me && p.to == id)) continue;
      // The dearest technology it can pay for (the tree's order breaks ties).
      Technology? best;
      Map<ResourceType, int>? bestPay;
      for (final t in TechTree.standard.technologies) {
        if (mine.completed.contains(t.id) || !state.researchOf(id).completed.contains(t.id)) continue;
        if (TechTradeRules.problem(state, me, id, DealTerms(techGet: t.id)) != null) continue;
        final pay = _techPayment((EraRules.valueOf(t) * DealWeights.techBuyPrice).ceil(), id);
        if (pay == null) continue;
        if (best == null || EraRules.valueOf(t) > EraRules.valueOf(best)) {
          best = t;
          bestPay = pay;
        }
      }
      if (best == null || bestPay == null) continue;
      if (_propose(id, ProposalKind.deal,
          terms: DealTerms(techGet: best.id, give: bestPay), cooldown: DealWeights.techOfferEvery)) {
        return true;
      }
    }
    return false;
  }

  /// [total] units of payment from my stores (the fullest first, never more
  /// than [DealWeights.techPayShare] of one or what the rules cap), or null
  /// when they do not cover it.
  Map<ResourceType, int>? _techPayment(int total, String other) {
    final stock = _stock();
    final order = ResourceType.values.toList()
      ..sortSame((a, b) {
        final c = (stock[b] ?? 0).compareTo(stock[a] ?? 0);
        return c != 0 ? c : a.index.compareTo(b.index);
      });
    var left = total;
    final pay = <ResourceType, int>{};
    for (final t in order) {
      if (left <= 0) break;
      final most = min(DealRules.paymentCap(s.state, me, t), ((stock[t] ?? 0) * DealWeights.techPayShare).floor());
      if (most <= 0) continue;
      final part = min(left, most);
      pay[t] = part;
      left -= part;
    }
    return left > 0 ? null : pay;
  }

  // ---- pacts and alliances -------------------------------------------------------------

  void _offerPactsAndAlliances() {
    final state = s.state;
    // Not in the first rounds, and one pact at a time: no spam of offers.
    if (state.turn < 10) return;
    // Those who stand against the same leader come first.
    if (_offerCoalitionAlliance()) return;
    final hasPact =
        state.playerManager.playerIds.any((id) => id != me && state.diplomacy.status(me, id) == DiplomaticStatus.pact);
    final openOffers = state.diplomacy.proposals.where((p) => p.from == me).length;
    final others = [
      for (final id in state.playerManager.playerIds)
        if (id != me && !state.isEliminated(id) && !_traitor(id)) id,
    ];
    final v = AiView(state, me, planning: true);
    // Nearest first: neighbours are who a pact is for.
    // Worked out once per player, not once per comparison.
    final distances = <String, int>{};
    int distance(String id) => distances[id] ??= v.cityDistanceTo(id) ?? 1000;
    // Those it thinks best of first, then the nearest. Without opinions the
    // nearest first; with them that order settles every pair, so the distance
    // is asked only for players it thinks equally well of.
    if (_remembers) {
      // The opinions once per player, like the distances (nothing is issued while sorting).
      final liked = <String, int>{};
      int liking(String id) => liked[id] ??= _opinion(id).value.round();
      others.sortSame((a, b) {
        final byOpinion = liking(b).compareTo(liking(a));
        if (byOpinion != 0) return byOpinion;
        final byDistance = distance(a).compareTo(distance(b));
        return byDistance != 0 ? byDistance : a.compareTo(b);
      });
    } else {
      others.sortSame((a, b) => distance(a).compareTo(distance(b)));
    }

    // Alliance with someone who fights my enemy too.
    for (final id in others.where((id) => mem.knobs.offersAlliances && !_wantsWarWith(id))) {
      if (profile.arsenal.watchesResearchRace && _researchLeader(id)) continue;
      final status = state.diplomacy.status(me, id);
      if (status != DiplomaticStatus.peace && status != DiplomaticStatus.pact) continue;
      if (_sharedEnemy(me, id) && (!_smart || _strengthOf(id) >= 0.6 * _mine)) {
        if (_propose(id, ProposalKind.alliance)) return;
      }
    }
    // Improved logic: with three or more players, without an ally of my own, I
    // offer an alliance to the nearest neighbour I do not mean to attack,
    // before the others ally against me.
    if (profile.coordination == Coordination.full && AiExperiment.on('allyFirst') && _smart && _allyFirst(others)) return;
    // A pact with the nearest neighbour who is a danger (strong), when it has
    // no pact yet and I am busy at war elsewhere or wary.
    if (hasPact || openOffers >= 2) return;
    final busy = _warWith(me).isNotEmpty;
    for (final id in others.where((id) => mem.knobs.offersPacts && !_wantsWarWith(id) && !_fightsMyAlly(id))) {
      if (state.diplomacy.status(me, id) != DiplomaticStatus.peace) continue;
      final strong = _strengthOf(id) >= 0.8 * _mine;
      if (!(busy || strong) || !strong && !busy) continue;
      // A pact with someone I want to attack would only tie my hands.
      if (_smart && id == _planTarget()) continue;
      if (_propose(id, ProposalKind.pact)) return;
    }
  }

  // ---- betrayal ---------------------------------------------------------------------------

  /// Smart: the game ends when only one alliance is left, so a win alone has
  /// to be prepared while someone outside is still in. When those outside are
  /// nearly beaten, an ally is the last real rival and I am clearly stronger,
  /// I leave the alliance (peace; war is the next step).
  void _betrayIfWinning() {
    final state = s.state;
    final allies = state.diplomacy.alliesOf(me);
    if (allies.isEmpty) return;
    final outsiders = [
      for (final id in state.activePlayerIds)
        if (id != me && !allies.contains(id)) id,
    ];
    if (outsiders.isEmpty) return; // the alliance has won already
    final outsideStrength = outsiders.map(_strengthOf).fold(0.0, (a, b) => a > b ? a : b);
    final strongestAlly = allies.map(_strengthOf).fold(0.0, (a, b) => a > b ? a : b);
    if (outsideStrength > 0.4 * _mine || _mine < 1.6 * strongestAlly) return;
    // A betrayal costs reputation with everybody; with a
    // reputation that would sink this low the AI keeps its word.
    if (_remembers &&
        DiplomacyOpinion.reputationOf(state, me, memory: profile.diplomacyMemory) +
                IncidentKind.allianceLeft.repWeight <=
            betrayalReputationFloor) {
      return;
    }
    s.issue(LeaveAlliance(me)); // fails while the alliance is still binding
  }

  /// See [_offerPactsAndAlliances]. [others] are sorted nearest first. True
  /// if an offer was sent.
  bool _allyFirst(List<String> others) {
    final state = s.state;
    if (state.turn < allyFirstFrom || state.activePlayerIds.length < 3) return false;
    if (state.diplomacy.alliesOf(me).isNotEmpty) return false;
    final target = _planTarget();
    for (final id in others) {
      if (id == target || _wantsWarWith(id) || _fightsMyAlly(id)) continue;
      if (profile.arsenal.watchesResearchRace && _researchLeader(id)) continue;
      final status = state.diplomacy.status(me, id);
      if (status != DiplomaticStatus.peace && status != DiplomaticStatus.pact) continue;
      if (_strengthOf(id) < 0.6 * _mine) continue;
      return _propose(id, ProposalKind.alliance);
    }
    return false;
  }

  static const allyFirstFrom = 20;

  // ---- the coalition against a leader ---------------------------------------------------------
  // Nothing but the computer players' own play: who sees the same runaway offers the others an alliance, and with one
  // goes to war against it. The alliance is there for everybody to see before the war comes.

  /// No coalition before this round (the first cities decide nothing yet).
  static const int coalitionFrom = 40;

  /// Rounds an alliance against the leader has to stand (and be seen) before it brings war.
  static const int coalitionNotice = 5;

  /// How far a runaway must be ahead of every other player, not only of this one: two players who are both far ahead
  /// are a race. The share keeps a couple of cities from being enough where everybody holds many.
  static const int runnerUpLead = 2;
  static const double runnerUpRatio = 1.25;

  /// Once it stands against a leader it goes on while that one keeps this much of its lead over it: less than it takes
  /// to begin, so that a city that changes hands does not end and renew it every few rounds.
  static const double holdRatio = 1.15;
  static const int holdCities = 2;

  /// How much an offer of an alliance from somebody who trails the same leader weighs (in "points").
  static const double coalitionWeight = 40;

  /// The share of the leader's army that those who stand together must reach before they go to war with it.
  static const double coalitionEdge = 1.0;

  /// It gives the war on the leader up only when the leader's army is more than this times that of all who stand
  /// together...
  static const double coalitionLosing = 1.3;

  /// ...or when its own army has shrunk below this share of the leader's. It goes to that war only with
  /// [coalitionJoinShare] or more, so that it does not go back and forth.
  static const double coalitionLeaveShare = 0.25, coalitionJoinShare = 0.4;

  /// The leader this AI stands against now, or null: the one it already stands against while that one stays ahead,
  /// else a new runaway.
  String? get _rallied {
    if (!profile.coalitions) return null;
    final state = _sync();
    if (!_ralliedKnown) {
      _ralliedKnown = true;
      _ralliedKept = null;
      if (state.turn >= coalitionFrom && state.activePlayerIds.length >= 3) {
        final kept = mem.standsAgainst?.$1;
        if (kept != null && _staysAhead(kept)) {
          _ralliedKept = kept;
        } else {
          for (final id in _outsiders()) {
            if (!_beginsAgainst(id)) continue;
            _ralliedKept = id;
            break;
          }
        }
      }
    }
    return _ralliedKept;
  }

  /// Whether [id] is a runaway to stand against from now on. Not against a friend: friendship is one way for a leader
  /// to keep others out of a coalition.
  bool _beginsAgainst(String id) {
    if (!_runaway(id)) return false;
    final theirs = _cityCount(id);
    for (final other in s.state.activePlayerIds) {
      if (other == id) continue;
      final cities = _cityCount(other);
      if (theirs < cities + runnerUpLead || theirs < runnerUpRatio * cities) return false;
    }
    return !_remembers || _opinion(id).value < DiplomacyOpinion.friendly;
  }

  /// Whether the leader it stands against still is one: in the game, not its ally, first and well ahead of it.
  bool _staysAhead(String id) {
    if (!_outsiders().contains(id)) return false;
    final theirs = _cityCount(id), mine = _cityCount(me);
    if (theirs < holdRatio * mine || theirs < mine + holdCities) return false;
    return s.state.activePlayerIds.every((other) => other == id || _cityCount(other) < theirs);
  }

  /// Remembers whom it stands against and since when.
  void _noteLeader() {
    final target = _rallied;
    if (target == null) {
      mem.standsAgainst = null;
    } else if (mem.standsAgainst?.$1 != target) {
      mem.standsAgainst = (target, s.state.turn);
    }
  }

  /// Since which round it stands against [target].
  int _ralliedSince(String target) => mem.standsAgainst?.$1 == target ? mem.standsAgainst!.$2 : s.state.turn;

  /// Whether [id] trails the leader this AI stands against as far as it takes to be on its side.
  bool _standsWithMe(String id) {
    final target = _rallied;
    return target != null &&
        id != me &&
        id != target &&
        _outgrows(target, id) &&
        s.state.diplomacy.status(id, target) != DiplomaticStatus.alliance;
  }

  /// Who stands with it against its leader: its allies (but not one who is the leader's ally too).
  List<String> _partners() {
    final target = _rallied;
    if (target == null) return const [];
    final d = s.state.diplomacy;
    return [
      for (final id in d.alliesOf(me))
        if (id != target && !s.state.isEliminated(id) && d.status(id, target) != DiplomaticStatus.alliance) id,
    ];
  }

  /// The army of this AI and of everybody who stands with it.
  double _together() => _partners().map(_strengthOf).fold(_mine, (a, b) => a + b);

  /// Whether the war on the leader is not worth going on with (only asked while it stands against one).
  bool _losingToLeader() {
    final theirs = _strengthOf(_rallied!);
    return theirs > coalitionLosing * _together() || _mine < coalitionLeaveShare * theirs;
  }

  /// Whether it starts no other war of its own: it has just turned against a leader, and others may still join, or
  /// somebody stands with it. One that went for a neighbour meanwhile would fight its own future partner.
  bool _keepsArmyForLeader() {
    final target = _rallied;
    if (target == null) return false;
    return s.state.turn - _ralliedSince(target) < coalitionNotice || _partners().isNotEmpty;
  }

  /// A war that does not tie down an army: the enemy has a quarter of this strength or less, or (where the whole map is
  /// known) no city left.
  bool _hardlyCounts(String id) => _strengthOf(id) * 4 <= _mine || !s.state.fogOfWar && _cityCount(id) == 0;

  /// An alliance with another who trails the same leader, computer or human. True if an offer was sent.
  bool _offerCoalitionAlliance() {
    final state = s.state;
    if (_rallied == null) return false;
    for (final id in state.activePlayerIds) {
      if (!_standsWithMe(id) || _traitor(id)) continue;
      final status = state.diplomacy.status(me, id);
      if (status != DiplomaticStatus.peace && status != DiplomaticStatus.pact) continue;
      if (_propose(id, ProposalKind.alliance)) return true;
    }
    return false;
  }

  /// The leader, when this AI has an ally against it whose alliance has stood long enough to be seen, its own army is
  /// worth sending and together they are not the weaker.
  String? _coalitionWarTarget() {
    final target = _rallied;
    if (target == null) return null;
    final state = s.state;
    if (state.turn - _ralliedSince(target) < coalitionNotice) return null;
    if (state.diplomacy.status(me, target) != DiplomaticStatus.peace) return null;
    final seen = _partners().any((id) => state.turn - state.diplomacy.relation(me, id).since >= coalitionNotice);
    final theirs = _strengthOf(target);
    if (!seen || _mine < coalitionJoinShare * theirs) return null;
    return _together() >= coalitionEdge * theirs ? target : null;
  }

  // ---- war ----------------------------------------------------------------------------------

  /// Whether my army stands with no enemy in reach (see [IdleArmy]).
  bool get _idle => _idleKnown ??= IdleArmy.idle(AiView(s.state, me), mem, profile);
  bool? _idleKnown;

  /// The neighbour the idle army would be sent against, worked out once a turn.
  String? _idleTarget() {
    if (_idleTargetKnown) return _idleTargetCache;
    _idleTargetKnown = true;
    if (s.state.turn >= 40 && _idle) {
      // Not against one who stands against the same leader: that one is a partner, not a target.
      _idleTargetCache = IdleArmy.warTarget(AiView(s.state, me), mem, _mine,
          (id) => _standsWithMe(id) && !_hardlyCounts(id) ? double.infinity : _armyOf(id));
    }
    return _idleTargetCache;
  }

  String? _idleTargetCache;
  bool _idleTargetKnown = false;

  String? _planTargetCache;
  bool _planTargetKnown = false;

  /// Rounds the war target of [_planTarget] is kept, and between two looks for a way out of a dead end (a right of
  /// passage or a peace for a shut-in army); 'lightRhythm'.
  static const warPlanRounds = 4;
  static const freeArmyRounds = 4;

  bool get _light => AiExperiment.lightRhythm(me, fog: s.state.fogOfWar);

  /// Whether this is this player's round for what it looks at every [every] rounds only. The players take turns, so
  /// that one round does not hold the work of all of them.
  bool _due(int every) {
    if (!_light) return true;
    var seat = 0;
    for (final id in s.state.playerManager.playerIds) {
      if (id == me) break;
      seat++;
    }
    return (s.state.turn + seat) % every == 0;
  }

  /// The player the AI would attack now (the same plan it uses to fight).
  String? _planTarget() {
    if (_planTargetKnown) return _planTargetCache;
    _planTargetKnown = true;
    final turn = s.state.turn;
    // The pass is a whole plan over every possible opponent, and its target
    // seldom changes from one round to the next. It is worked out anew in every
    // round in which [_declareWar] looks (the even ones), and the round after
    // goes by that answer.
    // The pass also writes into the memory the country's own plan reads (the
    // threat level, the reaction times, the phase, the campaign, the strengths
    // seen), so in the rounds it is left out that plan goes without it.
    // With 'lightRhythm' in every [warPlanRounds]th round only.
    final every = _light ? warPlanRounds : 2;
    final keep = turn % every != 0 && !AiExperiment.eachRound.contains(me) && AiExperiment.on('keepWarPlan');
    final since = turn - (mem.warPlanTurn ?? turn - every);
    if (keep && since > 0 && since < every) return _planTargetCache = mem.warPlanTarget;
    final plan = AiPlan.decide(AiView(s.state, me, planning: true), mem, profile);
    _planTargetCache = plan.phase == AiPhase.attack ? plan.targetOwner : null;
    mem.warPlanTurn = turn;
    mem.warPlanTarget = _planTargetCache;
    return _planTargetCache;
  }

  void _declareWar() {
    // The plan is dear to work out: look at it every other round.
    if (s.state.turn < 40 || s.state.turn % 2 != 0) return;
    // One war at a time; a smart AI opens a second front only when far ahead.
    final atWar = _warWith(me);
    if (atWar.isNotEmpty) mem.lastWarTurn = s.state.turn;
    // Standing against a leader it starts no war but the one on that leader, and a war with somebody who hardly counts
    // any more does not keep it from that one.
    final forLeader = _keepsArmyForLeader();
    final busy = forLeader ? !atWar.every(_hardlyCounts) : atWar.isNotEmpty;
    // A war with no enemy in reach is no reason to wait: the army is free for another.
    final stuck = atWar.isNotEmpty && _idle;
    if (busy && !stuck && !(_smart && atWar.length < 2 && _mine > 3 * _otherMax())) return;
    // Improved logic: an ally's war comes before opening a new front.
    final target = stuck
        ? (forLeader ? _coalitionWarTarget() : null) ?? _idleTarget()
        : forLeader
            ? _coalitionWarTarget()
            : _allyWarTarget() ??
                _planTarget() ??
                _targetFromBoredom() ??
                _revengeTarget() ??
                targetWhenTheChanceComes() ??
                _idleTarget();
    if (target == null || atWar.contains(target) || _standsWithMe(target) && !_hardlyCounts(target)) return;
    // No war on a friend, unless it is the last one left.
    if (_remembers && _opinion(target).value >= DiplomacyOpinion.friendly && _outsiders().length > 1) {
      return;
    }
    if (_smart && s.state.diplomacy.alliesOf(me).contains(target)) return;
    if (_inTruce(target)) return;
    if (_remembers && _breaksFreshTreaty(target)) return;
    if (_remembers && !_dealsEnded(target)) return;
    s.issue(DeclareWar(me, target));
  }

  /// Improved logic: a war inside a fresh peace treaty is a broken
  /// treaty in everybody's eyes; without a reason (they took a city or stood
  /// on its land) it waits until the treaty has run out, unless it is the
  /// last rival left.
  bool _breaksFreshTreaty(String target) =>
      DiplomacyRules.breaksTreaty(s.state, me, target) &&
      !DiplomacyRules.hasCause(s.state, me, target) &&
      !_lastFoe(target);

  /// Improved logic: no new deals with whom it means to attack, nor
  /// soon after it ended the deals with them.
  bool _preparingWar(String id) {
    if (!_remembers) return false;
    final ended = mem.dealsEndedFor[id];
    return _wantsWarWith(id) || ended != null && s.state.turn - ended < 3 * endFirstRounds;
  }

  /// Rounds between ending the deals with a player and the war on it.
  static const int endFirstRounds = 4;

  /// Improved logic: a war ends every deal with the target, and a deal
  /// broken by a war is a broken treaty. A player who means to attack ends
  /// its deals first (a small slight, no betrayal) and declares war a few
  /// rounds later. True when no deal with [target] is left and the wait is over.
  bool _dealsEnded(String target) {
    final running = s.state.diplomacy.deals.any((d) => d.involves(me) && d.involves(target));
    if (running) {
      if (s.issue(EndDeal(me, target)).ok) mem.dealsEndedFor[target] = s.state.turn;
      return false;
    }
    final ended = mem.dealsEndedFor[target];
    return ended == null || s.state.turn - ended >= endFirstRounds;
  }

  /// The player it thinks worst of (at or below
  /// [DiplomacyOpinion.hostile]) whom it can take on at a smaller edge than
  /// the usual 1.2: the more it dislikes them, the smaller, down to an even
  /// match. Null when nobody is that hated.
  String? _revengeTarget() {
    if (!_remembers) return null;
    String? best;
    var bestValue = DiplomacyOpinion.hostile;
    for (final id in _outsiders()) {
      if (s.state.diplomacy.status(me, id) != DiplomaticStatus.peace) continue;
      final opinion = _opinion(id).value;
      if (opinion > bestValue) continue;
      final edge =
          ((-opinion + DiplomacyOpinion.hostile) / (100 + DiplomacyOpinion.hostile)).clamp(0.0, 1.0) * revengeEdge;
      if (_mine <= 0 || _mine < (1.2 - edge) * _strengthOf(id)) continue;
      if (best == null || opinion < bestValue) {
        best = id;
        bestValue = opinion;
      }
    }
    return best;
  }

  /// Improved logic: a peace that ended a war is kept for [truceRounds] to
  /// build up (more army, towers, research) for one decisive campaign, instead
  /// of declaring war again two rounds later. Broken early only when I am
  /// clearly the stronger.
  bool _inTruce(String target) {
    if (!profile.has(AiLevels.playsToWin) || !AiExperiment.on('truce')) return false;
    final relation = s.state.diplomacy.relation(me, target);
    if (relation.status != DiplomaticStatus.peace) return false;
    if (mem.lastWarTurn == 0) return false; // never at war: no truce to keep
    if (s.state.turn - relation.since >= truceRounds) return false;
    return _mine < 1.5 * _strengthOf(target);
  }

  static const truceRounds = 30;

  /// Improved logic: whether [id] is at war with one of my allies (then a
  /// pact with it would tie my hands against my ally's enemy).
  bool _fightsMyAlly(String id) {
    if (profile.coordination != Coordination.full || !AiExperiment.on('allies')) return false;
    final allies = s.state.diplomacy.alliesOf(me);
    return allies.isNotEmpty && _warWith(id).any(allies.contains);
  }

  /// Improved logic: not at war myself, I join my allies' war against their
  /// enemy (the strongest one they fight) when together we are clearly the
  /// stronger: a common enemy is beaten faster than one by one.
  String? _allyWarTarget() {
    if (profile.coordination != Coordination.full || !AiExperiment.on('allies')) return null;
    final allies = s.state.diplomacy.alliesOf(me);
    if (allies.isEmpty) return null;
    String? best;
    var bestStrength = -1.0;
    for (final ally in allies) {
      for (final enemy in _warWith(ally)) {
        if (enemy == me || allies.contains(enemy)) continue;
        if (s.state.diplomacy.status(me, enemy) != DiplomaticStatus.peace || _inTruce(enemy)) continue;
        final together = _mine + allies.map(_strengthOf).fold(0.0, (a, b) => a + b);
        final theirs = _strengthOf(enemy);
        if (together < 1.3 * theirs) continue;
        if (theirs > bestStrength) {
          bestStrength = theirs;
          best = enemy;
        }
      }
    }
    return best;
  }

  /// The aim is to win: when nobody has fought for a long time, or only one
  /// player is left to beat, the AI picks the weakest neighbour and declares
  /// war even without a clear edge, as long as its army is not hopelessly smaller.
  String? _targetFromBoredom() {
    final state = s.state;
    final v = AiView(state, me, planning: true);
    if (v.army.length < 12 || state.turn < 80) return null;
    final outsiders = [
      for (final id in state.activePlayerIds)
        if (id != me && !state.diplomacy.alliesOf(me).contains(id)) id,
    ];
    final lastOne = outsiders.length == 1;
    if (!lastOne && state.turn - mem.lastWarTurn < 30) return null;
    final target = v.weakestNeighbour(distanceWeight: mem.knobs.distanceWeight);
    if (target == null || !outsiders.contains(target)) return null;
    if (state.diplomacy.status(me, target) != DiplomaticStatus.peace) return null;
    return v.armyPower >= 0.7 * v.defenceOf(target) ? target : null;
  }

  // A player that plays to win starts a war when it sees its chance, whoever
  // the rival is, computer or human. Waiting for a clear edge against towers
  // that only grow ([_targetFromBoredom]) meant waiting for ever.

  /// Rounds of peace before the armies alone are reason enough for a war.
  static const longPeace = 150;

  /// The share of the rival's army mine must reach: the usual clear edge,
  /// less by [edgePerWait] for every [waitStep] rounds of peace past
  /// [longPeace], and by [landEdge] for the player with clearly more cities;
  /// never below [boldest].
  static const clearEdge = 1.2, edgePerWait = 0.1, landEdge = 0.2, boldest = 0.8;
  static const waitStep = 100;

  /// A city of the rival lies open: at least [strikeForce] of my soldiers
  /// within [strikeRange] of it, and three times what they have near it.
  static const strikeForce = 8, strikeRange = 10, guardRange = 8;

  /// Under fog of war a sighting older than this tells nothing any more.
  static const sightingLasts = 60;

  String? targetWhenTheChanceComes() {
    if (!profile.has(AiLevels.playsToWin) || !AiExperiment.on('breakPeace') || AiExperiment.oldWar.contains(me)) {
      return null;
    }
    final peace = s.state.turn - mem.lastWarTurn;
    if (peace < truceRounds) return null;
    final v = AiView(s.state, me, planning: true);
    String? best;
    var bestOdds = 0.0;
    for (final id in _outsiders()) {
      if (s.state.diplomacy.status(me, id) != DiplomaticStatus.peace) continue;
      final theirs = _armyOf(id);
      // How far my army is above what I need; 1 and more is a chance.
      var odds = 0.0;
      if (peace >= longPeace) {
        var needed = clearEdge - edgePerWait * ((peace - longPeace) ~/ waitStep);
        if (_cityCount(me) >= landLeadRatio * _cityCount(id)) needed -= landEdge;
        odds = theirs <= 0 ? 1 : _mine / (max(needed, boldest) * theirs);
      }
      if (odds < 1 && _hasOpenCity(v, id)) odds = 1;
      if (odds >= 1 && odds > bestOdds) {
        best = id;
        bestOdds = odds;
      }
    }
    return best;
  }

  /// The army of [id] as far as I know it. Under fog of war an old or missing
  /// sighting is no news: then it is taken to be as strong as mine.
  double _armyOf(String id) {
    final seen = _strengthOf(id);
    if (!s.state.fogOfWar) return seen;
    final last = mem.seenStrength[id];
    if (last == null || s.state.turn - last.$1 > sightingLasts) return max(_mine, _seenStrength(id));
    return _seenStrength(id);
  }

  /// Counted once per list of buildings (see [TypeCounts]), not by a look through it for each player.
  int _cityCount(String id) => TypeCounts.buildings(s.state.buildings, id, BuildingType.cityCenter);

  bool _hasOpenCity(AiView v, String id) {
    if (v.army.length < strikeForce) return false;
    for (final city in v.enemyCities) {
      if (city.ownerID != id) continue;
      final mine = v.army.where((u) => u.position.manhattanDistance(city.position) <= strikeRange).length;
      if (mine < strikeForce) continue;
      final guards = v.visibleEnemyUnits
          .where((u) => u.ownerID == id && u.isCombatUnit && u.position.manhattanDistance(city.position) <= guardRange)
          .length;
      if (mine >= 3 * guards) return true;
    }
    return false;
  }

  double _otherMax() =>
      s.state.playerManager.playerIds.where((id) => id != me).map(_strengthOf).fold(1.0, (a, b) => a > b ? a : b);

  // ---- helpers ---------------------------------------------------------------------------------

  /// Proposes [kind] to [id] unless it did so a moment ago. True if sent.
  /// Improved logic: after each no to the same offer it waits twice as
  /// long (up to [refusedMax] times), until the other says yes or the two
  /// stand differently with each other: asking again and again for what was
  /// just turned down is no way to deal with anybody.
  bool _propose(String id, ProposalKind kind, {DealTerms? terms, int cooldown = _cooldown}) {
    final key = '${kind.name}|$id';
    final last = mem.proposedAt[key];
    final status = s.state.diplomacy.status(me, id);
    // No peace and no pact with the one who holds the own capital.
    if ((kind == ProposalKind.peace || kind == ProposalKind.pact) && _holdsMyCapital(id)) return false;
    // A losing side keeps offering peace as the war goes on: that is no
    // pestering, and a war it cannot win is the last thing to give up on.
    if (_remembers && kind != ProposalKind.peace) {
      final refused = mem.refused[key];
      if (refused != null && refused.$2 != status) mem.refused.remove(key);
      final streak = mem.refused[key]?.$1 ?? 0;
      cooldown *= 1 << min(streak, refusedMax);
    }
    if (last != null && s.state.turn - last < cooldown) return false;
    final r = s.issue(Propose(me, id, kind, terms));
    if (r.ok || r.error != null) mem.proposedAt[key] = s.state.turn;
    if (r.ok && _remembers) mem.offersOpen[key] = (s.state.turn, status);
    return r.ok;
  }

  /// At most 2^this times the usual wait after offers turned down.
  static const int refusedMax = 4;

  /// Improved logic: its offers that are no longer open were answered;
  /// a yes clears the count of refusals, a no adds one.
  void _learnFromAnswers() {
    final state = s.state;
    final d = state.diplomacy;
    for (final e in mem.offersOpen.entries.toList()) {
      final [kindName, id] = e.key.split('|');
      final kind = ProposalKind.values.firstWhere((k) => k.name == kindName);
      if (d.proposals.any((p) => p.from == me && p.to == id && p.kind == kind)) continue;
      mem.offersOpen.remove(e.key);
      final (sent, before) = e.value;
      final now = d.status(me, id);
      final yes = switch (kind) {
        ProposalKind.peace => before == DiplomaticStatus.war && now != DiplomaticStatus.war,
        ProposalKind.pact => now == DiplomaticStatus.pact,
        ProposalKind.alliance => now == DiplomaticStatus.alliance,
        ProposalKind.deal => d.deals.any((x) => x.involves(me) && x.involves(id) && x.since >= sent),
      };
      if (yes) {
        mem.refused.remove(e.key);
      } else {
        mem.refused[e.key] = ((mem.refused[e.key]?.$1 ?? 0) + 1, now);
      }
    }
  }
}

/// What a [DiplomacyOpinion] of one game reads, kept to tell whether the opinions worked out for a state hold in a later
/// one: the round, the incidents and relations, the units and buildings (strengths, cities, who is still in) and who
/// plays.
class _OpinionFacts {
  final GameState _state;

  _OpinionFacts(this._state);

  bool holdsIn(GameState now) =>
      now.turn == _state.turn &&
      now.cityGap == _state.cityGap &&
      identical(now.units, _state.units) &&
      identical(now.buildings, _state.buildings) &&
      identical(now.playerManager, _state.playerManager) &&
      identical(now.playersIn, _state.playersIn) &&
      identical(now.homeless, _state.homeless) &&
      identical(now.capitalClaims, _state.capitalClaims) &&
      identical(now.diplomacy.incidents, _state.diplomacy.incidents) &&
      identical(now.diplomacy.relations, _state.diplomacy.relations) &&
      now.diplomacy.defaultStatus == _state.diplomacy.defaultStatus;
}
