import 'capital_rules.dart';
import '../models/game/deal.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_events.dart' show Expulsion;
import '../models/units/unit.dart';
import '../models/game/game_state.dart';
import 'action_result.dart';
import 'research_rules.dart';
import 'diplomacy_deals.dart';
import 'territory.dart';
import 'covert_rules.dart';
import 'fog_of_war.dart';
import 'stealth_rules.dart';
import 'territory_expulsion.dart';
import 'territory_rules.dart';

/// War, peace, pacts and alliances. Everybody starts at peace; fighting needs
/// a declaration of war; peace, a pact and an alliance need both sides to say yes.
class DiplomacyRules {
  DiplomacyRules._();

  /// Whether [player] ever answers an offer: a side a mission gives a role (scripted or directed) never does, neither as
  /// enemy nor as ally. The screens offer such a side nothing and show nothing about what it thinks of others.
  static bool negotiates(GameState state, String player) => !(state.scenario?.seats.containsKey(player) ?? false);

  /// How many players an alliance may hold in this game: the limit of its scenario, else [Diplomacy.maxAlliance]. Only the
  /// proposal of an alliance (a computer player's too: it goes through `propose`) and the text of the diplomacy window read it.
  static int allianceLimit(GameState state) => state.scenario?.allianceLimit ?? Diplomacy.maxAlliance;

  static DiplomaticStatus statusOf(GameState state, String a, String b) =>
      state.diplomacy.status(a, b);

  /// Whether [a] and [b] are at war: only then do units, towers and mines
  /// fight, and buildings can be taken.
  static bool atWar(GameState state, String a, String b) =>
      a != b && state.diplomacy.status(a, b) == DiplomaticStatus.war;

  /// Rounds left until a pact ends (null: no pact) or an alliance may be left
  /// (0: it may be left now; null: no alliance).
  static int? roundsLeft(GameState state, String a, String b) {
    final r = state.diplomacy.relation(a, b);
    return switch (r.status) {
      DiplomaticStatus.pact => (r.since + Diplomacy.pactRounds - state.turn).clamp(0, Diplomacy.pactRounds),
      DiplomaticStatus.alliance =>
        (r.since + Diplomacy.allianceRounds - state.turn).clamp(0, Diplomacy.allianceRounds),
      _ => null,
    };
  }

  static bool _known(GameState state, String id) =>
      state.playerManager.hasPlayer(id) && !state.isEliminated(id);

  // ---- war -------------------------------------------------------------------

  /// Why [player] may not declare war on [other] now, or null: only a known player, only from peace, and not in the rounds right
  /// after a peace treaty.
  static ActionError? declareWarError(GameState state, String player, String other) {
    if (player == other || !_known(state, other)) return ActionError.diplomacyInvalid;
    final r = state.diplomacy.relation(player, other);
    if (r.status != DiplomaticStatus.peace) return ActionError.diplomacyInvalid;
    if (state.turn < r.lockUntil) return ActionError.peaceLock;
    return null;
  }

  /// [player] declares war on [other] (at once). Only possible from peace, and
  /// not in the rounds right after a peace treaty.
  static ActionResult declareWar(GameState state, String player, String other) {
    final refused = declareWarError(state, player, other);
    if (refused != null) return ActionResult.fail(state, refused);
    final war = state.copyWith(
        diplomacy: state.diplomacy.withRelation(
            player, other, Relation(DiplomaticStatus.war, since: state.turn)));
    // The declaration is remembered (what it breaks, and whether it had a reason).
    final recorded = _breakDeals(state, _record(war, warIncidents(state, player, other, justified: hasCause(state, player, other))), player, other);
    return ActionResult.ok(_withoutProposals(recorded, player, other));
  }

  // ---- incidents -----------------------------------------------------------------------

  /// A peace treaty that is younger than this (rounds) is broken by a war.
  static const int treatyRounds = 20;

  /// An incident of the other side against the declarer counts as a reason
  /// for war for this many rounds.
  static const int causeRounds = 30;

  /// Rounds between two border incidents (a tension, a violation) of one pair of players.
  static const int borderCooldown = 8;

