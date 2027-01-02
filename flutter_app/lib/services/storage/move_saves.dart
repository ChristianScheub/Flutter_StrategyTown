import 'dart:convert';

import 'save_codec.dart';
import 'save_store.dart';

const String saveListKey = 'game_save_list';

/// The keys that belong to saved games and to the maps of the player (`MapLibrary`).
bool isSaveKey(String key) =>
    key.startsWith('game_save_') || key.startsWith('recording_') || key.startsWith('auto_harvest_') || key.startsWith('game_recording_') ||
    key.startsWith('map.');

/// Moves the saved games of [from] to [to], packing the games on the way. Nothing is removed from
/// [from] before everything has been written to [to] and read back unchanged; if anything fails
/// before that, what this call added to [to] is taken away again, [from] stays as it was and this
/// throws. Saves already in [to] are kept. [onArrived] is called once everything is in [to], before
/// the first removal from [from].
Future<void> moveSaves({required SaveStore from, required SaveStore to, Future<void> Function()? onArrived}) async {
  final keys = [for (final key in await from.keys()) if (isSaveKey(key) && key != saveListKey) key];
  final oldList = await from.readList(saveListKey);
  if (keys.isEmpty && oldList.isEmpty) {
    await onArrived?.call();
    return;
  }

  final there = (await to.keys()).toSet();
  final thereList = await to.readList(saveListKey);
  final added = <String>[];
  // Maps are written again under the same key: what was written over is put back if the move fails.
  final replaced = <String, String>{};
  final sizes = <String, int>{};
  var listWritten = false;
  try {
    for (final key in keys) {
      final value = await from.read(key);
      if (value == null) continue;
      sizes[key] = value.length;
      final isGame = RegExp(r'^game_save_\d+$').hasMatch(key);
      final stored = isGame && !SaveCodec.isPacked(value) ? SaveCodec.pack(value) : value;
      if (key.startsWith('map.') && there.contains(key)) {
        final old = await to.read(key);
        // A leftover of an earlier move must not replace a map that was edited since; on the web the one moved can be
        // the newer one, so the time decides.
        if (old != null && _changed(old) >= _changed(value)) continue;
        if (old != null) replaced[key] = old;
      }
      if (!there.contains(key)) added.add(key);
      await to.write(key, stored);
      final back = await to.read(key);
      // What was packed here is unpacked again; the rest, a damaged save too, only has to arrive as it was.
      if (back != stored || (stored != value && SaveCodec.unpack(back!) != value)) {
        throw StateError('$key did not arrive unchanged');
      }
    }

    final list = mergeSaveLists(thereList, oldList);
    listWritten = true;
    await to.writeList(saveListKey, list);
    if ((await to.readList(saveListKey)).length != list.length) throw StateError('The list of saves did not arrive');
  } catch (_) {
    // Copies left behind would take room, and could bring back a save deleted later.
    try {
      for (final key in added) {
        await to.remove(key);
      }
      for (final e in replaced.entries) {
        await to.write(e.key, e.value);
      }
      if (listWritten) {
        there.contains(saveListKey) ? await to.writeList(saveListKey, thereList) : await to.remove(saveListKey);
      }
    } catch (_) {} // the error of the move is the one to tell
    rethrow;
  }

  await onArrived?.call();
  await from.remove(saveListKey);
  // The preferences are written whole on every removal: with the largest gone first there is least to write.
  final inOrder = [...keys]..sort((a, b) => (sizes[b] ?? 0).compareTo(sizes[a] ?? 0));
  for (final key in inOrder) {
    await from.remove(key);
  }
}

/// The entries of two lists of saves as one list, oldest first, each save once (as [there] has it). Each list keeps its
/// own order, which is that of the making of its saves, and a save in both holds the two together. Only where that says
/// nothing the time decides: the world time in the key of a save, so a journey or the end of summer time does not matter.
List<String> mergeSaveLists(List<String> there, List<String> old) {
  String key(String entry) => (jsonDecode(entry) as Map<String, dynamic>)['key'] as String;
  int time(String key) => int.tryParse(key.split('_').last) ?? 0;
  final keys = there.map(key).toList();
  final ahead = old.map(key).toSet(); // what of [old] is still to come
  final merged = <String>[];
  var next = 0;
  for (final entry in old) {
    final own = key(entry);
    if (!ahead.remove(own)) continue; // (twice in [old])
    final at = keys.indexOf(own);
    while (next < there.length && (at >= 0 ? next <= at : !ahead.contains(keys[next]) && time(keys[next]) <= time(own))) {
      merged.add(there[next++]);
    }
    if (at < 0) merged.add(entry);
  }
  return [...merged, ...there.skip(next)];
}

/// When the map of a `map.` entry was changed last (0: an entry that does not say).
int _changed(String entry) {
  try {
    return (jsonDecode(entry) as Map<String, dynamic>)['changed'] as int;
  } catch (_) {
    return 0;
  }
}
