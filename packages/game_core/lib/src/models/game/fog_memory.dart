import 'package:equatable/equatable.dart';

import '../buildings/building.dart';

/// A building of another player as it looked when it was last seen.
class RememberedBuilding extends Equatable {
  final Building building;

  /// The round it was last seen in.
  final int round;

  const RememberedBuilding(this.building, this.round);

  @override
  List<Object?> get props => [building, round];
}

/// What one player remembers in a game with fog of war: the buildings of the
/// others it has seen, by building id, as they were when last seen.
class FogMemory extends Equatable {
  final Map<String, RememberedBuilding> buildings;

  const FogMemory([this.buildings = const {}]);

  static const FogMemory empty = FogMemory();

  bool get isEmpty => buildings.isEmpty;

  Map<String, dynamic> toJson() => {
        for (final e in buildings.entries)
          e.key: {'round': e.value.round, 'building': e.value.building.toJson()},
      };

  factory FogMemory.fromJson(Map<String, dynamic>? json, Building Function(Map<String, dynamic>) buildingFromJson) {
    if (json == null || json.isEmpty) return empty;
    return FogMemory({
      for (final e in json.entries)
        e.key: RememberedBuilding(
          buildingFromJson((e.value as Map<String, dynamic>)['building'] as Map<String, dynamic>),
          (e.value as Map<String, dynamic>)['round'] as int,
        ),
    });
  }

  @override
  List<Object?> get props => [buildings];
}