  /// How close (tiles) to land of another player troops count as at its border, and how many combat units it takes.
  /// (A troop of several soldiers on one tile is one unit.)
  static const int tensionReach = 2;
  static const int borderTroops = 2;

  /// Rounds a peace or pact must have held for "peace kept", and the rounds
  /// before the next one for the same pair.
  static const int peaceKeptAfter = 30;

  /// Rounds both must have fought the same enemy for "common war".
  static const int sharedWarAfter = 3;

  /// The most incidents kept (the oldest go first).
  static const int maxIncidents = 300;

  /// Whether a war by [declarer] on [target] breaks a peace treaty made less
  /// than [treatyRounds] rounds ago.
  static bool breaksTreaty(GameState state, String declarer, String target) {
    final r = state.diplomacy.relation(declarer, target);
    return r.status == DiplomaticStatus.peace && r.lockUntil > 0 && state.turn - r.since < treatyRounds;
  }

  /// Whether [target] did harm to [declarer] lately (a conquest, or troops that broke an agreement about the border): a reason for
  /// war, which softens the reputation loss.
  static bool hasCause(GameState state, String declarer, String target) {
    for (final i in state.diplomacy.incidents) {
      if (i.actor == target &&
          i.victim == declarer &&
          (i.kind == IncidentKind.borderViolation || i.kind == IncidentKind.cityTaken) &&
          state.turn - i.turn < causeRounds) {
        return true;
      }
    }
    return false;
  }

  /// What a declaration of war by [declarer] on [target] writes down now.
  static List<Incident> warIncidents(GameState state, String declarer, String target, {required bool justified}) => [
        Incident(IncidentKind.warDeclared, declarer, target, state.turn, justified: justified),
        if (breaksTreaty(state, declarer, target))
          Incident(IncidentKind.treatyBroken, declarer, target, state.turn, justified: justified),
      ];

  static GameState _record(GameState state, List<Incident> add) {
    if (add.isEmpty) return state;
    var list = [...state.diplomacy.incidents, ...add];
    if (list.length > maxIncidents) list = list.sublist(list.length - maxIncidents);
    return state.copyWith(diplomacy: state.diplomacy.copyWith(incidents: list));
  }

  /// A war ends every running deal between the two. For the one who declared
  /// it, that breaks a treaty (one incident, with the same weight and reputation
  /// as any broken treaty), unless the war broke a peace treaty already.
  static GameState _breakDeals(GameState before, GameState war, String declarer, String target) {
    final d = war.diplomacy;
    final ending = d.deals.where((x) => x.involves(declarer) && x.involves(target)).toList();
    if (ending.isEmpty) return war;
    final next = war.copyWith(diplomacy: d.copyWith(deals: [for (final x in d.deals) if (!ending.contains(x)) x]));
    if (breaksTreaty(before, declarer, target)) return next;
    return _record(next,
        [Incident(IncidentKind.treatyBroken, declarer, target, before.turn, justified: hasCause(before, declarer, target))]);
  }

  /// [taker] took the city [victim] had (called where a building changes owner).
  static GameState recordCityTaken(GameState state, String taker, String victim) {
    if (taker == victim) return state;
    return _record(state, [Incident(IncidentKind.cityTaken, taker, victim, state.turn)]);
  }

  static GameState recordNuclearStrike(GameState state, String actor, Set<String> victims) {
    return _record(state, [
      Incident(IncidentKind.nuclearStrike, actor, actor, state.turn),
      for (final victim in victims)
        if (victim != actor) Incident(IncidentKind.nuclearStrike, actor, victim, state.turn),
    ]);
  }

  /// Count a barrage once for each directed pair in a round.
  static GameState recordChemicalAttack(GameState state, String actor, String victim) {
    if (actor == victim) return state;
    final incident = Incident(IncidentKind.chemicalAttack, actor, victim, state.turn);
    if (state.diplomacy.incidents.contains(incident)) return state;
    return _record(state, [incident]);
  }

  /// [actor] hacked the research of [victim], and the victim saw who did it (it has `cryptography`, `CyberRules.hack`): one incident
  /// (6.2.3 rule 3).
  static GameState recordCyberAttack(GameState state, String actor, String victim) {
    if (actor == victim) return state;
    return _record(state, [Incident(IncidentKind.cyberAttack, actor, victim, state.turn)]);
  }

