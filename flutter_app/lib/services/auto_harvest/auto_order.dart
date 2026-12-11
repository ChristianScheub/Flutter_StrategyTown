import 'package:game_core/game_core.dart';

/// A standing order for one unit of the human player. Either
/// - harvest [resource] every turn, walking on to the next tile with it when
///   one is empty (auto-harvest), or
/// - walk to [destination] over as many turns as it takes (travel), and on
///   arrival build [build] there if one is given (waiting there until the
///   player can pay for it).
///
/// The order lives only in the app (not in the game state): it is carried out
/// with the ordinary commands a player could give by hand.
class AutoOrder {
  /// What to harvest (auto-harvest), null for a travel order.
  final ResourceType? resource;

  /// Where to go (travel), null for an auto-harvest order.
  final Position? destination;

  /// What to build on arrival (travel), null: just go there.
  final BuildingType? build;

  /// The march this travel order belongs to: all units with the same group
  /// walk together, at the pace of the slowest (null: the unit goes alone).
  final String? group;

  const AutoOrder(ResourceType this.resource)
      : destination = null,
        build = null,
        group = null;

  const AutoOrder.travel(Position this.destination, {this.build, this.group}) : resource = null;

  bool get isHarvest => resource != null;
  bool get isTravel => destination != null;

  /// Part of a march (several units walking together).
  bool get isMarch => group != null;

  Map<String, dynamic> toJson() => isTravel
      ? {
          'travel': {'x': destination!.x, 'y': destination!.y},
          if (build != null) 'build': build!.name,
          if (group != null) 'group': group,
        }
      : {'resource': resource!.name};

  /// The order in [json], or null when it cannot be read.
  static AutoOrder? fromJson(Object? json) {
    if (json is! Map) return null;
    final travel = json['travel'];
    if (travel is Map) {
      final x = travel['x'], y = travel['y'];
      if (x is! int || y is! int) return null;
      // An unknown building (or none, as in older saves): just go there.
      final name = json['build'];
      BuildingType? build;
      for (final type in BuildingType.values) {
        if (type.name == name) build = type;
      }
      final group = json['group'];
      return AutoOrder.travel(Position(x: x, y: y), build: build, group: group is String ? group : null);
    }
    final name = json['resource'];
    for (final type in ResourceType.values) {
      if (type.name == name) return AutoOrder(type);
    }
    return null;
  }

  /// All [orders] as JSON, keyed by unit id (sorted, so the text is stable).
  static Map<String, dynamic> encodeAll(Map<String, AutoOrder> orders) {
    final ids = orders.keys.toList()..sort();
    return {for (final id in ids) id: orders[id]!.toJson()};
  }

  /// The orders in [json]; entries that cannot be read are left out.
  static Map<String, AutoOrder> decodeAll(Object? json) {
    final out = <String, AutoOrder>{};
    if (json is! Map) return out;
    for (final entry in json.entries) {
      final order = fromJson(entry.value);
      if (entry.key is String && order != null) out[entry.key as String] = order;
    }
    return out;
  }

  @override
  bool operator ==(Object other) =>
      other is AutoOrder &&
      other.resource == resource &&
      other.destination == destination &&
      other.build == build &&
      other.group == group;

  @override
  int get hashCode => Object.hash(resource, destination, build, group);

  @override
  String toString() => isTravel
      ? 'AutoOrder.travel(${destination!.x},${destination!.y}${build == null ? '' : ', build: ${build!.name}'}'
          '${group == null ? '' : ', group: $group'})'
      : 'AutoOrder(${resource!.name})';
}
