import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import 'action_result.dart';

/// War, peace, pacts and alliances. Everybody starts at peace; fighting needs
/// a declaration of war; peace, a pact and an alliance need both sides to say yes.
class DiplomacyRules {
  DiplomacyRules._();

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

  /// [player] declares war on [other] (at once). Only possible from peace, and
  /// not in the rounds right after a peace treaty.
  static ActionResult declareWar(GameState state, String player, String other) {
    if (player == other || !_known(state, other)) {
      return ActionResult.fail(state, ActionError.diplomacyInvalid);
    }
    final r = state.diplomacy.relation(player, other);
    if (r.status != DiplomaticStatus.peace) {
      return ActionResult.fail(state, ActionError.diplomacyInvalid);
    }
    if (state.turn < r.lockUntil) return ActionResult.fail(state, ActionError.peaceLock);
    return ActionResult.ok(_withoutProposals(
        state.copyWith(
            diplomacy: state.diplomacy.withRelation(
                player, other, Relation(DiplomaticStatus.war, since: state.turn))),
        player,
        other));
  }

  // ---- proposals --------------------------------------------------------------

  /// The players who must say yes to [from] asking [to] for an alliance: the
  /// members of both groups, except [from].
  static Set<String> approvers(GameState state, String from, String to) =>
      {...state.diplomacy.groupOf(from), ...state.diplomacy.groupOf(to)}..remove(from);

  static ActionResult propose(GameState state, String from, String to, ProposalKind kind) {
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
    };
    if (!valid) return ActionResult.fail(state, ActionError.diplomacyInvalid);

    final asked = kind == ProposalKind.alliance ? approvers(state, from, to) : {to};
    if (kind == ProposalKind.alliance) {
      if ({...d.groupOf(from), ...d.groupOf(to)}.length > Diplomacy.maxAlliance) {
        return ActionResult.fail(state, ActionError.groupTooBig);
      }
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
        for (final to in asked) Proposal(from, to, kind, state.turn),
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
      return ActionResult.ok(state.copyWith(
          diplomacy: d.copyWith(
              proposals: rest,
              consent: {...d.consent}..removeWhere((c) => c.startsWith('$from|')))));
    }

    switch (proposal.kind) {
      case ProposalKind.peace:
        if (d.status(from, player) != DiplomaticStatus.war) {
          return ActionResult.fail(state, ActionError.diplomacyInvalid);
        }
        return ActionResult.ok(_withoutProposals(
            state.copyWith(
                diplomacy: d.withRelation(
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
    if (members.length > Diplomacy.maxAlliance) {
      return ActionResult.fail(state, ActionError.groupTooBig);
    }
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
    return ActionResult.ok(state.copyWith(
        diplomacy: next.copyWith(traitors: {...next.traitors, player})));
  }

  // ---- the passing of the rounds ------------------------------------------------

  /// At the end of a round: pacts run out (into peace), old proposals lapse,
  /// and what concerns players who are out of the game goes away.
  static GameState endOfRound(GameState state) {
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

  static GameState _withoutProposals(GameState state, String a, String b) {
    final d = state.diplomacy;
    return state.copyWith(
        diplomacy: d.copyWith(
            proposals: d.proposals
                .where((p) => !((p.from == a && p.to == b) || (p.from == b && p.to == a)))
                .toList()));
  }
}