  /// Whether [actor] already has a covert intrusion against [victim] on record within [IncidentKind.covertWindow] rounds (the directed pair:
  /// the existing helper of `_incidents` is symmetric, this window is not, 6.2.3 rule 3).
  static bool covertRecent(GameState state, String actor, String victim, {IncidentKind kind = IncidentKind.covertIntrusion}) => state.diplomacy.incidents.any((i) =>
      i.kind == kind &&
      i.actor == actor &&
      i.victim == victim &&
      state.turn - i.turn < IncidentKind.covertWindow);

  /// A detected stealth unit of [actor] on or across the land of [victim] (called by `CovertRules`): one incident per directed pair and window.
  static GameState recordCovertIntrusion(GameState state, String actor, String victim, {IncidentKind kind = IncidentKind.covertIntrusion}) {
    if (actor == victim || covertRecent(state, actor, victim, kind: kind)) return state;
    return _record(state, [Incident(kind, actor, victim, state.turn)]);
  }

  // ---- proposals --------------------------------------------------------------

  /// The players who must say yes to [from] asking [to] for an alliance: the
  /// members of both groups, except [from].
  static Set<String> approvers(GameState state, String from, String to) =>
      {...state.diplomacy.groupOf(from), ...state.diplomacy.groupOf(to)}..remove(from);

  /// Whether an alliance of [a] and [b] would unite everybody still in the
  /// game: the game would end at once in a win for all, so it may not be
  /// made (with two players left, no alliance can).
  static bool allianceEndsGame(GameState state, String a, String b, [Iterable<String> more = const []]) {
    final d = state.diplomacy;
    final members = {...d.groupOf(a), ...d.groupOf(b), for (final m in more) ...d.groupOf(m)};
    return members.containsAll(state.activePlayerIds);
  }

  static ActionResult propose(GameState state, String from, String to, ProposalKind kind, {DealTerms? terms}) {
    if (from == to || !_known(state, from) || !_known(state, to)) {
      return ActionResult.fail(state, ActionError.diplomacyInvalid);
    }
    final d = state.diplomacy;
    final status = d.status(from, to);
    final valid = switch (kind) {
      ProposalKind.peace => status == DiplomaticStatus.war,
      ProposalKind.pact => status == DiplomaticStatus.peace,
      ProposalKind.alliance =>
        status == DiplomaticStatus.peace || status == DiplomaticStatus.pact,
      ProposalKind.deal => status != DiplomaticStatus.war,
    };
    if (!valid) return ActionResult.fail(state, ActionError.diplomacyInvalid);
    // Terms (and the deal kind) must be sound.
    if (terms != null || kind == ProposalKind.deal) {
      if (terms == null) return ActionResult.fail(state, ActionError.diplomacyInvalid);
      final err = DealRules.check(state, from, to, kind, terms);
      if (err != null) return ActionResult.fail(state, err);
    }

    final asked = kind == ProposalKind.alliance ? approvers(state, from, to) : {to};
    // Whoever would have to answer must be somebody who does: else the offer only lies there until it lapses.
    if (!asked.every((other) => negotiates(state, other))) {
      return ActionResult.fail(state, ActionError.diplomacyInvalid);
    }
    if (kind == ProposalKind.alliance) {
      if ({...d.groupOf(from), ...d.groupOf(to)}.length > allianceLimit(state)) {
        return ActionResult.fail(state, ActionError.groupTooBig);
      }
      if (allianceEndsGame(state, from, to)) return ActionResult.fail(state, ActionError.allianceEndsGame);
      final held = CapitalRules.allianceError(state, {...d.groupOf(from), ...d.groupOf(to)});
      if (held != null) return ActionResult.fail(state, held);
      // Nobody of the other group may be at war with the one who joins.
      for (final a in d.groupOf(from)) {
        for (final b in d.groupOf(to)) {
          if (a != b && d.status(a, b) == DiplomaticStatus.war) {
            return ActionResult.fail(state, ActionError.diplomacyInvalid);
          }
        }
      }
    }
    if (d.proposals.any((p) => p.from == from && asked.contains(p.to) && p.kind == kind)) {
      return ActionResult.fail(state, ActionError.alreadyProposed);
    }
    return ActionResult.ok(state.copyWith(
      diplomacy: d.copyWith(proposals: [
        ...d.proposals,
        for (final to in asked) Proposal(from, to, kind, state.turn, terms),
      ]),
    ));
  }

