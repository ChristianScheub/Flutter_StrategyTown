import 'package:game_core/ai_support.dart';

/// What the planner remembers from the turns before: how long its signals have held, the ways it has found, what it
/// has seen of the others and the phase it was in (see AiPlan).
class PlannerMemory {
  /// Since when each signal of the plan has held without a break (see [held]).
  final Map<String, int> _signalSince = {};

  /// Whether [cond] has held for at least [rounds] rounds in a row by [turn]
  /// (at once for 0): how a level's reaction time delays its answers. Asked
  /// every turn for each signal, so a break starts the count again.
  bool held(String signal, bool cond, int turn, int rounds) {
    if (!cond) {
      _signalSince.remove(signal);
      return false;
    }
    final since = _signalSince.putIfAbsent(signal, () => turn);
    return turn - since >= rounds;
  }

  /// The number of cities on the map when it last changed, and since when it
  /// has been that: a long stand-off makes the AI bolder (see [impatience]).
  int citySignature = -1;
  int citiesChangedTurn = 0;

  /// 0 to 0.4: how much lower the bar for an attack is after a long time
  /// without a city changing hands (a war that goes nowhere is not won by waiting).
  double impatience(int turn) => ((turn - citiesChangedTurn - 40) / 300).clamp(0.0, 0.5);

  /// The wall chosen to break through for a target ("x,y"): (turn, building id).
  final Map<String, (int, String?)> breachCache = {};

  /// The enemy cities (by tile key) the army can
  /// reach by land (water only crossed on dams; buildings left out, a wall
  /// can be broken), and the round that was worked out.
  int landReachTurn = -1000;
  Position? landReachFrom;
  final Map<int, bool> landReach = {};

  /// With no city in reach by land, the nearest
  /// building of the rival that is (or null), the round and the place it was
  /// worked out from.
  Position? landOther;
  int landOtherTurn = -1000;
  Position? landOtherFrom;

  /// Phase of the last turn and since when it has been that phase, so the AI
  /// does not flip between phases every turn.
  String lastPhase = '';
  int phaseSince = 0;

  /// Next logic: the largest defence (army, without towers) seen of each rival,
  /// with the turn it was seen; it fades while out of sight (see AiPlan).
  final Map<String, (int, double)> seenDefence = {};

  /// Next logic: rounds in a row an attack under way was not ready any more.
  int attackNotReady = 0;

  /// The city the campaign went for last round (next logic: it is kept
  /// unless another one is clearly better).
  Position? lastCampaign;

  /// The largest army (fighters) seen of each other player: (turn, count).
  final Map<String, (int, double)> seenArmies = {};
}
