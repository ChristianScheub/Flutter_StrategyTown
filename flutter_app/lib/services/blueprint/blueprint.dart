import 'package:game_core/game_core.dart';

/// One step of an architect's blueprint: a building on one tile, or a row of
/// walls or dams over several.
class BuildStep {
  /// Unique within the blueprints (so the screens can name a step).
  final int id;
  final BuildingType type;

  /// A row: the tiles in the order they are built. A building: its one tile.
  final List<Position> tiles;

  const BuildStep(this.id, this.type, this.tiles);

  static bool isRowType(BuildingType type) => type == BuildingType.wall || type == BuildingType.dam;

  bool get isRow => isRowType(type);
  Position get site => tiles.first;

  BuildStep withTiles(List<Position> tiles) => BuildStep(id, type, tiles);

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'tiles': [
          for (final t in tiles) [t.x, t.y]
        ],
      };

  static BuildStep? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final type = BuildingType.values.where((t) => t.name == json['type']).firstOrNull;
    final list = json['tiles'];
    if (id is! int || type == null || list is! List) return null;
    final tiles = [
      for (final t in list)
        if (t is List && t.length == 2 && t[0] is int && t[1] is int) Position(x: t[0] as int, y: t[1] as int)
    ];
    return tiles.isEmpty ? null : BuildStep(id, type, tiles);
  }

  static List<BuildStep> listFromJson(Object? json) =>
      json is List ? json.map(BuildStep.fromJson).whereType<BuildStep>().toList() : [];
}

/// The blueprint of one architect: what the architect builds, one step after
/// another.
class Blueprint {
  final String unitId;
  final String owner;
  final List<BuildStep> steps;

  /// Set by the player (or by commanding the architect by hand).
  final bool paused;

  const Blueprint({required this.unitId, required this.owner, this.steps = const [], this.paused = false});

  Blueprint copyWith({List<BuildStep>? steps, bool? paused}) =>
      Blueprint(unitId: unitId, owner: owner, steps: steps ?? this.steps, paused: paused ?? this.paused);

  Map<String, dynamic> toJson() => {
        'unit': unitId,
        'owner': owner,
        'paused': paused,
        'steps': [for (final s in steps) s.toJson()],
      };

  static Blueprint? fromJson(Object? json) {
    if (json is! Map) return null;
    final unit = json['unit'], owner = json['owner'];
    if (unit is! String || owner is! String) return null;
    return Blueprint(
        unitId: unit, owner: owner, steps: BuildStep.listFromJson(json['steps']), paused: json['paused'] == true);
  }
}

/// A blueprint whose architect is gone: it waits for the player's decision.
class OrphanBlueprint {
  /// The number of the architect who had it.
  final int number;
  final String owner;
  final List<BuildStep> steps;

  /// The player keeps it for the next new architect.
  final bool forNext;

  const OrphanBlueprint({required this.number, required this.owner, required this.steps, this.forNext = false});

  OrphanBlueprint keepForNext() => OrphanBlueprint(number: number, owner: owner, steps: steps, forNext: true);

  Map<String, dynamic> toJson() => {
        'number': number,
        'owner': owner,
        'forNext': forNext,
        'steps': [for (final s in steps) s.toJson()],
      };

  static OrphanBlueprint? fromJson(Object? json) {
    if (json is! Map) return null;
    final number = json['number'], owner = json['owner'];
    if (number is! int || owner is! String) return null;
    final steps = BuildStep.listFromJson(json['steps']);
    if (steps.isEmpty) return null;
    return OrphanBlueprint(number: number, owner: owner, steps: steps, forNext: json['forNext'] == true);
  }
}
