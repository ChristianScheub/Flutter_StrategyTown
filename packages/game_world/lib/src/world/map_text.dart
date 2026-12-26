import 'dart:convert';

import 'drawn_map.dart';
import 'map_codec.dart';

/// Why a text is no map.
enum MapTextProblem {
  /// Not a map text at all, or one whose content is no map.
  notAMap,

  /// It starts as a map text but its end is missing or damaged.
  incomplete,

  /// Written by a newer version of the game.
  newer,

  /// Longer than [MapText.maxLength].
  tooLarge,
}

/// What a text held: a map, or why there is none.
class MapTextRead {
  const MapTextRead.ok(DrawnMap this.map) : problem = null;
  const MapTextRead.refused(MapTextProblem this.problem) : map = null;

  final DrawnMap? map;
  final MapTextProblem? problem;
}

/// A drawn map as a short text a player copies and sends: `STMAP1:` and base64url of its JSON, whose rows are run-length
/// coded (`12.3~` is twelve times grass and three times water). Chat apps leave that alone, and white space they put in
/// is ignored. The text comes from outside: [read] checks all of it and never throws.
abstract final class MapText {
  static const int version = 1;
  static const String _start = 'STMAP';

  /// The most characters of a text, and of what it holds once decoded.
  static const int maxLength = 64 * 1024;

  static String write(DrawnMap map) {
    final json = {...map.toJson(), 'rows': [for (final row in map.rows) _pack(row)]};
    return '$_start$version:${base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '')}';
  }

  static MapTextRead read(String text) {
    // Measured before anything is done with it.
    if (text.length > maxLength) return const MapTextRead.refused(MapTextProblem.tooLarge);
    // White space, and the invisible breaks some chats add.
    final bare = text.replaceAll(RegExp('[\\s\u200B\u2060\uFEFF]'), '');
    final head = RegExp('^$_start([0-9]{1,4}):').firstMatch(bare);
    if (head == null) return const MapTextRead.refused(MapTextProblem.notAMap);
    final written = int.parse(head[1]!);
    if (written > version) return const MapTextRead.refused(MapTextProblem.newer);
    if (written < 1) return const MapTextRead.refused(MapTextProblem.notAMap);

    final Object? json;
    try {
      final body = bare.substring(head.end);
      final content = utf8.decode(base64Url.decode(base64Url.normalize(body)));
      // Asked before decoding: deeply nested brackets overflow the stack, of the decoder on the web and of whoever prints them.
      if (_nested(content) > _depth) return const MapTextRead.refused(MapTextProblem.notAMap);
      json = jsonDecode(content);
    } on FormatException {
      return const MapTextRead.refused(MapTextProblem.incomplete);
    }
    if (json is! Map) return const MapTextRead.refused(MapTextProblem.notAMap);
    final v = json['v'];
    if (v is int && v > DrawnMap.version) return const MapTextRead.refused(MapTextProblem.newer);
    final rows = json['rows'], width = json['w'];
    if (rows is! List || rows.length > DrawnMap.maxSide || width is! int || width > DrawnMap.maxSide) {
      return const MapTextRead.refused(MapTextProblem.notAMap);
    }
    final unpacked = <String>[];
    for (final row in rows) {
      final plain = row is String ? _unpack(row, width) : null;
      if (plain == null) return const MapTextRead.refused(MapTextProblem.notAMap);
      unpacked.add(plain);
    }
    try {
      return MapTextRead.ok(DrawnMap.fromJson({...json, 'rows': unpacked}));
    } on MapFormatError {
      return const MapTextRead.refused(MapTextProblem.notAMap);
    }
  }

  /// The deepest a map's JSON goes: the object, the list of starts, one start.
  static const int _depth = 3;

  /// How deep [json] opens brackets, strings left out.
  static int _nested(String json) {
    var depth = 0, most = 0, quoted = false;
    for (var i = 0; i < json.length; i++) {
      final c = json.codeUnitAt(i);
      if (quoted) {
        if (c == 0x5c) {
          i++;
        } else if (c == 0x22) {
          quoted = false;
        }
      } else if (c == 0x22) {
        quoted = true;
      } else if (c == 0x5b || c == 0x7b) {
        if (++depth > most) most = depth;
      } else if (c == 0x5d || c == 0x7d) {
        depth--;
      }
    }
    return most;
  }

  static String _pack(String row) {
    final out = StringBuffer();
    for (var i = 0; i < row.length;) {
      var end = i + 1;
      while (end < row.length && row[end] == row[i]) {
        end++;
      }
      if (end - i > 1) out.write(end - i);
      out.write(row[i]);
      i = end;
    }
    return out.toString();
  }

  /// The row of [width] tiles [packed] stands for, or null: a count that would run past the width is not followed.
  static String? _unpack(String packed, int width) {
    final out = StringBuffer();
    var count = 0;
    for (var i = 0; i < packed.length; i++) {
      final c = packed.codeUnitAt(i);
      if (c >= 0x30 && c <= 0x39) {
        count = count * 10 + c - 0x30;
        if (count == 0 || count > width) return null;
        continue;
      }
      final times = count == 0 ? 1 : count;
      if (out.length + times > width || !DrawnMap.legend.containsKey(packed[i])) return null;
      out.write(packed[i] * times);
      count = 0;
    }
    return count == 0 && out.length == width ? out.toString() : null;
  }
}
