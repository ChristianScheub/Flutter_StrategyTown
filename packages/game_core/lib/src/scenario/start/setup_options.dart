import '../../models/game/game_events.dart';
import '../../models/game/game_setup.dart';
import '../../models/game/game_state.dart';
import 'start_options.dart';

/// The options of a set-up as plain functions on the game state: one per option, each one pure (a new state, or the
/// same one when nothing changes). The notifier's setters delegate to them and [apply] is their composition, so
/// an option has one definition however a game is started (a start, a tool, a test).
abstract final class SetupOptions {
  /// Fog of war on or off (off forgets what was remembered).
  static GameState fogOfWar(GameState s, bool on) {
    if (s.fogOfWar == on) return s;
    return on ? s.copyWith(fogOfWar: true) : s.copyWith(fogOfWar: false, fogMemory: const {});
  }

  /// The least distance between two city centres.
  static GameState cityGap(GameState s, int gap) => s.cityGap == gap ? s : s.copyWith(cityGap: gap);

  static GameState researchVictory(GameState s, bool on) {
    final enabled = s.scenario != null || on;
    return s.researchVictory == enabled ? s : s.copyWith(researchVictory: enabled);
  }

  /// Coalitions against a leader on or off (off forgets the pledges given).
  static GameState coalitions(GameState s, bool on) {
    if (s.coalitions == on) return s;
    return on
        ? s.copyWith(coalitions: true)
        : s.copyWith(coalitions: false, diplomacy: s.diplomacy.copyWith(pledges: const []));
  }

  /// How often random events happen.
  static GameState eventFrequency(GameState s, EventFrequency f) => s.eventFrequency == f ? s : s.copyWith(eventFrequency: f);

  /// How often the sky strikes.
  static GameState skyFrequency(GameState s, EventFrequency f) => s.skyFrequency == f ? s : s.copyWith(skyFrequency: f);

  /// All the options of [setup] applied to [s], in the order the starts have always applied them: fog of war, city
  /// spacing, events, and the sky (which only strikes when events are on).
  static GameState apply(GameState s, GameSetup setup) => applyTo(s, StartOptions.of(setup));

  /// The same for options that are already resolved (see [StartOptions]).
  static GameState applyTo(GameState s, StartOptions options) {
    var next = fogOfWar(s, options.fogOfWar);
    next = researchVictory(next, options.researchVictory);
    next = coalitions(next, options.coalitions);
    next = cityGap(next, options.cityGap);
    next = eventFrequency(next, options.events);
    return skyFrequency(next, options.sky);
  }
}
