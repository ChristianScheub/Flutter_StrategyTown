import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:game_core/game_core.dart';

import 'storage/save_store.dart';

/// A map the player keeps on this device.
class SavedMap {
  const SavedMap({required this.key, required this.map, required this.changed, this.recipe});

  /// Where it is kept; it stays the same while the map is edited (its content id does not).
  final String key;
  final DrawnMap map;

  /// What it was shaped from, so that it can be shaped again (null: it came some other way).
  final MapRecipe? recipe;
  final DateTime changed;
}

/// Why a map was not stored.
enum MapStoreProblem {
  /// The storage of the device is full.
  full,

  /// The library holds [MapLibrary.maxMaps] maps.
  tooMany,

  /// Anything else: the map that was there before is still there.
  failed,
}

/// What a write to the library did: the key of the map, or why there is none.
class MapWrite {
  const MapWrite.stored(String this.key) : problem = null;
  const MapWrite.refused(MapStoreProblem this.problem) : key = null;

  final String? key;
  final MapStoreProblem? problem;
}

/// What an import did: the key of the new map, or why the text is none, or why it was not stored.
class MapImport {
  const MapImport.stored(String this.key)
      : unreadable = null,
        problem = null;
  const MapImport.unreadable(MapTextProblem this.unreadable)
      : key = null,
        problem = null;
  const MapImport.refused(MapStoreProblem this.problem)
      : key = null,
        unreadable = null;

  final String? key;
  final MapTextProblem? unreadable;
  final MapStoreProblem? problem;
}

/// The maps on this device, one entry each in the [SaveStore]; the list is made from the keys, so there is no second list
/// to keep in step. Writes run one after the other.
class MapLibrary {
  MapLibrary._();

  static const String keyPrefix = 'map.';
  static const int maxMaps = 50, maxNameLength = 40;

  // Not a kept future of an earlier write: a future belongs to the zone it was made in (see `_changeSaveList`).
  static Completer<void>? _busy;

  /// Runs [write] when no other write runs: what it reads cannot change under it.
  static Future<T> _inTurn<T>(Future<T> Function() write) async {
    while (_busy != null) {
      await _busy!.future;
    }
    final mine = _busy = Completer<void>();
    try {
      return await write();
    } finally {
      _busy = null;
      mine.complete();
    }
  }

  /// [name] as a map may be called: no control or text-direction characters, no longer than [maxNameLength].
  static String cleanName(String name) {
    final kept = [
      for (final rune in name.runes)
        if (!_unwanted(rune)) rune
    ];
    final text = String.fromCharCodes(kept).trim();
    return String.fromCharCodes(text.runes.take(maxNameLength)).trim();
  }

  static bool _unwanted(int c) =>
      c < 0x20 || (c >= 0x7f && c < 0xa0) || (c >= 0x2028 && c <= 0x202e) || (c >= 0x2066 && c <= 0x2069) || c == 0x200e || c == 0x200f || c == 0x061c;

  /// The maps, the one changed last first. An entry that cannot be read is left where it is and not listed.
  static Future<List<SavedMap>> list() async {
    final store = await SaveStore.instance();
    final maps = <SavedMap>[];
    for (final key in await store.keys()) {
      if (!key.startsWith(keyPrefix)) continue;
      final map = _decode(key, await _text(store, key));
      if (map != null) maps.add(map);
    }
    maps.sort((a, b) => a.changed != b.changed ? b.changed.compareTo(a.changed) : b.key.compareTo(a.key));
    return maps;
  }

  /// The map at [key], null when there is none or it cannot be read.
  static Future<SavedMap?> read(String key) async {
    try {
      return _decode(key, await _text((await SaveStore.instance()), key));
    } catch (e) {
      debugPrint('The map $key cannot be read: $e');
      return null;
    }
  }

  /// The stored text, null also when the store cannot give it (a damaged file): one bad entry must not hide the others.
  static Future<String?> _text(SaveStore store, String key) async {
    try {
      return await store.read(key);
    } catch (e) {
      debugPrint('The map $key cannot be read: $e');
      return null;
    }
  }

  static SavedMap? _decode(String key, String? stored) {
    if (stored == null) return null;
    try {
      final json = jsonDecode(stored) as Map<String, dynamic>;
      return SavedMap(
        key: key,
        map: DrawnMap.fromJson(json['map']),
        recipe: MapRecipe.fromJson(json['recipe']),
        changed: DateTime.fromMillisecondsSinceEpoch(json['changed'] as int),
      );
    } catch (e) {
      // A damaged entry: no JSON, a wrong type, or a map this version does not read.
      debugPrint('The map $key cannot be read: $e');
      return null;
    }
  }

