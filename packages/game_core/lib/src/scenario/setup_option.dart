import '../models/game/game_setup.dart';

/// One choice of the set-up that a screen offers and a scenario may fix or hide (see `SetupPolicy`, PR 7). It knows which
/// part of a [GameSetup] it is, so the part can be copied from one set-up to another: a scenario that fixes the fog of
/// war takes that one value from its preset and leaves the rest of what the player chose.
///
/// A new option is one line here, its field in `GameSetup` and one row of the options panel.
enum SetupOption {
  /// How many computer players there are and the level and play style of each (a free game).
  rivals(_rivals),

  /// How far apart the players start (a free game).
  distance(_distance),

  /// The smallest gap between two cities.
  citySpacing(_citySpacing),

  /// How much of the map the first view shows.

  /// Whether the player sees only what the units and buildings see.
  fogOfWar(_fogOfWar),
  researchVictory(_researchVictory),

  /// Whether computer players may team up against a player who pulls ahead.
  coalitions(_coalitions),

  /// The kind of generated world (a free game).
  worldStyle(_worldStyle),

  /// How often random events happen.
  events(_events),

  /// How often meteorites fall (only with events on).
  sky(_sky);

  const SetupOption(this.copy);

  /// [to] with this option taken from [from] and everything else as it is in [to].
  final GameSetup Function(GameSetup from, GameSetup to) copy;
}

GameSetup _rivals(GameSetup from, GameSetup to) =>
    to.copyWith(levels: from.levels, styles: [for (var i = 0; i < from.opponents; i++) from.styleOf(i)]);
GameSetup _distance(GameSetup from, GameSetup to) => to.copyWith(distance: from.distance);
GameSetup _citySpacing(GameSetup from, GameSetup to) => to.copyWith(citySpacing: from.citySpacing);
GameSetup _researchVictory(GameSetup from, GameSetup to) => to.copyWith(researchVictory: from.researchVictory);
GameSetup _coalitions(GameSetup from, GameSetup to) => to.copyWith(coalitions: from.coalitions);
GameSetup _fogOfWar(GameSetup from, GameSetup to) => to.copyWith(fogOfWar: from.fogOfWar);
GameSetup _worldStyle(GameSetup from, GameSetup to) => to.copyWith(worldStyle: from.worldStyle);
GameSetup _events(GameSetup from, GameSetup to) => to.copyWith(events: from.events);
GameSetup _sky(GameSetup from, GameSetup to) => to.copyWith(sky: from.sky);
