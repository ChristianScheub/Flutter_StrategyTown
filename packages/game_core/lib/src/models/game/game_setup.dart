import 'package:equatable/equatable.dart';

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
  far('Far', 40);

  final String label;

  /// Radius of the circle the start positions lie on (two players are twice
  /// this far apart).
  final int radius;

  const StartDistance(this.label, this.radius);
}

/// What the player chooses before a game: the opponents (each with a
/// difficulty), how much is shown, and how far away they start.
class GameSetup extends Equatable {
  static const int minOpponents = 1;
  static const int maxOpponents = 8;

  /// The difficulty of each opponent, by name (`AiDifficulty.name`).
  final List<String> levels;
  final MapSize mapSize;
  final StartDistance distance;

  const GameSetup({
    this.levels = const ['easy'],
    this.mapSize = MapSize.medium,
    this.distance = StartDistance.medium,
  });

  int get opponents => levels.length;

  GameSetup copyWith({List<String>? levels, MapSize? mapSize, StartDistance? distance}) => GameSetup(
        levels: _fit(levels ?? this.levels),
        mapSize: mapSize ?? this.mapSize,
        distance: distance ?? this.distance,
      );

  /// The same setup with [count] opponents; new ones play on the level of the last.
  GameSetup withOpponents(int count) {
    final n = count.clamp(minOpponents, maxOpponents);
    final next = [...levels];
    while (next.length < n) {
      next.add(next.isEmpty ? 'easy' : next.last);
    }
    return copyWith(levels: next.take(n).toList());
  }

  static List<String> _fit(List<String> levels) {
    if (levels.isEmpty) return const ['easy'];
    return levels.take(maxOpponents).toList();
  }

  Map<String, dynamic> toJson() => {
        'levels': levels,
        'mapSize': mapSize.name,
        'distance': distance.name,
      };

  factory GameSetup.fromJson(Map<String, dynamic> json) => GameSetup(
        levels: _fit([...(json['levels'] as List? ?? const ['easy']).map((e) => e.toString())]),
        mapSize: MapSize.values.firstWhere((m) => m.name == json['mapSize'], orElse: () => MapSize.medium),
        distance: StartDistance.values.firstWhere((d) => d.name == json['distance'], orElse: () => StartDistance.medium),
      );

  @override
  List<Object?> get props => [levels, mapSize, distance];
}
