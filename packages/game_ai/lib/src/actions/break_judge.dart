import 'package:game_core/ai_support.dart';

import '../dials/ai_levels.dart';
import '../dials/ai_profile.dart';
import '../session/turn_context.dart';

/// Which towers and cities are worth hitting for a soldier of the computer player: the army's strength for a tower, and a
/// city that costs nothing to hit. Each answer is kept until [forget].
final class BreakJudge {
  BreakJudge(this.turn);

  final TurnContext turn;

  final Map<String, bool> _breakable = {}, _anyway = {};

  /// Drops what was judged: the army has moved.
  void forget() {
    _breakable.clear();
    _anyway.clear();
  }

  bool canBreak(Building tower) => _breakable[tower.id] ??= turn.view.canBreak(tower);

  /// A city centre does not shoot: with no tower covering it, the units that
  /// reach it lose nothing, so a player that plays to win hits it however many
  /// rounds the breach takes (the army only needs to do more than the repair).
  bool takenAnyway(Building b) => _anyway[b.id] ??= _takenAnyway(b);

  bool _takenAnyway(Building b) {
    if (b.type != BuildingType.cityCenter || !turn.plan.profile.has(AiLevels.playsToWin) || !AiExperiment.on('openCity')) return false;
    final v = turn.view;
    return !v.inTowerRange(b.position) && v.roundsToBreach(b) != null;
  }

  /// Whether a tower that is not in breach, or a city, may be hit.
  bool mayBreak(Building tower) => canBreak(tower) || takenAnyway(tower);
}
