import 'package:game_core/game_core.dart';

/// What a player chose on the set-up screen: the set-up, and for a scenario the faction played (null in a free game).
/// It is what the screen pops with, what the start takes and what is remembered per scenario.
class SetupChoice {
  const SetupChoice(this.setup, [this.faction, this.drawn, this.mapKey, this.endless = false]);

  final GameSetup setup;
  final String? faction;

  /// The player's map the free game is played on, its key in the library, and whether the world goes on beyond it (see
  /// `CirclePlan`); null and false for a random world.
  final DrawnMap? drawn;
  final String? mapKey;
  final bool endless;

  @override
  bool operator ==(Object other) =>
      other is SetupChoice &&
      other.setup == setup &&
      other.faction == faction &&
      other.drawn?.id == drawn?.id &&
      other.mapKey == mapKey &&
      other.endless == endless;

  @override
  int get hashCode => Object.hash(setup, faction, drawn?.id, mapKey, endless);

  @override
  String toString() => 'SetupChoice($setup, $faction, ${drawn?.id}, endless: $endless)';
}