  /// Keeps [map]: under [key] in place of what is there, or as a new one. A map deleted while it was edited is kept
  /// again under its key.
  static Future<MapWrite> save(DrawnMap map, {String? key, MapRecipe? recipe, DateTime? now}) =>
      _inTurn(() => _save(map, key, recipe, now ?? DateTime.now()));

  static Future<MapWrite> _save(DrawnMap map, String? key, MapRecipe? recipe, DateTime now) async {
    try {
      final store = await SaveStore.instance();
      var at = key;
      final before = at == null ? null : await _text(store, at);
      // Whether there is an entry is asked apart from reading it: one that cannot be read is still not to be removed.
      final existed = at != null && (await store.keys()).contains(at);
      // Only a map that is new counts against the limit, and only maps the list shows.
      if (!existed && (await list()).length >= maxMaps) return const MapWrite.refused(MapStoreProblem.tooMany);
      if (at == null) {
        final taken = {for (final k in await store.keys()) if (k.startsWith(keyPrefix)) k};
        var stamp = now.microsecondsSinceEpoch;
        while (taken.contains('$keyPrefix$stamp')) {
          stamp++;
        }
        at = '$keyPrefix$stamp';
      }
      final text = jsonEncode({'map': map.toJson(), if (recipe != null) 'recipe': recipe.toJson(), 'changed': now.millisecondsSinceEpoch});
      try {
        await store.write(at, text);
        // Only what reads back as written counts as stored.
        if (await store.read(at) != text) throw StateError('the map did not arrive as written');
      } catch (_) {
        // The failure of the write is what is told, not that of putting the old map back.
        try {
          if (before != null) {
            await store.write(at, before);
          } else if (!existed) {
            await store.remove(at);
          }
        } catch (e) {
          debugPrint('The old map could not be put back: $e');
        }
        rethrow;
      }
      return MapWrite.stored(at);
    } on SaveStoreFull {
      return const MapWrite.refused(MapStoreProblem.full);
    } catch (e) {
      debugPrint('The map could not be stored: $e');
      return const MapWrite.refused(MapStoreProblem.failed);
    }
  }

  /// [name] if no map other than the one at [except] is called so, else with a number behind it.
  static Future<String> freeName(String name, {String? except}) async {
    final taken = {for (final m in await list()) if (m.key != except) m.map.name};
    if (!taken.contains(name)) return name;
    for (var n = 2;; n++) {
      final number = ' $n';
      final next = '${String.fromCharCodes(name.runes.take(maxNameLength - number.length))}$number';
      if (!taken.contains(next)) return next;
    }
  }

  /// Gives the map at [key] the name [name] (cleaned; an empty one keeps the old). Read and written in one turn.
  static Future<MapWrite> rename(String key, String name) => _inTurn(() async {
        final saved = await read(key);
        if (saved == null) return const MapWrite.refused(MapStoreProblem.failed);
        final clean = cleanName(name);
        if (clean.isEmpty || clean == saved.map.name) return MapWrite.stored(key);
        return _save(_named(saved.map, clean), key, saved.recipe, DateTime.now());
      });

  /// A second map with the content of the one at [key], named with a number.
  static Future<MapWrite> copy(String key) => _inTurn(() async {
        final saved = await read(key);
        if (saved == null) return const MapWrite.refused(MapStoreProblem.failed);
        try {
          return await _save(_named(saved.map, await freeName(saved.map.name)), null, saved.recipe, DateTime.now());
        } catch (e) {
          debugPrint('The map could not be copied: $e');
          return const MapWrite.refused(MapStoreProblem.failed);
        }
      });

  static DrawnMap _named(DrawnMap map, String name) => DrawnMap(name: name, rows: map.rows, starts: map.starts);

  /// The text [map] is sent as, null for a draft: a map no game can be played on is not passed on.
  static String? exportText(DrawnMap map) => MapCheck.isPlayable(map) ? MapText.write(map) : null;

  /// Keeps the map a text holds (see [MapText]) as a new one: its name cleaned and made free, [fallback] when it has
  /// none. No map is ever overwritten. A map no game can be played on is kept too, as a draft.
  static Future<MapImport> importText(String text, {required String fallback}) => _inTurn(() async {
        final read = MapText.read(text);
        final map = read.map;
        if (map == null) return MapImport.unreadable(read.problem!);
        try {
          final clean = cleanName(map.name);
          final name = await freeName(clean.isEmpty ? cleanName(fallback) : clean);
          final write = await _save(_named(map, name), null, null, DateTime.now());
          return write.key == null ? MapImport.refused(write.problem!) : MapImport.stored(write.key!);
        } catch (e) {
          debugPrint('The map could not be imported: $e');
          return const MapImport.refused(MapStoreProblem.failed);
        }
      });

  /// Removes the map at [key]; games saved on it keep their own copy.
  static Future<void> delete(String key) => _inTurn(() async => (await SaveStore.instance()).remove(key));
}
