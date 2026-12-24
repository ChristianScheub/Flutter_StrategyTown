import 'dart:convert';
import 'dart:math';

import 'package:game_core/game_core.dart';

/// The text `jsonEncode(state.toJson())` (with [extra] put at the end of the map), written piece by piece with pauses
/// in between, so that a late game's 8 MB do not hold up the screen in one go. A [GameState] does not change, so it
/// is still the game of the moment of the call when the last piece is written; what is read from elsewhere ([extra])
/// and the small parts of the state are taken before the first pause.
///
/// While [atOnce] says so (the app is being left and may be stopped at any moment) there are no pauses; it is asked
/// before every one, so a game being written when the app is left is finished in one go.
Future<String> encodeGameInSlices(
  GameState state, {
  Map<String, dynamic> extra = const {},
  Duration slice = const Duration(milliseconds: 8),
  bool Function()? atOnce,
}) async {
  final rest = state.toJson(withMap: false, withUnits: false, withBuildings: false, withFogMemory: false);
  // The last entry of `toJson`, with fog of war the largest: a player at a time.
  final fog = state.fogOfWar ? [for (final e in state.fogMemory.entries) if (!e.value.isEmpty) e] : const [];
  final tail = jsonEncode(extra);
  final map = state.map.toJson();
  final units = state.units;
  final buildings = state.buildings;

  final out = StringBuffer();
  final worked = Stopwatch()..start();
  Future<void> pause() async {
    if (worked.elapsed < slice || (atOnce?.call() ?? false)) return;
    await Future<void>.delayed(Duration.zero);
    worked.reset();
  }

  const step = 100;
  // `[a,b,c]`, [step] entries at a time.
  Future<void> list<T>(List<T> entries, Object? Function(T) toJson) async {
    out.write('[');
    for (var from = 0; from < entries.length; from += step) {
      await pause();
      if (from > 0) out.write(',');
      final part = jsonEncode([for (var i = from; i < min(from + step, entries.length); i++) toJson(entries[i])]);
      out.write(part.substring(1, part.length - 1));
    }
    out.write(']');
  }

  // The map's tiles (`overrides`) are most of it; its other entries are small.
  out.write('{"map":{');
  var first = true;
  for (final entry in map.entries) {
    if (!first) out.write(',');
    first = false;
    out.write('${jsonEncode(entry.key)}:');
    final value = entry.value;
    if (value is! Map<String, dynamic>) {
      out.write(jsonEncode(value));
      continue;
    }
    out.write('{');
    final tiles = value.entries.toList();
    for (var from = 0; from < tiles.length; from += step) {
      await pause();
      if (from > 0) out.write(',');
      final part = jsonEncode(Map.fromEntries(tiles.getRange(from, min(from + step, tiles.length))));
      out.write(part.substring(1, part.length - 1));
    }
    out.write('}');
  }
  out.write('},"units":');
  await list(units, (unit) => unit.toJson());
  out.write(',"buildings":');
  await list(buildings, (building) => building.toJson());
  // The rest has at least the turn and the resources, so it starts with an entry.
  await pause();
  final head = jsonEncode(rest);
  out
    ..write(',')
    ..write(head.substring(1, head.length - 1));
  if (fog.isNotEmpty) {
    out.write(',"fogMemory":{');
    for (var i = 0; i < fog.length; i++) {
      await pause();
      if (i > 0) out.write(',');
      out.write('${jsonEncode(fog[i].key)}:${jsonEncode(fog[i].value.toJson())}');
    }
    out.write('}');
  }
  if (extra.isNotEmpty) {
    out
      ..write(',')
      ..write(tail.substring(1, tail.length - 1));
  }
  out.write('}');
  return out.toString();
}
