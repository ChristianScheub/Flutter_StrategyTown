import 'dart:convert';

import 'save_codec.dart';
import 'save_store.dart';

const String saveListKey = 'game_save_list';

/// The keys that belong to saved games.
bool isSaveKey(String key) =>
    key.startsWith('game_save_') || key.startsWith('recording_') || key.startsWith('auto_harvest_') || key.startsWith('game_recording_');

/// Moves the saved games of [from] to [to], packing the games on the way. Nothing is removed from
/// [from] before everything has been written to [to] and read back unchanged; if anything fails
/// this throws and [from] stays as it was. Saves already in [to] are kept.
Future<void> moveSaves({required SaveStore from, required SaveStore to}) async {
  final keys = [for (final key in await from.keys()) if (isSaveKey(key) && key != saveListKey) key];
  final oldList = await from.readList(saveListKey);
  if (keys.isEmpty && oldList.isEmpty) return;

  for (final key in keys) {
    final value = await from.read(key);
    if (value == null) continue;
    final isGame = RegExp(r'^game_save_\d+$').hasMatch(key);
    final stored = isGame && !SaveCodec.isPacked(value) ? SaveCodec.pack(value) : value;
    await to.write(key, stored);
    final back = await to.read(key);
    if (back != stored || (isGame && SaveCodec.unpack(back!) != SaveCodec.unpack(value))) {
      throw StateError('$key did not arrive unchanged');
    }
  }

  // One entry per save; the list of [to] first, then what only [from] knows.
  final list = <String, String>{};
  for (final entry in [...await to.readList(saveListKey), ...oldList]) {
    list.putIfAbsent((jsonDecode(entry) as Map<String, dynamic>)['key'] as String, () => entry);
  }
  await to.writeList(saveListKey, list.values.toList());
  if ((await to.readList(saveListKey)).length != list.length) throw StateError('The list of saves did not arrive');

  await from.remove(saveListKey);
  for (final key in keys) {
    await from.remove(key);
  }
}