  /// [player] answers the proposal made by [from].
  static ActionResult respond(GameState state, String player, String from, bool accept, {ProposalKind? kind}) {
    final d = state.diplomacy;
    final proposal = d.proposals.where((p) => p.from == from && p.to == player && (kind == null || p.kind == kind)).firstOrNull;
    if (proposal == null) return ActionResult.fail(state, ActionError.noProposal);
    if (!_known(state, from)) return ActionResult.fail(state, ActionError.diplomacyInvalid);

    if (!accept) {
      // One no ends an alliance proposal for everybody.
      final rest = d.proposals
          .where((p) => !(p.from == from &&
              (proposal.kind == ProposalKind.alliance
                  ? p.kind == ProposalKind.alliance
                  : p.to == player && p.kind == proposal.kind)))
          .toList();
      final refused = state.copyWith(
          diplomacy: d.copyWith(
              proposals: rest,
              consent: {...d.consent}..removeWhere((c) => c.startsWith('$from|'))));
      // A refused peace is remembered.
      return ActionResult.ok(proposal.kind == ProposalKind.peace
          ? _record(refused, [Incident(IncidentKind.peaceRefused, player, from, state.turn)])
          : refused);
    }

    switch (proposal.kind) {
      case ProposalKind.peace:
        if (d.status(from, player) != DiplomaticStatus.war) {
          return ActionResult.fail(state, ActionError.diplomacyInvalid);
        }
        // Peace for a payment (tribute): paid now.
        final paid = DealRules.accept(state, proposal);
        if (!paid.ok) return paid;
        return ActionResult.ok(_withoutProposals(
            paid.state.copyWith(
                diplomacy: paid.state.diplomacy.withRelation(
                    from,
                    player,
                    Relation(DiplomaticStatus.peace,
                        since: state.turn, lockUntil: state.turn + Diplomacy.peaceLockRounds))),
            from,
            player));
      case ProposalKind.pact:
        if (d.status(from, player) != DiplomaticStatus.peace) {
          return ActionResult.fail(state, ActionError.diplomacyInvalid);
        }
        return ActionResult.ok(_withoutProposals(
            state.copyWith(
                diplomacy: d.withRelation(
                    from, player, Relation(DiplomaticStatus.pact, since: state.turn))),
            from,
            player));
      case ProposalKind.alliance:
        return _acceptAlliance(state, player, from);
      case ProposalKind.deal:
        if (d.status(from, player) == DiplomaticStatus.war) {
          return ActionResult.fail(state, ActionError.diplomacyInvalid);
        }
        final done = DealRules.accept(state, proposal);
        if (!done.ok) return done;
        final left = done.state.diplomacy;
        return ActionResult.ok(done.state.copyWith(
            diplomacy: left.copyWith(proposals: [for (final p in left.proposals) if (p != proposal) p])));
    }
  }

