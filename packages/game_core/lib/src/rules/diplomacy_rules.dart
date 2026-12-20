import '../models/buildings/building.dart';
import '../models/game/deal.dart';
import '../models/game/diplomacy.dart';
import '../models/units/unit.dart';
import '../models/game/game_state.dart';
import 'action_result.dart';
import 'diplomacy_deals.dart';

/// War, peace, pacts and alliances. Everybody starts at peace; fighting needs
/// a declaration of war; peace, a pact and an alliance need both sides to say yes.
class DiplomacyRules {
  DiplomacyRules._();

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
    // Deep diplomacy: the declaration is remembered (what it breaks, and whether it had a reason).
    var recorded = state.diplomacyDeep
        ? _record(war, warIncidents(state, player, other, justified: hasCause(state, player, other)))
        : war;
    if (state.diplomacyDeep) recorded = _breakDeals(state, recorded, player, other);
    return ActionResult.ok(_withoutProposals(recorded, player, other));
  }

  // ---- incidents (deep diplomacy) -----------------------------------------------------

  /// A peace treaty that is younger than this (rounds) is broken by a war.
  static const int treatyRounds = 20;

  /// An incident of the other side against the declarer counts as a reason
  /// for war for this many rounds.
  static const int causeRounds = 30;

  /// Rounds between two border violations of one pair of players.
  static const int borderCooldown = 8;

  /// How far (tiles) from a city centre troops count as on its land, and how
  /// many soldiers it takes.
  static const int borderReach = 5;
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

  /// Whether [target] did harm to [declarer] lately (a conquest or troops on
  /// its land): a reason for war, which softens the reputation loss.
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
    if (!state.diplomacyDeep || taker == victim) return state;
    return _record(state, [Incident(IncidentKind.cityTaken, taker, victim, state.turn)]);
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
    // Terms (and the deal kind) are for deep games only, and must be sound.
    if (terms != null || kind == ProposalKind.deal) {
      if (terms == null) return ActionResult.fail(state, ActionError.diplomacyInvalid);
      final err = DealRules.check(state, from, to, kind, terms);
      if (err != null) return ActionResult.fail(state, err);
    }

    final asked = kind == ProposalKind.alliance ? approvers(state, from, to) : {to};
    if (kind == ProposalKind.alliance) {
      if ({...d.groupOf(from), ...d.groupOf(to)}.length > allianceLimit(state)) {
        return ActionResult.fail(state, ActionError.groupTooBig);
      }
      if (allianceEndsGame(state, from, to)) return ActionResult.fail(state, ActionError.allianceEndsGame);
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
  static ActionResult respond(GameState state, String player, String from, bool accept) {
    final d = state.diplomacy;
    final proposal = d.proposals.where((p) => p.from == from && p.to == player).firstOrNull;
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
      // Deep diplomacy: a refused peace is remembered.
      return ActionResult.ok(state.diplomacyDeep && proposal.kind == ProposalKind.peace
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

  /// [player] leaves its alliance: peace with the allies, no war. Only after
  /// the first [Diplomacy.allianceRounds] rounds, and everybody remembers it
  /// as a betrayal.
  static ActionResult leaveAlliance(GameState state, String player) {
    final d = state.diplomacy;
    final allies = d.alliesOf(player);
    if (allies.isEmpty) return ActionResult.fail(state, ActionError.diplomacyInvalid);
    if (allies.any((a) => roundsLeft(state, player, a)! > 0)) {
      return ActionResult.fail(state, ActionError.allianceLocked);
    }
    var next = d;
    for (final a in allies) {
      next = next.withRelation(player, a, Relation(DiplomaticStatus.peace, since: state.turn));
    }
    final left = state.copyWith(diplomacy: next.copyWith(traitors: {...next.traitors, player}));
    // Deep diplomacy: the betrayal is an incident against each former ally.
    return ActionResult.ok(state.diplomacyDeep
        ? _record(left, [for (final a in allies.toList()..sort()) Incident(IncidentKind.allianceLeft, player, a, state.turn)])
        : left);
  }

  // ---- the passing of the rounds ------------------------------------------------

  /// At the end of a round: pacts run out (into peace), old proposals lapse,
  /// and what concerns players who are out of the game goes away.
  static GameState endOfRound(GameState state) {
    final d = state.diplomacy;
    // (Deep diplomacy watches the borders even with nothing else going on.)
    if (!state.diplomacyDeep && d.relations.isEmpty && d.proposals.isEmpty) return state;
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
    final aged = state.copyWith(diplomacy: next.copyWith(proposals: kept, consent: consent));
    return state.diplomacyDeep ? _deepRound(aged) : aged;
  }

  /// The incidents of the round's end (deep diplomacy): troops on foreign
  /// land, a common war, a long peace; and the faded ones go.
  static GameState _deepRound(GameState settled) {
    // Deals first: trade moves, what ran out goes.
    final state = DealRules.settle(settled, (id) => _known(settled, id));
    final turn = state.turn;
    final d = state.diplomacy;
    final broken = <Deal>{};
    final add = <Incident>[];

    bool recent(IncidentKind kind, String a, String b, int rounds) => d.incidents.any((i) =>
        i.kind == kind && turn - i.turn < rounds && ((i.actor == a && i.victim == b) || (i.actor == b && i.victim == a)));

    // Troops on the land of a city of somebody they are at peace (or a pact) with.
    final cities = [for (final b in state.buildings) if (b.type == BuildingType.cityCenter) b];
    if (cities.isNotEmpty) {
      final counts = <String, int>{}; // "actor|victim" -> soldiers on that land, in order of first sight
      for (final u in state.units) {
        if (!u.isCombatUnit || u.type == UnitType.commander) continue;
        String? victim;
        for (final c in cities) {
          if (c.ownerID == u.ownerID || u.position.manhattanDistance(c.position) > borderReach) continue;
          final s = d.status(u.ownerID, c.ownerID);
          if (s != DiplomaticStatus.peace && s != DiplomaticStatus.pact) continue;
          victim = c.ownerID;
          break;
        }
        if (victim != null) counts['${u.ownerID}|$victim'] = (counts['${u.ownerID}|$victim'] ?? 0) + 1;
      }
      for (final e in counts.entries) {
        if (e.value < borderTroops) continue;
        final ids = e.key.split('|');
        if (state.isEliminated(ids[0]) || state.isEliminated(ids[1])) continue;
        // A border guarantee: the violation counts twice and ends the deal as a broken treaty.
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
        if (recent(IncidentKind.borderViolation, ids[0], ids[1], borderCooldown)) continue;
        add.add(Incident(IncidentKind.borderViolation, ids[0], ids[1], turn));
      }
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
    if (add.isEmpty && kept.length == d.incidents.length && broken.isEmpty && identical(state, settled)) return state;
    return _record(
        state.copyWith(
            diplomacy: d.copyWith(incidents: kept, deals: [for (final x in d.deals) if (!broken.contains(x)) x])),
        add);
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
