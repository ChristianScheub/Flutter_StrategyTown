import '../../models/game/game_events.dart';
import '../../models/game/game_setup.dart';

/// The options a start applies to the game it makes (the ones that are plain fields of the game state): what a set-up chooses
/// (fog of war, the spacing of cities, deep diplomacy, events, the sky) without the choices that are about who plays and where.
final class StartOptions {
  const StartOptions({
    this.fogOfWar = false,
    this.researchVictory = true,
    this.cityGap = 0,
    this.diplomacyDeep = false,
    this.events = EventFrequency.off,
    this.sky = EventFrequency.off,
  });

  /// The options of a set-up of the player; the sky only strikes when events are on.
  factory StartOptions.of(GameSetup setup) => StartOptions(
        fogOfWar: setup.fogOfWar,
        researchVictory: setup.researchVictory,
        cityGap: setup.citySpacing.gap,
        diplomacyDeep: setup.diplomacy == DiplomacyMode.deep,
        events: setup.events,
        sky: setup.events.isOn ? setup.sky : EventFrequency.off,
      );

  final bool fogOfWar;
  final bool researchVictory;
  final int cityGap;
  final bool diplomacyDeep;
  final EventFrequency events;
  final EventFrequency sky;
}