  static ActionResult _acceptAlliance(GameState state, String player, String from) {
    var d = state.diplomacy;
    final consent = {...d.consent, '$from|$player'};
    final stillOpen = d.proposals
        .where((p) => p.from == from && p.kind == ProposalKind.alliance && p.to != player)
        .toList();
    final done = stillOpen.every((p) => consent.contains('${p.from}|${p.to}'));
    var rest = d.proposals.where((p) => !(p.from == from && p.to == player && p.kind == ProposalKind.alliance)).toList();
    if (!done) {
      return ActionResult.ok(state.copyWith(diplomacy: d.copyWith(proposals: rest, consent: consent)));
    }
    // Everybody agreed: the groups become one.
    final members = <String>{from, player, for (final p in stillOpen) p.to};
    for (final id in {...members}) {
      members.addAll(d.groupOf(id));
    }
    if (members.length > allianceLimit(state)) {
      return ActionResult.fail(state, ActionError.groupTooBig);
    }
    if (members.containsAll(state.activePlayerIds)) return ActionResult.fail(state, ActionError.allianceEndsGame);
    final held = CapitalRules.allianceError(state, members);
    if (held != null) return ActionResult.fail(state, held);
    final list = members.toList();
    for (var i = 0; i < list.length; i++) {
      for (var j = i + 1; j < list.length; j++) {
        if (d.status(list[i], list[j]) != DiplomaticStatus.alliance) {
          d = d.withRelation(list[i], list[j], Relation(DiplomaticStatus.alliance, since: state.turn));
        }
      }
    }
    rest = rest.where((p) => !(p.from == from && p.kind == ProposalKind.alliance)).toList();
    final cleared = {...consent}..removeWhere((c) => c.startsWith('$from|'));
    return ActionResult.ok(state.copyWith(diplomacy: d.copyWith(proposals: rest, consent: cleared)));
  }

  // ---- leaving an alliance ------------------------------------------------------

  static bool canLeaveEarly(GameState state, String player) =>
      state.diplomacy.alliesOf(player).any((a) => ResearchRules.runningFinal(state, a));

  /// [player] leaves its alliance: peace with the allies, no war. Only after
  /// the first [Diplomacy.allianceRounds] rounds, and everybody remembers it
  /// as a betrayal.
  static ActionResult leaveAlliance(GameState state, String player) {
    final d = state.diplomacy;
    final allies = d.alliesOf(player);
    if (allies.isEmpty) return ActionResult.fail(state, ActionError.diplomacyInvalid);
    if (!canLeaveEarly(state, player) && allies.any((a) => roundsLeft(state, player, a)! > 0)) {
      return ActionResult.fail(state, ActionError.allianceLocked);
    }
    var next = d;
    for (final a in allies) {
      next = next.withRelation(player, a, Relation(DiplomaticStatus.peace, since: state.turn));
    }
    final left = state.copyWith(diplomacy: next.copyWith(traitors: {...next.traitors, player}));
    // The betrayal is an incident against each former ally.
    return ActionResult.ok(_record(left, [for (final a in allies.toList()..sort()) Incident(IncidentKind.allianceLeft, player, a, state.turn)]));
  }

  // ---- the passing of the rounds ------------------------------------------------

  /// At the end of a round: pacts run out (into peace), old proposals lapse, and what concerns players who are out of the game
  /// goes away. The deals are settled; then units that stand on land they have no right to be on (a pact that ended
  /// into peace) are moved out ([TerritoryExpulsion]), and then it is counted what the troops did (the border tension, a
  /// common war, a long peace): in this order, so that units that were just moved out do not count.
  static GameState endOfRound(GameState state) {
    final aged = _aged(state);
    // Deals first: trade moves, what ran out goes.
    final dealt = DealRules.settle(aged, (id) => _known(aged, id));
    // A right of passage that ran out in this round: troops that stayed after the warning are an offence, and the pair is left
    // alone by the border tension for this round (one that was cut short by `EndDeal` or a war has no offence and no quiet round:
    // its troops were moved out at once, or war made the land free). Ending a passage in its last rounds therefore costs the small
    // mark of an ended deal instead of an offence: accepted (P-09 lets either side end a deal).
    final ended = [
      for (final d in aged.diplomacy.deals)
        if (d.terms.passage && aged.turn >= d.until) d,
    ];
    final passageEnded = {for (final d in ended) Diplomacy.key(d.a, d.b)};
    // The stealth units that stand on land closed to them (6.2.3 rule 3): the ones that the land owner's side found are moved out and are
    // an incident; the others stay. Then the ordinary units, and the stealth units whose passage ran out this round.
    final (covertState, covertIncidents, covertMoved) = CovertRules.settle(dealt, passageEnded);
    final (settled, expelled) = TerritoryExpulsion.settle(covertState, passageEnded: passageEnded);
    final overstays = [
      for (final d in ended)
        if (_known(settled, d.a) && _known(settled, d.b)) ..._overstayOf(d, expelled, aged.turn),
    ];
    final quiet = passageEnded;
    return _incidents(settled, {for (final e in expelled) e.unitId, ...covertMoved}, [...overstays, ...covertIncidents], quiet);
  }

