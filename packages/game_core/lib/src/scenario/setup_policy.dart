import '../models/game/game_setup.dart';
import 'setup_option.dart';

/// What a scenario says about the set-up a player may make. `GameSetup` stays the one value the screens and the start work
/// with; the policy only constrains it: the [preset] is where a player starts (the remembered set-up of a first visit), an
/// option in [fixed] always has the preset's value (shown, not changeable), one in [hidden] is not offered (it keeps the
/// value the set-up has). What a kind of start cannot use at all is hidden by the kind itself (`Scenario.hiddenOptions`),
/// so a scenario author never repeats it.
final class SetupPolicy {
  const SetupPolicy({this.preset = const GameSetup(), this.fixed = const {}, this.hidden = const {}});

  /// Everything free: the free game's policy.
  static const SetupPolicy free = SetupPolicy();

  final GameSetup preset;
  final Set<SetupOption> fixed;
  final Set<SetupOption> hidden;

  /// [setup] with every fixed option taken from the preset. Every start of a scenario goes through it (a screen, a tool, a
  /// test and a stale remembered set-up alike).
  GameSetup enforce(GameSetup setup) => fixed.fold(setup, (s, option) => option.copy(preset, s));
}
