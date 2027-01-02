import 'dart:convert';

import 'map_codec.dart';
import 'world_frame.dart';
import 'world_source.dart';

/// A tile of a drawn map, at a column and row counted from the middle of the map (the frame's coordinates).
typedef DrawnStart = (int x, int y);

/// A small map made by the player: one character per tile, row by row from the top, and the places where the players start.
///
/// The characters are those of a sketch (`SketchWorld`) and one more: `.` grass, `~` water, `^` mountain, `I` mountain with
/// iron, `f` forest with wood, `s` stone, `w` wild food (wheat), `h` water with fish.
///
/// A value holds a readable map, not a playable one: whether a game can be played on it (two starts or more, on grass,
/// joined by land ...) is the engine's check. The constructor throws a [MapFormatError] for what cannot be a map at all.
final class DrawnMap {
  DrawnMap({required this.name, required List<String> rows, List<DrawnStart> starts = const [], this.cityGap = 0})
      : rows = List.unmodifiable(rows),
        starts = List.unmodifiable(starts) {
    _check();
  }

  /// What the player calls the map; not part of what the map is (see [id]).
  final String name;
  final List<String> rows;

  /// The start places in order: the first is the human player's.
  final List<DrawnStart> starts;

  /// How many tiles the maker of the map asks between two cities (0: none). Like the name it is not part of what the map is
  /// (see [id]): the ground is the same. A saved game holds the gap it is played with itself.
  final int cityGap;

  DrawnMap copyWith({String? name, int? cityGap}) =>
      DrawnMap(name: name ?? this.name, rows: rows, starts: starts, cityGap: cityGap ?? this.cityGap);

  static const int version = 1;

  /// The smallest and the largest side, in tiles.
  static const int minSide = 32, maxSide = 128;

  /// The most start places: one human and eight computer players.
  static const int maxStarts = 9;

  /// The ground of every character a map may hold.
  static const Map<String, GroundKind> legend = {
    '.': GroundKind.grass,
    '~': GroundKind.water,
    '^': GroundKind.mountain,
    'I': GroundKind.iron,
    'f': GroundKind.forest,
    's': GroundKind.stone,
    'w': GroundKind.food,
    'h': GroundKind.fish,
  };

  int get width => rows.first.length;
  int get height => rows.length;

  /// Centred on the tile (0, 0).
  late final WorldFrame frame = WorldFrame(originX: -(width ~/ 2), originY: -(height ~/ 2), width: width, height: height);

  /// The ground of the tile ([x], [y]); water outside the frame.
  GroundKind groundAt(int x, int y) {
    final f = frame;
    return f.contains(x, y) ? legend[rows[y - f.originY][x - f.originX]]! : GroundKind.water;
  }

  /// `drawn:` and a hash of the size, the ground and the start places: two maps that differ only in their name are the same
  /// map. It names the map in a running game and in caches; a saved game carries the whole map and never looks the id up.
  /// Two 32-bit hashes, exact on the web too.
  late final String id = () {
    final bytes = utf8.encode('${width}x$height\n${rows.join('\n')}\n${[for (final (x, y) in starts) '$x,$y'].join(';')}');
    String hex(int h) => h.toRadixString(16).padLeft(8, '0');
    return 'drawn:${hex(MapCodec.fnv1a(bytes))}${hex(MapCodec.fnv1a(bytes, 0, 0x01000193))}';
  }();

  Map<String, Object?> toJson() => {
        'v': version,
        'name': name,
        'w': width,
        'h': height,
        'rows': rows,
        'starts': [
          for (final (x, y) in starts) [x, y]
        ],
        // Only when asked for: a map without it is written as before there was any.
        if (cityGap > 0) 'cityGap': cityGap,
      };

  /// The map [toJson] wrote. Throws a [MapFormatError] for anything else.
  factory DrawnMap.fromJson(Object? json) {
    if (json is! Map) throw MapFormatError('a drawn map is a JSON object');
    if (json['v'] != version) throw MapFormatError('version ${json['v']} of a drawn map is not known (this code reads $version)');
    final name = json['name'], rows = json['rows'], starts = json['starts'];
    if (name is! String || rows is! List || starts is! List || rows.any((r) => r is! String)) {
      throw MapFormatError('a drawn map has a name, rows of text and a list of starts');
    }
    // Read leniently: a map without it, or with something else in its place, asks for none.
    final gap = json['cityGap'];
    final map = DrawnMap(name: name, rows: rows.cast<String>(), cityGap: gap is int && gap > 0 && gap <= maxSide ? gap : 0, starts: [
      for (final s in starts)
        // A zero of its own: on the web a written -0 stays -0 and would be written back as a number with a point.
        if (s case [final int x, final int y]) (x == 0 ? 0 : x, y == 0 ? 0 : y) else throw MapFormatError('a start is a pair of whole numbers, not $s')
    ]);
    if (json['w'] != map.width || json['h'] != map.height) {
      throw MapFormatError('the map says ${json['w']} x ${json['h']}, its rows are ${map.width} x ${map.height}');
    }
    return map;
  }

  void _check() {
    if (rows.length < minSide || rows.length > maxSide) throw MapFormatError('a map is $minSide to $maxSide rows high, not ${rows.length}');
    final w = rows.first.length;
    if (w < minSide || w > maxSide) throw MapFormatError('a map is $minSide to $maxSide tiles wide, not $w');
    for (var y = 0; y < rows.length; y++) {
      if (rows[y].length != w) throw MapFormatError('row $y has ${rows[y].length} tiles, not $w');
      for (var x = 0; x < w; x++) {
        if (!legend.containsKey(rows[y][x])) throw MapFormatError('unknown tile "${rows[y][x]}" at column $x of row $y');
      }
    }
    if (starts.length > maxStarts) throw MapFormatError('a map has at most $maxStarts starts, not ${starts.length}');
    if (starts.toSet().length != starts.length) throw MapFormatError('two starts on one tile');
    final f = frame;
    for (final (x, y) in starts) {
      if (!f.contains(x, y)) throw MapFormatError('the start $x,$y is outside the map');
    }
  }
}
