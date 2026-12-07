import '../../models/map/position.dart';

/// What the AI remembers between turns. Everything here can be rebuilt from
/// the game state, so losing it (new game, load) only costs a little time.
class AiMemory {
  /// Where each settler is heading to found a city.
  final Map<String, Position> settleTargets = {};

  /// Units that were chosen to build a specific building, and where.
  final Map<String, Position> buildSites = {};

  /// Units chosen as builders (so two workers do not build the same thing).
  final Set<String> builders = {};

  /// Drops entries of units that no longer exist.
  void forgetMissing(Set<String> liveUnitIds) {
    settleTargets.removeWhere((id, _) => !liveUnitIds.contains(id));
    buildSites.removeWhere((id, _) => !liveUnitIds.contains(id));
    builders.removeWhere((id) => !liveUnitIds.contains(id));
  }
}
