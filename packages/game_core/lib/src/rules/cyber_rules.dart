import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/research/player_research.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import 'action_result.dart';
import 'diplomacy_rules.dart';
import 'era_rules.dart';

/// Cyber warfare (arsenal concept, 6.2.5): a hack slows the research of one player for a fixed number of rounds.
///
/// **One stored value.** The hack writes `PlayerResearch.hackedUntil` of its target and nothing else; it is *active* while
/// `state.turn` is below it. The drag is **derived**: [baseDragPermille] times what the victim's technologies leave of it, and a research
/// tick is skipped by an integer pattern ([skipsTick]), so a hack draws no random number (N-01), stores no accumulator, needs no
/// round-end hook and survives a save (ADR-005, D-21). Hacks do not stack: a new one while one is active refreshes `hackedUntil`. The hack
/// also writes its author next to it (`PlayerResearch.hackedBy`, D-70), which only the hacker and a victim with `cryptography` get to read.
class CyberRules {
  CyberRules._();

  /// Rounds a hack lasts (proposal).
  static const int hackDuration = 10;

  /// Rounds before the same target can be hacked again, counted from the round of the last hack (proposal; per target, so one victim is
  /// not hacked by everybody at once).
  static const int hackCooldown = 8;

  /// Research ticks skipped per 1000 while a hack is active and the victim has no resistance (proposal). The most a hack takes: no
  /// resistance can make the drag larger, and the code asserts it, so a tuning mistake cannot freeze research.
  static const int baseDragPermille = 300;

  /// The highest resistance of a player in per mille (the drag is gone at 1000).
  static const int maxResistance = 1000;

  /// Percent of the cost of `cyber_warfare` (`EraRules.costOf`, in each resource of that technology) that one hack costs (proposal): a small share of one era
  /// VI technology, derived from the table that follows the cost factor of the era, and not a flat price that would be a thousandth of
  /// the research a hack delays (D-40).
  static const int priceShare = 5;

  /// The technology a target must have researched to be hacked: a player that stayed offline cannot be (and gets no research bonus
  /// from the Internet).
  static const String onlineTech = 'networks';

  /// The technology that lets a victim see who hacked it (D-70). With deep diplomacy the incident [IncidentKind.cyberAttack] is recorded as
  /// well, and only then.
  static const String attributionTech = 'cryptography';

  /// What the completed technologies of [player] take off a hack's drag, in per mille (the sum of their `hackResistance`, 0 to 1000).
  static int resistanceOf(PlayerResearch research, {TechTree tree = TechTree.standard}) {
    var sum = 0;
    for (final id in research.completed) {
      sum += tree.byId(id)?.hackResistance ?? 0;
    }
    return sum < 0 ? 0 : (sum > maxResistance ? maxResistance : sum);
  }

  /// Whether a hack on [research] is active in round [turn].
  static bool isHacked(PlayerResearch research, int turn) => turn < research.hackedUntil;

  /// The drag of a player whose research is [research] in round [turn], in per mille: 0 while no hack is active, otherwise
  /// [baseDragPermille] less the resistance, so at most [baseDragPermille].
  static int dragFor(PlayerResearch research, int turn, {TechTree tree = TechTree.standard}) {
    if (!isHacked(research, turn)) return 0;
    final drag = baseDragPermille * (maxResistance - resistanceOf(research, tree: tree)) ~/ maxResistance;
    assert(drag >= 0 && drag <= baseDragPermille, 'a hack never takes more than $baseDragPermille per mille');
    return drag;
  }

  /// The research drag of [player] in per mille: zero while no hack is active. Derived, nothing is stored (D-21).
  static int dragOf(GameState state, String player, {TechTree tree = TechTree.standard}) =>
      dragFor(state.researchOf(player), state.turn, tree: tree);

  /// Whether the research tick of a university is skipped in [round] for a drag of [dragPermille]: true when the running sum of
  /// `round * drag / 1000` crosses a whole number in that round. Integer only, no random draw (ADR-005); the skipped ticks are spread
  /// evenly, so any ten rounds in a row skip exactly three at a drag of 300 and one or two at 150.
  static bool skipsTick(int round, int dragPermille) =>
      dragPermille > 0 && (round * dragPermille) ~/ 1000 > ((round - 1) * dragPermille) ~/ 1000;

  // ---- the command ---------------------------------------------------------------

  /// What one hack costs: [priceShare] percent of the cost of every resource of `cyber_warfare` (empty when [tree] has no such
  /// technology). Derived from the era table, so it follows the cost factor of era VI.
  static Map<ResourceType, int> priceOf({TechTree tree = TechTree.standard}) {
    final tech = _hackTech(tree);
    if (tech == null) return const {};
    return {for (final e in tech.cost.entries) e.key: e.value * priceShare ~/ 100};
  }

