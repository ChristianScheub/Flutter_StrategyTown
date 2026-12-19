import 'package:equatable/equatable.dart';
import '../map/world_style.dart';

import 'game_events.dart';

/// How much of the map is shown when a game starts (the player can zoom
/// further in or out at any time). The map itself is generated as you go.
enum MapSize {
  small('Small', 'Close view: about 14 x 8 tiles.', 1.0),
  medium('Medium', 'About 22 x 12 tiles.', 0.65),
  large('Large', 'Wide view: about 35 x 20 tiles.', 0.4);

  final String label;
  final String description;

  /// Zoom factor at the start (1 = full size tiles).
  final double initialZoom;

  const MapSize(this.label, this.description, this.initialZoom);
}

/// How far apart the players start.
enum StartDistance {
  near('Near', 10),
  medium('Medium', 22),
  far('Far', 40),
  huge('Huge', 70);

  final String label;

  /// Radius of the circle the start positions lie on (two players are twice
  /// this far apart).
  final int radius;

  const StartDistance(this.label, this.radius);
}

/// How far apart two cities must stand, whoever founds them. The ordinary
/// rule only keeps a new city off the land of another (about five to seven
/// tiles between two city centres); a wider setting keeps whole stretches of
/// land between the cities, so every city has room of its own.
enum CitySpacing {
  /// Only the land of a city is closed to a new city.
  close('Close', 0),
  normal('Normal', 9),
  wide('Wide', 12),
  vast('Vast', 16);

  final String label;

  /// The least distance between two city centres, counted in tiles the way
  /// the computer players count (|dx| + |dy|). 0: no rule beyond the land.
  final int gap;

  const CitySpacing(this.label, this.gap);
}

/// How deep the diplomacy goes.
enum DiplomacyMode {
  /// War, peace, pacts and alliances as ever: the computer players answer by
  /// the strength of the armies, and only a left alliance is remembered.
  classic('Classic'),

  /// Incidents (conquests, declarations of war, broken treaties, troops on
  /// foreign land) are remembered, fade over time and shape the opinion every
  /// player has of every other, and each player's reputation.
  deep('Deep');

  final String label;
  const DiplomacyMode(this.label);
}

/// What the player chooses before a game: the opponents (each with a
/// difficulty), how much is shown, and how far away they start.
class GameSetup extends Equatable {
  static const int minOpponents = 1;
  static const int maxOpponents = 8;

  /// The difficulty of each opponent, by name (`AiDifficulty.name`).
  final List<String> levels;

  /// The play style of each opponent, by doctrine name (`Doctrine.name`: rusher,
  /// turtle, boomer, skyAndSea, raider, balanced), or null to let the opponent
  /// choose its style by itself as the game goes. Only levels that play doctrines
  /// (see `AiDifficulty.allowsPlaystyle`) use it. Kept as long as [levels]: a
  /// shorter list counts as null for the rest.
  final List<String?> styles;
  final MapSize mapSize;
  final StartDistance distance;

  /// Fog of war: nobody knows where the others are until they see them.
  final bool fogOfWar;

  /// How far apart cities must stand (see [CitySpacing]).
  final CitySpacing citySpacing;

  /// How deep the diplomacy goes (see [DiplomacyMode]).
  final DiplomacyMode diplomacy;

  /// How the world is generated (see [WorldStyle]).
  final WorldStyle worldStyle;
  /// How often random events happen (see [EventFrequency]); off by default.
  final EventFrequency events;

  /// How often the sky strikes (meteorites); only when [events] is on. Off by
  /// default (a switch of its own, see [EventFrequency]).
  final EventFrequency sky;

  /// The scenario to play instead of a free game (`TileMap.europeScenario`), or
  /// null. A scenario has a fixed map and a start of its own; then `levels[0]` is
  /// the level of all computer players.
  final String? scenario;

  /// The country the player plays in a scenario (`EuropeNation.id`).
  final String? nation;

  const GameSetup({
    this.levels = const ['easy'],
    this.styles = const [],
    this.mapSize = MapSize.medium,
    this.distance = StartDistance.medium,
    this.fogOfWar = false,
    this.citySpacing = CitySpacing.close,
    this.diplomacy = DiplomacyMode.classic,
    this.worldStyle = WorldStyle.realistic,
    this.events = EventFrequency.off,
    this.sky = EventFrequency.off,
    this.scenario,
    this.nation,
  });