  /// The offences of the end of the passage [deal]: for each side whose combat units (commanders excluded) were moved out of the
  /// land of the other at its end, at least [borderTroops] of them are a `borderViolation` of that side against the other.
  static List<Incident> _overstayOf(Deal deal, List<Expulsion> expelled, int turn) {
    final out = <Incident>[];
    for (final (actor, victim) in [(deal.a, deal.b), (deal.b, deal.a)]) {
      final stayed = expelled.where((e) => e.owner == actor && e.landOwner == victim && e.to != null && e.fights);
      if (stayed.length >= borderTroops) out.add(Incident(IncidentKind.borderViolation, actor, victim, turn));
    }
    return out;
  }

  /// [state] with the pacts that ran out turned into peace and the old proposals gone.
  static GameState _aged(GameState state) {
    final d = state.diplomacy;
    if (d.relations.isEmpty && d.proposals.isEmpty) return state;
    var next = d;
    for (final e in d.relations.entries) {
      if (e.value.status == DiplomaticStatus.pact && state.turn >= e.value.since + Diplomacy.pactRounds) {
        final ids = e.key.split('|');
        next = next.withRelation(ids[0], ids[1], Relation(DiplomaticStatus.peace, since: state.turn));
      }
    }
    final kept = next.proposals
        .where((p) => state.turn - p.turn <= Diplomacy.proposalRounds && _known(state, p.from) && _known(state, p.to))
        .toList();
    final consent = {
      for (final c in next.consent)
        if (kept.any((p) => '${p.from}|${p.to}' == c)) c,
    };
    return state.copyWith(diplomacy: next.copyWith(proposals: kept, consent: consent));
  }

  /// The incidents of the round's end: troops at the border of another player, a common war, a long peace; and
  /// the faded ones go. [expelled]: the units that were moved out of foreign land at the end of this round (they stand at the
  /// border because they were put there: they do not count). [overstays]: offences of the end of a passage, already found;
  /// [quiet]: the pairs (`Diplomacy.key`) that get no border tension in this round.
  static GameState _incidents(GameState state, Set<String> expelled, List<Incident> overstays, Set<String> quiet) {
    final turn = state.turn;
    final d = state.diplomacy;
    final broken = <Deal>{};
    final add = <Incident>[...overstays];

    bool recent(IncidentKind kind, String a, String b, int rounds) => d.incidents.any((i) =>
        i.kind == kind && turn - i.turn < rounds && ((i.actor == a && i.victim == b) || (i.actor == b && i.victim == a)));

    // Troops at the border of somebody they are at peace (or in a pact) with: a sign that either side may attack. With a border
    // guarantee between the two it is a breach instead.
    final tensionOf = <String>{}; // the pairs ("a|b", sorted) that got an incident in this round
    for (final e in _troopsAtBorders(state, expelled).entries) {
      if (e.value < borderTroops) continue;
      final ids = e.key.split('|');
      if (!_known(state, ids[0]) || !_known(state, ids[1])) continue;
      // A border guarantee: the breach counts twice and ends the deal as a broken treaty (directed, from the breaker).
      final guard = d.deals
          .where((x) => x.terms.guarantee && x.involves(ids[0]) && x.involves(ids[1]) && turn < x.until)
          .toList();
      if (guard.isNotEmpty) {
        broken.addAll(guard);
        add.addAll([
          Incident(IncidentKind.borderViolation, ids[0], ids[1], turn),
          Incident(IncidentKind.borderViolation, ids[0], ids[1], turn),
          Incident(IncidentKind.treatyBroken, ids[0], ids[1], turn),
        ]);
        continue;
      }
      final pair = Diplomacy.key(ids[0], ids[1]);
      // After a breach (the guarantee ended) the same troops are not a tension on top of it.
      if (quiet.contains(pair) ||
          tensionOf.contains(pair) ||
          recent(IncidentKind.borderTension, ids[0], ids[1], borderCooldown) ||
          recent(IncidentKind.borderViolation, ids[0], ids[1], borderCooldown)) {
        continue;
      }
      tensionOf.add(pair);
      add.add(Incident(IncidentKind.borderTension, ids[0], ids[1], turn));
    }

    final ids = [for (final id in state.playerManager.playerIds) if (!state.isEliminated(id)) id]..sort();
    // A common war: two players who are not at war with each other fight the same enemy.
    for (var i = 0; i < ids.length; i++) {
      for (var j = i + 1; j < ids.length; j++) {
        final a = ids[i], b = ids[j];
        if (d.status(a, b) == DiplomaticStatus.war) continue;
        final together = ids.any((c) =>
            c != a &&
            c != b &&
            d.status(a, c) == DiplomaticStatus.war &&
            d.status(b, c) == DiplomaticStatus.war &&
            turn - d.relation(a, c).since >= sharedWarAfter &&
            turn - d.relation(b, c).since >= sharedWarAfter);
        if (together && !recent(IncidentKind.sharedWar, a, b, IncidentKind.sharedWar.rounds)) {
          add.add(Incident(IncidentKind.sharedWar, a, b, turn));
        }
        // A long peace, a pact or an alliance that held.
        final r = d.relation(a, b);
        if (r.status != DiplomaticStatus.war &&
            d.relations.containsKey(Diplomacy.key(a, b)) &&
            turn - r.since >= peaceKeptAfter &&
            !recent(IncidentKind.peaceKept, a, b, peaceKeptAfter)) {
          add.add(Incident(IncidentKind.peaceKept, a, b, turn));
        }
      }
    }

    final kept = [for (final i in d.incidents) if (!i.fadedAt(turn)) i];
    if (add.isEmpty && kept.length == d.incidents.length && broken.isEmpty) return state;
    return _record(
        state.copyWith(
            diplomacy: d.copyWith(incidents: kept, deals: [for (final x in d.deals) if (!broken.contains(x)) x])),
        add);
  }