  /// The technology that carries `enablesHack` (the first one of [tree]).
  static Technology? _hackTech(TechTree tree) {
    for (final t in tree.technologies) {
      if (t.enablesHack) return t;
    }
    return null;
  }

  /// Whether the technology [techId] of [tree] lets its owner hack.
  static bool enablesHack(String techId, {TechTree tree = TechTree.standard}) => tree.byId(techId)?.enablesHack ?? false;

  /// Whether [playerId] may hack at all: a data centre of its own that still stands and a completed technology with `enablesHack`.
  static bool canHack(GameState state, String playerId, {TechTree tree = TechTree.standard}) {
    final done = state.researchOf(playerId).completed;
    if (!done.any((id) => enablesHack(id, tree: tree))) return false;
    return state.buildings.any((b) => b.ownerID == playerId && b.type == BuildingType.dataCentre);
  }

  /// The player that hacked [viewer], as [viewer] may know it: only a victim with [attributionTech] is told, and only while the hack runs
  /// (6.2.5 rule 3; no deep diplomacy is needed, only the incident needs it). Null for everybody else.
  static String? culpritSeenBy(GameState state, String viewer) {
    final research = state.researchOf(viewer);
    if (research.hackedBy.isEmpty || !isHacked(research, state.turn) || !research.completed.contains(attributionTech)) return null;
    return research.hackedBy;
  }

  /// The round in which the hack that runs on [research] was made (its end less [hackDuration]).
  static int hackRound(PlayerResearch research) => research.hackedUntil - hackDuration;

  /// The rivals [viewer] may list and hack from what it knows (the Cyber panel and the computer player): without fog of war every rival;
  /// with it the rivals it sees ([EraRules.visibleRivals], the same set that tells which research of the others it knows) and the one that
  /// hacked it while it can name it. A rival that was never seen is not listed, and whether it is online is not told.
  static Set<String> knownRivals(GameState state, String viewer) {
    final seen = EraRules.visibleRivals(state, viewer);
    final culprit = culpritSeenBy(state, viewer);
    if (culprit == null || seen.contains(culprit) || state.isEliminated(culprit)) return seen;
    return {...seen, culprit};
  }

  /// Rounds from now until [target] may be hacked again (0: now). Derived from `hackedUntil`: the last hack was made [hackDuration]
  /// rounds before it ended.
  static int cooldownLeft(GameState state, String target) {
    final until = state.researchOf(target).hackedUntil;
    if (until <= 0) return 0;
    final left = until - hackDuration + hackCooldown - state.turn;
    return left > 0 ? left : 0;
  }

  /// Why [playerId] cannot hack [target] now, or null (the order of 6.2.5 rule 1): what the actor lacks, whom it may not hack, a target
  /// that is offline, the target's cooldown, the price.
  static ActionError? check(GameState state, String playerId, String target, {TechTree tree = TechTree.standard}) {
    if (!canHack(state, playerId, tree: tree)) return ActionError.hackUnavailable;
    if (target == playerId ||
        !state.playerManager.playerIds.contains(target) ||
        state.isEliminated(target) ||
        state.diplomacy.alliesOf(playerId).contains(target)) {
      return ActionError.hackTargetInvalid;
    }
    if (!state.researchOf(target).completed.contains(onlineTech)) return ActionError.notOnline;
    if (cooldownLeft(state, target) > 0) return ActionError.hackCooldown;
    if (!state.getPlayerResources(playerId).hasEnoughMultiple(priceOf(tree: tree))) return ActionError.notEnoughResources;
    return null;
  }

  /// [playerId] hacks the research of [target]: pays [priceOf], sets `hackedUntil` of the target to [hackDuration] rounds from now (a hack
  /// that is still active is refreshed and nothing else: hacks do not stack), writes the author next to it (`hackedBy`, which only the
  /// hacker and a victim with [attributionTech] get to read, [culpritSeenBy]) and, when the target has [attributionTech] and the game has
  /// deep diplomacy, records the incident [IncidentKind.cyberAttack]. Draws no random number.
  static ActionResult hack(GameState state, String playerId, String target, {TechTree tree = TechTree.standard}) {
    final error = check(state, playerId, target, tree: tree);
    if (error != null) return ActionResult.fail(state, error);
    final paid = state.updatePlayerResources(playerId, state.getPlayerResources(playerId).subtractMultiple(priceOf(tree: tree)));
    final victim = paid.researchOf(target);
    var next = paid.copyWith(research: {...paid.research, target: victim.copyWith(hackedUntil: paid.turn + hackDuration, hackedBy: playerId)});
    if (victim.completed.contains(attributionTech)) next = DiplomacyRules.recordCyberAttack(next, playerId, target);
    return ActionResult.ok(next);
  }
}