  int get opponents => levels.length;

  /// The play style of opponent [i] (0-based), or null for "chooses itself".
  String? styleOf(int i) => i < styles.length ? styles[i] : null;

  GameSetup copyWith(
      {List<String>? levels, List<String?>? styles, MapSize? mapSize, StartDistance? distance, bool? fogOfWar, CitySpacing? citySpacing, DiplomacyMode? diplomacy, WorldStyle? worldStyle, EventFrequency? events, EventFrequency? sky, String? scenario, String? nation}) {
    final nextLevels = _fit(levels ?? this.levels);
    return GameSetup(
      levels: nextLevels,
      styles: [for (var i = 0; i < nextLevels.length; i++) (styles ?? this.styles).elementAtOrNull(i)],
      mapSize: mapSize ?? this.mapSize,
      distance: distance ?? this.distance,
      fogOfWar: fogOfWar ?? this.fogOfWar,
      citySpacing: citySpacing ?? this.citySpacing,
      diplomacy: diplomacy ?? this.diplomacy,
      worldStyle: worldStyle ?? this.worldStyle,
      events: events ?? this.events,
      sky: sky ?? this.sky,
      scenario: scenario ?? this.scenario,
      nation: nation ?? this.nation,
    );
  }

  /// The same setup with [count] opponents; new ones play on the level of the last.
  GameSetup withOpponents(int count) {
    final n = count.clamp(minOpponents, maxOpponents);
    final next = [...levels];
    final nextStyles = [for (var i = 0; i < levels.length; i++) styleOf(i)];
    while (next.length < n) {
      next.add(next.isEmpty ? 'easy' : next.last);
      nextStyles.add(null);
    }
    return copyWith(levels: next.take(n).toList(), styles: nextStyles.take(n).toList());
  }

  static List<String> _fit(List<String> levels) {
    if (levels.isEmpty) return const ['easy'];
    return levels.take(maxOpponents).toList();
  }

  Map<String, dynamic> toJson() => {
        'levels': levels,
        if (styles.any((s) => s != null)) 'styles': styles,
        'mapSize': mapSize.name,
        'distance': distance.name,
        if (fogOfWar) 'fogOfWar': true,
        if (citySpacing != CitySpacing.close) 'citySpacing': citySpacing.name,
        if (diplomacy != DiplomacyMode.classic) 'diplomacy': diplomacy.name,
        if (worldStyle != WorldStyle.realistic) 'worldStyle': worldStyle.name,
        if (events != EventFrequency.off) 'events': events.name,
        if (sky != EventFrequency.off) 'sky': sky.name,
        if (scenario != null) 'scenario': scenario,
        if (nation != null) 'nation': nation,
      };

  factory GameSetup.fromJson(Map<String, dynamic> json) => GameSetup(
        levels: _fit([...(json['levels'] as List? ?? const ['easy']).map((e) => e.toString())]),
        styles: [...(json['styles'] as List? ?? const []).map((e) => e?.toString())],
        mapSize: MapSize.values.firstWhere((m) => m.name == json['mapSize'], orElse: () => MapSize.medium),
        distance: StartDistance.values.firstWhere((d) => d.name == json['distance'], orElse: () => StartDistance.medium),
        fogOfWar: json['fogOfWar'] == true,
        citySpacing: CitySpacing.values.firstWhere((c) => c.name == json['citySpacing'], orElse: () => CitySpacing.close),
        diplomacy: DiplomacyMode.values.firstWhere((m) => m.name == json['diplomacy'], orElse: () => DiplomacyMode.classic),
        events: EventFrequency.values.firstWhere((e) => e.name == json['events'], orElse: () => EventFrequency.off),
        sky: EventFrequency.values.firstWhere((e) => e.name == json['sky'], orElse: () => EventFrequency.off),
        worldStyle: WorldStyle.values.firstWhere((w) => w.name == json['worldStyle'], orElse: () => WorldStyle.realistic),
        scenario: json['scenario'] as String?,
        nation: json['nation'] as String?,
      );

  @override
  List<Object?> get props => [levels, styles, mapSize, distance, fogOfWar, citySpacing, diplomacy, events, sky, worldStyle, scenario, nation];
}
