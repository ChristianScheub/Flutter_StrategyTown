import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';


/// How a unit explores on its own (see `AutoExploreService`).
enum ExploreMode {
  /// Always to the nearest edge of the known world, fanning out from home.
  outward('Fan out', 'Always to the nearest unknown land, away from home.'),

  /// Round the circle the players start on, looking for rivals.
  rivals('Find rivals', 'Walks the circle the players start on, as the computer players do.'),

  /// Along the shore: boats keep to the coast and its islands.
  coast('Follow the coast', 'Keeps to the shore and its islands. For boats.');

  final String _label, _help;
  const ExploreMode(this._label, this._help);

  String get label => tr('exploreMode:$name.title', fallback: _label);
  String get help => tr('exploreMode:$name.help', fallback: _help);
}

/// A standing order for one unit of the human player. Either
/// - harvest [resource] every turn, walking on to the next tile with it when
///   one is empty (auto-harvest), or
/// - explore the unknown on its own, as [explore] says (auto-explore), or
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

  /// The own ship the unit is to board (travel), by id: [destination] is where that ship lies and follows it (null: an ordinary trip).
  final String? boat;

  /// Attack the building on [destination] (travel): walk up to it and take it, or strike it every turn, until it is taken or gone.
  final bool assault;

  /// The building a march is going for: a unit that has arrived beside it attacks it (an [assault] order on it).
  final Position? then;

  /// Travel on although enemies are in reach (the player said "Go anyway").
  final bool anyway;

  /// The march this travel order belongs to: all units with the same group
  /// walk together, at the pace of the slowest (null: the unit goes alone).
  final String? group;

  /// Set for a travel order to the rally point of the building the unit was trained in (that building's id, see
  /// `RallyRunner`): the player's wish, so it counts as theirs ([auto] is false); the unit waits at its destination.
  final String? rallyFrom;
  bool get rally => rallyFrom != null;

  /// How to explore (auto-explore), null for the other orders.
  final ExploreMode? explore;

  /// Which way round the circle of the starts the unit searches (1 or -1),
  /// only for [ExploreMode.rivals].
  final int way;

  /// Who gave the order: false the player, true the autopilot (an order of the
  /// player always wins: the autopilot never replaces or cancels one).
  final bool auto;

  const AutoOrder(ResourceType this.resource, {this.auto = false})
      : destination = null,
        assault = false,
        then = null,
        boat = null,
        anyway = false,
        build = null,
        group = null,
        rallyFrom = null,
        explore = null,
        way = 1;

  const AutoOrder.travel(Position this.destination,
      {this.build, this.group, this.anyway = false, this.auto = false, this.rallyFrom, this.boat, this.assault = false, this.then})
      : resource = null,
        explore = null,
        way = 1;

  const AutoOrder.explore(ExploreMode this.explore, {this.way = 1, this.auto = false})
      : resource = null,
        assault = false,
        then = null,
        boat = null,
        anyway = false,
        destination = null,
        build = null,
        group = null,
        rallyFrom = null;

  bool get isHarvest => resource != null;
  bool get isTravel => destination != null;
  bool get isExplore => explore != null;

  /// Part of a march (several units walking together).
  bool get isMarch => group != null;

  /// The order as the autopilot's: the same, marked as given by it.
  AutoOrder byAutopilot() => isExplore
      ? AutoOrder.explore(explore!, way: way, auto: true)
      : isTravel
          ? AutoOrder.travel(destination!, build: build, group: group, anyway: anyway, auto: true, rallyFrom: rallyFrom, boat: boat, assault: assault, then: then)
          : AutoOrder(resource!, auto: true);

  Map<String, dynamic> toJson() => {..._core(), if (auto) 'auto': true};

  Map<String, dynamic> _core() => isExplore
      ? {'explore': explore!.name, if (way != 1) 'way': way}
      : isTravel
      ? {
          'travel': {'x': destination!.x, 'y': destination!.y},
          if (build != null) 'build': build!.name,
          if (group != null) 'group': group,
          if (anyway) 'anyway': true,
          if (rallyFrom != null) 'rally': rallyFrom,
          if (boat != null) 'boat': boat,
          if (assault) 'assault': true,
          if (then != null) 'then': {'x': then!.x, 'y': then!.y},
        }
      : {'resource': resource!.name};

  /// The order in [json], or null when it cannot be read.
  static AutoOrder? fromJson(Object? json) {
    final order = _read(json);
    return order != null && json is Map && json['auto'] == true ? order.byAutopilot() : order;
  }

  static Position? _position(Object? json) {
    if (json is! Map) return null;
    final x = json['x'], y = json['y'];
    return x is int && y is int ? Position(x: x, y: y) : null;
  }

  static AutoOrder? _read(Object? json) {
    if (json is! Map) return null;
    final explore = json['explore'];
    if (explore is String) {
      for (final mode in ExploreMode.values) {
        if (mode.name == explore) return AutoOrder.explore(mode, way: json['way'] == -1 ? -1 : 1);
      }
      return null;
    }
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
      return AutoOrder.travel(Position(x: x, y: y),
          build: build, group: group is String ? group : null, anyway: json['anyway'] == true, rallyFrom: json['rally'] is String ? json['rally'] as String : null,
          boat: json['boat'] is String ? json['boat'] as String : null,
          assault: json['assault'] == true,
          then: _position(json['then']));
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
      other.group == group &&
      other.anyway == anyway &&
      other.explore == explore &&
      other.way == way &&
      other.auto == auto &&
      other.rallyFrom == rallyFrom &&
      other.boat == boat &&
      other.assault == assault &&
      other.then == then;

  @override
  int get hashCode => Object.hash(resource, destination, build, group, explore, way, anyway, auto, rallyFrom, boat, assault, then);

  @override
  String toString() => isExplore
      ? 'AutoOrder.explore(${explore!.name}${way == 1 ? '' : ', way: $way'})'
      : isTravel
      ? 'AutoOrder.travel(${destination!.x},${destination!.y}${build == null ? '' : ', build: ${build!.name}'}'
          '${group == null ? '' : ', group: $group'}${rally ? ', rally' : ''}${boat == null ? '' : ', boat: $boat'}${assault ? ', assault' : ''}${then == null ? '' : ', then: ${then!.x},${then!.y}'})'
      : 'AutoOrder(${resource!.name})';
}
