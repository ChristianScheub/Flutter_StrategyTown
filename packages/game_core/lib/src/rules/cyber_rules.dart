import '../models/game/game_state.dart';
import '../models/research/player_research.dart';
import '../models/research/technology.dart';

/// Cyber warfare (arsenal concept, 6.2.5): a hack slows the research of one player for a fixed number of rounds.
///
/// **One stored value.** The hack writes `PlayerResearch.hackedUntil` of its target and nothing else; it is *active* while
/// `state.turn` is below it. The drag is **derived**: [baseDragPermille] times what the victim's technologies leave of it, and a research
/// tick is skipped by an integer pattern ([skipsTick]), so a hack draws no random number (N-01), stores no accumulator, needs no
/// round-end hook and survives a save (ADR-005, D-21). Hacks do not stack: a new one while one is active refreshes `hackedUntil`.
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
}
