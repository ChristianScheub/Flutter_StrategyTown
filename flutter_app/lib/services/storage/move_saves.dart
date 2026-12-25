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
  final sizes = <String, int>{};
  var listWritten = false;
  try {
    for (final key in keys) {
      final value = await from.read(key);
      if (value == null) continue;
      sizes[key] = value.length;
      final isGame = RegExp(r'^game_save_\d+$').hasMatch(key);
      final stored = isGame && !SaveCodec.isPacked(value) ? SaveCodec.pack(value) : value;
      if (!there.contains(key)) added.add(key);
      await to.write(key, stored);
      final back = await to.read(key);
      // What was packed here is unpacked again; the rest, a damaged save too, only has to arrive as it was.
      if (back != stored || (stored != value && SaveCodec.unpack(back!) != value)) {
        throw StateError('$key did not arrive unchanged');
      }
    }

    // One entry per save; the list of [to] first, then what only [from] knows.
    final list = <String, String>{};
    for (final entry in [...thereList, ...oldList]) {
      list.putIfAbsent((jsonDecode(entry) as Map<String, dynamic>)['key'] as String, () => entry);
    }
    listWritten = true;
    await to.writeList(saveListKey, list.values.toList());
    if ((await to.readList(saveListKey)).length != list.length) throw StateError('The list of saves did not arrive');
  } catch (_) {
    // Copies left behind would take room, and could bring back a save deleted later.
    try {
      for (final key in added) {
        await to.remove(key);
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
