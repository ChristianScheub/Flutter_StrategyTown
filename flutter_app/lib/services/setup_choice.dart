import 'package:game_core/game_core.dart';

/// What a player chose on the set-up screen: the set-up, and for a scenario the faction played (null in a free game).
/// It is what the screen pops with, what the start takes and what is remembered per scenario.
class SetupChoice {
  const SetupChoice(this.setup, [this.faction]);

  final GameSetup setup;
  final String? faction;

  @override
  bool operator ==(Object other) => other is SetupChoice && other.setup == setup && other.faction == faction;

  @override
  int get hashCode => Object.hash(setup, faction);

  @override
  String toString() => 'SetupChoice($setup, $faction)';
}