  /// How many combat units (commanders and passengers excluded) of each player stand within [tensionReach] tiles of land of another
  /// player it is at peace or in a pact with, as "owner of the units|owner of the land" (a unit near the land of two players counts
  /// for both). Units that were moved out of foreign land do not count, those of [expelled] (the end of this round) and those that
  /// a command moved out during the round just played (the record of expulsions, which keeps the newest
  /// [GameEvents.expulsionLimit]): they stand at the border because they were put there.
  static Map<String, int> _troopsAtBorders(GameState state, Set<String> expelled) {
    final land = Territory.of(state);
    if (land.owners.length < 2) return const {};
    final moved = {
      for (final e in state.events.expulsions)
        if (e.round >= state.turn - 1) e.unitId,
    };
    final aboard = {for (final ids in state.cargo.values) ...ids};
    final counts = <String, int>{};
    final near = <String>{};
    for (final u in state.units) {
      if (!u.isCombatUnit || u.type == UnitType.commander || aboard.contains(u.id) || expelled.contains(u.id) || moved.contains(u.id)) {
        continue;
      }
      near.clear();
      for (var dx = -tensionReach; dx <= tensionReach; dx++) {
        final rest = tensionReach - dx.abs();
        for (var dy = -rest; dy <= rest; dy++) {
          final owner = land.ownerIdAt(u.position.x + dx, u.position.y + dy);
          if (owner != null && owner != u.ownerID) near.add(owner);
        }
      }
      for (final owner in near) {
        if (TerritoryRules.isClosed(state, u.ownerID, owner)) {
          // A border can only be threatened by troops its owner detects.
          if (u.spec.stealth != null && StealthRules.isConcealed(state, u, Vision.sideOf(state, owner))) continue;
          final key = '${u.ownerID}|$owner';
          counts[key] = (counts[key] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  static GameState _withoutProposals(GameState state, String a, String b) {
    final d = state.diplomacy;
    return state.copyWith(
        diplomacy: d.copyWith(
            proposals: d.proposals
                .where((p) => !((p.from == a && p.to == b) || (p.from == b && p.to == a)))
                .toList()));
  }
}
