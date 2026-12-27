import 'package:equatable/equatable.dart';

import '../map/position.dart';

/// An aircraft in the air over [centre] until its owner's next turn begins. It keeps its base and its seat; for sight,
/// detection, interception and being shot at it is at [centre].
class Patrol extends Equatable {
  final String unitId;
  final String ownerId;
  final Position centre;

  const Patrol({required this.unitId, required this.ownerId, required this.centre});

  @override
  List<Object?> get props => [unitId, ownerId, centre];

  Map<String, dynamic> toJson() => {'unitId': unitId, 'ownerId': ownerId, 'x': centre.x, 'y': centre.y};

  factory Patrol.fromJson(Map<String, dynamic> json) => Patrol(
        unitId: json['unitId'] as String,
        ownerId: json['ownerId'] as String,
        centre: Position(x: json['x'] as int, y: json['y'] as int),
      );
}

/// What a scouting flight uncovered for [playerId]: the tiles within [radius] of [centre], until its next turn begins.
class Reveal extends Equatable {
  final String playerId;
  final Position centre;
  final int radius;

  const Reveal({required this.playerId, required this.centre, required this.radius});

  @override
  List<Object?> get props => [playerId, centre, radius];

  Map<String, dynamic> toJson() => {'playerId': playerId, 'x': centre.x, 'y': centre.y, 'radius': radius};

  factory Reveal.fromJson(Map<String, dynamic> json) => Reveal(
        playerId: json['playerId'] as String,
        centre: Position(x: json['x'] as int, y: json['y'] as int),
        radius: json['radius'] as int,
      );
}
