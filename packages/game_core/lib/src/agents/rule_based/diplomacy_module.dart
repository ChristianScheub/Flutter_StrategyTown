import 'dart:math';

import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/units/unit.dart';
import '../../rules/diplomacy_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';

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
    final seen = (_strengths[s.state.units] ??= _strengthsOf(s.state.units))[id] ?? 0.0;
    if (id == me || !s.state.fogOfWar || !AiExperiment.fogNew(me)) return seen;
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

  /// How fast (per round) a strength seen with fog of war fades from memory.
  static const double strengthFade = 0.99;

  /// The strength of every owner, summed in list order as before; worked out
  /// once per unit list instead of once per question.
  static Map<String, double> _strengthsOf(List<Unit> units) {
    final sums = <String, double>{};
    for (final u in units) {
      if (u.isCombatUnit && u.type != UnitType.commander) {
        sums[u.ownerID] = (sums[u.ownerID] ?? 0.0) + AiView.strengthOf(u);
      }
    }
    return sums;
  }

  static final Expando<Map<String, double>> _strengths = Expando();

  double get _mine => _strengthOf(me);

  Set<String> _warWith(String id) => {
        for (final other in s.state.playerManager.playerIds)
          if (other != id && !s.state.isEliminated(other) && DiplomacyRules.atWar(s.state, id, other)) other,
      };

  bool _traitor(String id) => s.state.diplomacy.traitors.contains(id);

  /// The players who are neither me nor allied with me and still in the game.
  List<String> _outsiders() => [
        for (final id in s.state.activePlayerIds)
          if (id != me && !s.state.diplomacy.alliesOf(me).contains(id)) id,
      ];

  /// Whether the AI means to beat [id]: the last one standing against it (always,
  /// however strong: a pact or an alliance with the last rival would only stop
  /// the game), or its chosen target while it is clearly the stronger.
  bool _wantsWarWith(String id) {
    final outsiders = _outsiders();
    if (outsiders.length == 1 && outsiders.first == id) return true;
    final theirs = _strengthOf(id);
    if (_mine < 1.2 * theirs) return false;
    return s.state.turn >= 40 && (id == _planTarget() || id == _targetFromBoredom());
  }

  /// Whether [a] and [b] have an enemy in common.
  bool _sharedEnemy(String a, String b) => _warWith(a).intersection(_warWith(b)).isNotEmpty;

  // ---- the turn ---------------------------------------------------------------------

  void run() {
    _answer();
    _makePeace();
    if (_smart) _betrayIfWinning();
    // War before pacts: whoever it wants to fight is not offered a pact.
    _declareWar();
    if (_full) _offerPactsAndAlliances();
  }

  // ---- answering --------------------------------------------------------------------

  void _answer() {
    for (final p in s.state.diplomacy.proposals.where((p) => p.to == me).toList()) {
      s.issue(Respond(me, p.from, _accepts(p)));
    }
  }

  bool _accepts(Proposal p) => _decide(p.from, p.kind).yes;

  /// How the AI answers [kind] from [other], and why, in words for [other]
  /// (the one who asks). The answer is the one [_answer] gives; the reason
  /// only explains it.
  ({bool yes, String why}) _decide(String other, ProposalKind kind) {
    final theirs = _strengthOf(other);
    final mine = _mine;
    switch (kind) {
      case ProposalKind.peace:
        final since = s.state.diplomacy.relation(me, other).since;
        if (s.state.turn - since < 8) {
          return (yes: false, why: 'the war is only ${s.state.turn - since} rounds old'); // a war is not over after a few rounds
        }
        // Losing, or fighting on two fronts: peace is welcome. Winning: not yet.
        if (_warWith(me).length >= 2) return (yes: true, why: 'they fight on two fronts');
        if (_aheadInLand(other) && mine >= _landHold * theirs) return (yes: false, why: 'they hold more cities');
        if (_lastFoe(other)) {
          return mine < lastFoePeaceRatio * theirs
              ? (yes: true, why: 'they are losing')
              : (yes: false, why: 'you are their last rival');
        }
        return mine < 1.1 * theirs ? (yes: true, why: 'they are not winning') : (yes: false, why: 'they are winning');
      case ProposalKind.pact:
        if (!_full) return (yes: false, why: 'this AI makes no pacts');
        if (_traitor(other)) return (yes: false, why: 'you left an alliance');
        if (!mem.knobs.likesPacts) return (yes: false, why: 'their plan avoids pacts');
        if (_fightsMyAlly(other)) return (yes: false, why: 'you fight their ally');
        // A pact would only keep me from winning.
        if (_wantsWarWith(other)) return (yes: false, why: 'they mean to fight you');
        // Not with the one it is about to attack (checked in _declareWar), and
        // not from a much weaker neighbour it could simply take.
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
        // Without a common enemy: only with someone clearly stronger.
        return theirs > 1.2 * mine
            ? (yes: true, why: 'you are clearly stronger')
            : (yes: false, why: 'no shared enemy, and you are not clearly stronger');
    }
  }

  /// What the AI [ai] would answer if [from] offered [kind] now: the same
  /// decision it makes at the end of the round (it does not use chance), with
  /// a reason in words for [from]. [memory] is the AI's own (its doctrine's
  /// dials); without it the neutral dials are assumed.
  static ({bool yes, String why}) prognosis(GameState state, String ai, String from, ProposalKind kind,
      {AiProfile profile = AiProfile.balanced, AiMemory? memory}) {
    final mem = memory ?? AiMemory();
    final knobs = mem.knobs;
    final effective = profile.copyWith(
      aggressiveness: (profile.aggressiveness + 0.4 * knobs.aggression).clamp(0.05, 1.0),
      caution: (profile.caution + 0.4 * knobs.caution).clamp(0.05, 1.0),
    );
    return DiplomacyModule(AgentSession(state, ai), mem, effective)._decide(from, kind);
  }

  // ---- peace --------------------------------------------------------------------------

  /// How much stronger (improved logic) a player must be to refuse a stalemate peace.
  static const pressOnRatio = 1.5;

  /// Next logic: a war in which I hold clearly more cities than [other] is
  /// being won, even with armies of about the same size. A peace then only
  /// gives the rival time to rebuild and take the cities back; it ends the
  /// war only if I am losing it ([landHoldRatio]).
  bool _aheadInLand(String other) {
    if (!profile.advanced || !AiExperiment.on('holdLead')) return false;
    int cities(String id) =>
        s.state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
    return cities(me) >= landLeadRatio * cities(other) && cities(me) >= cities(other) + 3;
  }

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
    if (!profile.advanced || !AiExperiment.on('lastFoe')) return false;
    final outsiders = _outsiders();
    return outsiders.length == 1 && outsiders.first == other;
  }

  /// Against the last rival, peace is accepted only below this share of its strength.
  static const lastFoePeaceRatio = 0.8;

  void _makePeace() {
    for (final enemy in _warWith(me)) {
      final since = s.state.diplomacy.relation(me, enemy).since;
      final duration = s.state.turn - since;
      final losing = _strengthOf(enemy) > 1.3 * _mine;
      // Improved logic: a long war is no reason for peace while clearly stronger;
      // the war goes on until it is won.
      final stronger = profile.advanced && AiExperiment.on('pressOn') && _mine > pressOnRatio * _strengthOf(enemy);
      final stalemate = duration > 80 && !stronger && !_aheadInLand(enemy) && !_lastFoe(enemy);
      if (!(losing && duration >= 8) && !stalemate) continue;
      _propose(enemy, ProposalKind.peace);
    }
  }

  // ---- pacts and alliances -------------------------------------------------------------

  void _offerPactsAndAlliances() {
    final state = s.state;
    // Not in the first rounds, and one pact at a time: no spam of offers.
    if (state.turn < 10) return;
    final hasPact = state.playerManager.playerIds.any((id) =>
        id != me && state.diplomacy.status(me, id) == DiplomaticStatus.pact);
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
    others.sort((a, b) => distance(a).compareTo(distance(b)));

    // Alliance with someone who fights my enemy too.
    for (final id in others.where((id) => mem.knobs.offersAlliances && !_wantsWarWith(id))) {
      final status = state.diplomacy.status(me, id);
      if (status != DiplomaticStatus.peace && status != DiplomaticStatus.pact) continue;
      if (_sharedEnemy(me, id) && (!_smart || _strengthOf(id) >= 0.6 * _mine)) {
        if (_propose(id, ProposalKind.alliance)) return;
      }
    }
    // Improved logic: with three or more players, without an ally of my own, I
    // offer an alliance to the nearest neighbour I do not mean to attack,
    // before the others ally against me.
    if (profile.advanced && AiExperiment.on('allyFirst') && _smart && _allyFirst(others)) return;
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
      final status = state.diplomacy.status(me, id);
      if (status != DiplomaticStatus.peace && status != DiplomaticStatus.pact) continue;
      if (_strengthOf(id) < 0.6 * _mine) continue;
      return _propose(id, ProposalKind.alliance);
    }
    return false;
  }

  static const allyFirstFrom = 20;

  // ---- war ----------------------------------------------------------------------------------

  String? _planTargetCache;
  bool _planTargetKnown = false;

  /// The player the AI would attack now (the same plan it uses to fight).
  String? _planTarget() {
    if (_planTargetKnown) return _planTargetCache;
    _planTargetKnown = true;
    final plan = AiPlan.decide(AiView(s.state, me, planning: true), mem, profile);
    _planTargetCache = plan.phase == AiPhase.attack ? plan.targetOwner : null;
    return _planTargetCache;
  }

  void _declareWar() {
    // The plan is dear to work out: look at it every other round.
    if (s.state.turn < 40 || s.state.turn % 2 != 0) return;
    // One war at a time; a smart AI opens a second front only when far ahead.
    final atWar = _warWith(me);
    if (atWar.isNotEmpty) mem.lastWarTurn = s.state.turn;
    if (atWar.isNotEmpty && !(_smart && atWar.length < 2 && _mine > 3 * _otherMax())) return;
    // Improved logic: an ally's war comes before opening a new front.
    final target = _allyWarTarget() ?? _planTarget() ?? _targetFromBoredom();
    if (target == null || atWar.contains(target)) return;
    if (_smart && s.state.diplomacy.alliesOf(me).contains(target)) return;
    if (_inTruce(target)) return;
    s.issue(DeclareWar(me, target));
  }

  /// Improved logic: a peace that ended a war is kept for [truceRounds] to
  /// build up (more army, towers, research) for one decisive campaign, instead
  /// of declaring war again two rounds later. Broken early only when I am
  /// clearly the stronger.
  bool _inTruce(String target) {
    if (!profile.advanced || !AiExperiment.on('truce')) return false;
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
    if (!profile.advanced || !AiExperiment.on('allies')) return false;
    final allies = s.state.diplomacy.alliesOf(me);
    return allies.isNotEmpty && _warWith(id).any(allies.contains);
  }

  /// Improved logic: not at war myself, I join my allies' war against their
  /// enemy (the strongest one they fight) when together we are clearly the
  /// stronger: a common enemy is beaten faster than one by one.
  String? _allyWarTarget() {
    if (!profile.advanced || !AiExperiment.on('allies')) return null;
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
    return v.armyStrength >= 0.7 * v.defenceOf(target) ? target : null;
  }

  double _otherMax() => s.state.playerManager.playerIds
      .where((id) => id != me)
      .map(_strengthOf)
      .fold(1.0, (a, b) => a > b ? a : b);

  // ---- helpers ---------------------------------------------------------------------------------

  /// Proposes [kind] to [id] unless it did so a moment ago. True if sent.
  bool _propose(String id, ProposalKind kind) {
    final key = '${kind.name}|$id';
    final last = mem.proposedAt[key];
    if (last != null && s.state.turn - last < _cooldown) return false;
    final r = s.issue(Propose(me, id, kind));
    if (r.ok || r.error != null) mem.proposedAt[key] = s.state.turn;
    return r.ok;
  }
}
