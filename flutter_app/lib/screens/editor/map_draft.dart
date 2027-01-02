import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

/// The map that is being made: the recipe it is shaped from, the map itself, and the maps before, for Undo.
class MapDraft extends ChangeNotifier {
  MapDraft({required DrawnMap map, MapRecipe? recipe, this.key})
      : _map = map,
        _recipe = recipe,
        _saved = _content(map);

  /// What of [map] has to be kept again when it changes: its ground and starts, and the city spacing.
  static String _content(DrawnMap map) => '${map.id} ${map.cityGap}';

  /// A new map, shaped by [recipe].
  factory MapDraft.shaped(MapRecipe recipe, {required String name}) =>
      MapDraft(map: MapShapes.generate(recipe, name: name), recipe: recipe)..markUnsaved();

  /// Where the map is kept, null for one that is not yet kept.
  String? key;

  DrawnMap _map;
  MapRecipe? _recipe;
  String? _saved;
  int? _selected;
  final List<(DrawnMap, MapRecipe?)> _before = [];
  static const int _steps = 50;

  DrawnMap get map => _map;
  MapRecipe? get recipe => _recipe;

  /// The start chosen to be moved.
  int? get selected => _selected;

  /// Whether the map differs from what is kept.
  bool get unsaved => _saved != _content(_map);

  bool get canUndo => _before.isNotEmpty;

  late List<MapIssue> _issues = MapCheck.check(_map);
  List<MapIssue> get issues => _issues;
  bool get playable => _issues.every((i) => !i.kind.blocking);

  void markUnsaved() => _saved = null;

  void markSaved(String key) {
    this.key = key;
    _saved = _content(_map);
  }

  /// Every change goes through here: the spacing stays with the map, and comes down when its starts move closer.
  void _change(DrawnMap next, MapRecipe? recipe, {int? cityGap}) {
    final wanted = next.copyWith(cityGap: cityGap ?? _map.cityGap);
    final map = wanted.copyWith(cityGap: MapCheck.citySpacing(wanted).gap);
    if (_content(map) == _content(_map) && recipe == _recipe) return;
    _before.add((_map, _recipe));
    if (_before.length > _steps) _before.removeAt(0);
    _map = map;
    _recipe = recipe;
    _issues = MapCheck.check(map);
    if (_selected != null && _selected! >= map.starts.length) _selected = null;
    notifyListeners();
  }

  /// How far apart cities must stand in a game on this map.
  CitySpacing get citySpacing => MapCheck.citySpacing(_map);

  void setCitySpacing(CitySpacing spacing) => _change(_map, _recipe, cityGap: spacing.gap);

  void undo() {
    if (_before.isEmpty) return;
    final (map, recipe) = _before.removeLast();
    _map = map;
    _recipe = recipe;
    _issues = MapCheck.check(map);
    _selected = null;
    notifyListeners();
  }

  /// Shapes the map again from [recipe], with as many start places as it has; where they are changes with the ground.
  void reshape(MapRecipe recipe) {
    // What is chosen already is no new shape: the starts that were moved stay.
    if (recipe == _recipe) return;
    _change(MapShapes.generate(recipe, places: _map.starts.length, name: _map.name), recipe);
  }

  void shuffle() {
    final recipe = _recipe;
    if (recipe != null) reshape(recipe.copyWith(seed: (recipe.seed * 48271 + 1) % 2147483647));
  }

  /// A tap on the tile ([x], [y]). Without a chosen start the nearest one within [reach] tiles is chosen; with one, a tap on
  /// its own marker ([marker] tiles round it) lets it go, on another marker chooses that one, anywhere else moves it there.
  void tap(int x, int y, {int reach = 2, int marker = 1}) {
    final starts = _map.starts;
    var nearest = -1, far = 1 << 20;
    for (var i = 0; i < starts.length; i++) {
      final (sx, sy) = starts[i];
      final dx = (sx - x).abs(), dy = (sy - y).abs();
      final d = dx > dy ? dx : dy;
      if (d < far) {
        far = d;
        nearest = i;
      }
    }
    final chosen = _selected;
    if (chosen == null) {
      if (nearest >= 0 && far <= reach) select(nearest);
      return;
    }
    if (nearest >= 0 && far <= marker) {
      select(nearest == chosen ? null : nearest);
      return;
    }
    if (starts.contains((x, y))) return;
    _change(DrawnMap(name: _map.name, rows: _map.rows, starts: [for (var i = 0; i < starts.length; i++) i == chosen ? (x, y) : starts[i]]), _recipe);
  }

  void select(int? start) {
    _selected = start;
    notifyListeners();
  }

  /// The map with one more start place (null when no place is free), worked out once for each map.
  DrawnMap? _moreFor;
  DrawnMap? _moreMap;

  /// Whether [addPlace] finds a place.
  bool get canAddPlace {
    if (!identical(_moreFor, _map)) {
      _moreFor = _map;
      _moreMap = MapShapes.addStart(_map);
    }
    return _moreMap != null;
  }

  void addPlace() {
    if (canAddPlace) _change(_moreMap!, _recipe);
  }

  bool get canRemovePlace => _map.starts.length > 2;

  /// Takes the last start away.
  void removePlace() {
    if (!canRemovePlace) return;
    _change(DrawnMap(name: _map.name, rows: _map.rows, starts: [..._map.starts]..removeLast()), _recipe);
  }
}
