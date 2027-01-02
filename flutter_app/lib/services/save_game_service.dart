import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show compute, debugPrint, kIsWeb, visibleForTesting;
import 'package:flutter/scheduler.dart' show AppLifecycleState, SchedulerBinding;
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../l10n/app_texts.dart';
import '../widgets/explored_area.dart';
import 'auto_harvest/auto_harvest_save.dart';
import 'recording/recording_codec.dart';
import 'recording/recording_save.dart';
import 'store/full_version.dart';
import 'storage/move_saves.dart' show saveListKey;
import 'storage/save_codec.dart';
import 'storage/save_store.dart';
import 'storage/sliced_json.dart';

/// What went wrong with the last save, if anything did.
enum SaveProblem {
  /// Nothing was saved: the storage is full.
  full,

  /// Nothing was saved, for another reason.
  failed,

  /// The game was saved, but its recording could not be kept.
  noRecording,
}

/// Why the last load failed, where the player can be told more than that it failed.
enum LoadProblem {
  /// The save was played on the "Classic" world, which is no longer part of the game.
  removedWorld,

  /// The save was played on a mission of the campaign that was rebuilt or removed.
  removedMission,

  /// The save is of something only the full version plays; it stays stored.
  needsFullVersion,
}

/// Handles saving and loading game states (see [SaveStore] for where they are kept).
class SaveGameService {
  static const String _saveKeyPrefix = 'game_save_';
  static const String _saveListKey = saveListKey;

  /// What went wrong with the last [saveGame]; null if all of it was saved.
  static SaveProblem? lastProblem;

  /// What to tell the player after a save: [done] if all went well.
  static String saveMessage(bool saved, String done) => switch (lastProblem) {
        _ when saved && lastProblem == null => done,
        SaveProblem.noRecording => tr('saveGame:noRecording', args: {'done': done}),
        SaveProblem.full => tr('saveGame:storageFull'),
        _ => saved ? done : tr('saveGame:couldNotSave'),
      };

  /// Why the last [loadGame] gave nothing, if it is known.
  static LoadProblem? lastLoadProblem;

  /// What to tell the player when [loadGame] gave nothing: [failed], unless the reason is known.
  static String loadMessage(String failed) => switch (lastLoadProblem) {
        LoadProblem.removedWorld => tr('saveGame:removedWorld'),
        LoadProblem.removedMission => tr('saveGame:removedMission'),
        LoadProblem.needsFullVersion => tr('fullVersion:savedGame'),
        null => failed,
      };

  /// What the player has seen (for the mini map): saved with the game, and
  /// handed back by [loadGame] in [pendingExplored].
  static ExploredArea? exploredToSave;
  static List<int>? pendingExplored;

  /// What was looked at beyond the explored land (see [ExploredArea.lookAt]).
  static List<int>? pendingViewed;

  /// The difficulty of the computer players to note in the save list (set by the game
  /// screen: one level, or "Mixed"); empty: not noted.
  static String Function()? levelSummary;
  
  /// Which game is on the screen: noted with every save of it, so that "Continue" can leave out the saves of a
  /// game that has ended since (they stay in the list of saves). In the list, `over`: saved after the end; `ended`:
  /// the game ended after it was saved (which undoing a give-up takes back).
  static String? _gameId;
  static final Set<String> _ended = {};

  /// The game a loaded state belongs to; only that state enters as it.
  static final Expando<String> _gameOfState = Expando<String>();

  static String _newId() => '${DateTime.now().microsecondsSinceEpoch}';

  /// Another game is on the screen: a loaded one stays the game it was, unless its save was made after its end.
  static void enterGame(GameState game) {
    _gameId = _gameOfState[game] ?? _newId();
    _ended.remove(_gameId);
  }

  /// The game on the screen has ended: none of the saves made of it so far is one to continue with.
  static Future<void> markEnded() => _mark(true);

  /// The end of the game on the screen was taken back.
  static Future<void> markRunning() => _mark(false);

  static Future<void> _mark(bool ended) async {
    final id = _gameId;
    if (id == null) return;
    ended ? _ended.add(id) : _ended.remove(id);
    try {
      await _changeSaveList(await SaveStore.instance(), (list) => [
            for (final item in list)
              if (jsonDecode(item) case final Map<String, dynamic> save when save['game'] == id)
                jsonEncode(ended ? {...save, 'ended': true} : ({...save}..remove('ended')))
              else
                item,
          ]);
    } catch (e) {
      debugPrint('Error marking the game: $e');
    }
  }

  /// The game of the save [saveKey], null if it was saved after its end. One saved before games were told apart gets
  /// its number now (kept if the list can be written).
  static Future<String?> _gameOf(String saveKey) async {
    try {
      final save = (await getSaveList()).where((s) => s['key'] == saveKey).firstOrNull;
      if (save == null || save['over'] == true) return null;
      if (save['game'] case final String id) return id;
      final id = _newId();
      await _changeSaveList(await SaveStore.instance(), (list) => [
            for (final item in list)
              if (jsonDecode(item) case final Map<String, dynamic> s when s['key'] == saveKey)
                jsonEncode({...s, 'game': id})
              else
                item,
          ]);
      return id;
    } catch (e) {
      debugPrint('Error reading the game of a save: $e');
      return null;
    }
  }

  /// All saved games with their metadata, oldest first: in the order they were made. That order is the list's own and not
  /// to be worked out from the times in it: the clock of a phone can be set back.
  static Future<List<Map<String, dynamic>>> getSaveList() async {
    final saveListJson = await (await SaveStore.instance()).readList(_saveListKey);
    
    return saveListJson
        .map((json) => jsonDecode(json) as Map<String, dynamic>)
        .toList();
  }
  
  /// When [save] (an entry of the list) was made, in the time of where the phone is now: for the player to read, not to
  /// tell which save is newer (see [getSaveList]). Null if the entry does not say.
  static DateTime? savedAt(Map<String, dynamic> save) => DateTime.tryParse(save['timestamp'] as String? ?? '')?.toLocal();

  /// The clock, for a test to set.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// The name a save gets when none is typed (the list shows its round and
  /// when it was made).
  static const String defaultName = 'Save';

  /// What kind of save [name] is, for the save list.
  static String kindOf(String name) => name == 'Quick Save'
      ? tr('saveGame:kindQuick')
      : name.startsWith(autoSaveName)
          ? tr('saveGame:kindAutosave')
          : tr('saveGame:kindSaved');

  /// How long the game is written at a stretch before the screen gets a turn (see [encodeGameInSlices]).
  @visibleForTesting
  static Duration slice = const Duration(milliseconds: 8);

  /// Whether the player has left the app: it may be stopped at any moment, so a save must not take its time.
  static bool _appIsLeft() {
    try {
      final state = SchedulerBinding.instance.lifecycleState;
      return state != null && state != AppLifecycleState.resumed;
    } catch (_) {
      return false; // no app around (a plain test): nothing to leave
    }
  }

  static int _lastStamp = 0;

  /// The number of each save written since the app started, by its key: counts up with every save, whatever the clock does.
  static final Map<String, int> _stamps = {};

  /// The change to the save list that is being made, if any. (Nothing is held while none is: a future kept here
  /// would belong to the zone it was made in.)
  static Completer<void>? _listChange;

  /// Changes to the save list are made one after the other: two saves written at the same time both keep their entry.
  static Future<void> _changeSaveList(SaveStore store, List<String> Function(List<String>) change) async {
    while (_listChange != null) {
      await _listChange!.future;
    }
    final done = _listChange = Completer<void>();
    try {
      await store.writeList(_saveListKey, change(await store.readList(_saveListKey)));
    } finally {
      _listChange = null;
      done.complete();
    }
  }

  /// Saves the current game state
  /// Returns true if successful, false otherwise ([lastProblem] says why)
  static Future<bool> saveGame(GameState gameState, {String? name}) async {
    lastProblem = null;
    SaveStore? store;
    String? saveKey;
    // When and under which number: fixed now, with the game, so a save that is written for longer than a later one
    // stays the older of the two.
    final timestamp = now();
    final game = _gameId;
    var stamp = timestamp.millisecondsSinceEpoch;
    if (stamp <= _lastStamp) stamp = _lastStamp + 1;
    final order = _lastStamp = stamp;
    try {
      // The game and its recording are taken now, before the first wait: packing them takes a while and the game goes on.
      // The text is written in slices: see [encodeGameInSlices] for why it is still this moment's game.
      final encoding = encodeGameInSlices(gameState,
          extra: {
            'explored': ?exploredToSave?.toJson(),
            'viewed': ?exploredToSave?.viewedToJson,
          }, slice: slice, atOnce: _appIsLeft)
        ..ignore(); // an error is thrown by the await below
      final recording = RecordingSave.snapshot();

      store = await SaveStore.instance();

      // Generate unique key and default name if none provided
      final taken = (await store.keys()).toSet();
      while (taken.contains('$_saveKeyPrefix$stamp')) {
        stamp++; // a key already in the store is not written over
      }
      saveKey = '$_saveKeyPrefix$stamp';
      // The list shows the round and when, so the name needs no date.
      final saveName = name ?? defaultName;

      // Save the game state, packed; what goes with it is taken while it is packed.
      final packing = encoding.then(SaveCodec.packInBackground)..ignore(); // an error is thrown by the await below
      await AutoHarvestSave.saveFor(store, saveKey);
      await store.write(saveKey, await packing);
      // The recording goes with it; if it does not fit, the game is saved all the same.
      if (!await RecordingSave.saveFor(store, saveKey, recording)) lastProblem = SaveProblem.noRecording;

      // Create metadata for the save list
      final saveMetadata = {
        'key': saveKey,
        'name': saveName,
        'timestamp': timestamp.toUtc().toIso8601String(),
        // For the load list: what the game looked like when it was saved.
        'round': gameState.turn,
        'game': ?game,
        if (gameState.isGameOver) 'over': true,
        // Written by an app that knows its worlds: whether it still loads is then told without reading it.
        'current': true,
        if (gameState.scenario case final scenario? when scenario.objectives != null) 'mission': scenario.id,
        if (gameState.scenario?.seats.containsValue(SeatRole.directed) ?? false) 'directed': true,
        'players': gameState.playerManager.playerIds.length,
        if ((levelSummary?.call() ?? '').isNotEmpty) 'level': levelSummary!.call(),
        if (gameState.fogOfWar) 'fog': true,
        if (gameState.map.drawn case final drawn?) 'map': drawn.name,
      };

      // Update save list
      _stamps[saveKey] = order;
      await _changeSaveList(store, (list) {
        // At the end, but before one that was asked for later and is written already.
        final later = list.indexWhere((item) => (_stamps[(jsonDecode(item) as Map<String, dynamic>)['key']] ?? 0) > order);
        return [...list]..insert(
            later < 0 ? list.length : later,
            // (the game may have ended while this was written)
            jsonEncode({...saveMetadata, if (_ended.contains(game)) 'ended': true}));
      });

      return true;
    } catch (e) {
      debugPrint('Error saving game: $e');
      lastProblem = e is SaveStoreFull ? SaveProblem.full : SaveProblem.failed;
      // A half-written save must not take up room.
      if (store != null && saveKey != null) await _removeData(store, saveKey);
      return false;
    }
  }

  static Future<void> _removeData(SaveStore store, String saveKey) async {
    await store.remove(saveKey);
    await AutoHarvestSave.deleteFor(store, saveKey);
    await RecordingSave.deleteFor(store, saveKey);
  }

  /// Loads a game state by its key
  /// Returns the loaded GameState if successful, null otherwise
  static Future<GameState?> loadGame(String saveKey) => _read(saveKey, handOver: true);

  /// The game of [saveKey] as [loadGame] would give it (null and [lastLoadProblem] alike), with nothing of the save laid
  /// aside for the game screen: whether it can be loaded, asked while another game goes on.
  static Future<GameState?> checkGame(String saveKey) => _read(saveKey, handOver: false);

  static Future<GameState?> _read(String saveKey, {required bool handOver}) async {
    lastLoadProblem = null;
    try {
      final store = await SaveStore.instance();
      final stored = await store.read(saveKey);

      if (stored == null) return null;

      final Map<String, dynamic> gameStateJson = decodeSharingStrings(SaveCodec.unpack(stored));
      final explored = (gameStateJson['explored'] as List?)?.cast<int>();
      final viewed = switch (gameStateJson['viewed']) { final List<dynamic> v when v.every((n) => n is int) => v.cast<int>(), _ => null };
      // Checked first: reading such a save fails at its map, which says nothing to the player.
      if (Campaign.isOutdated(gameStateJson['scenario'])) {
        lastLoadProblem = LoadProblem.removedMission;
        return null;
      }
      final loaded = GameState.fromJson(gameStateJson);
      // Before anything of the save is handed over: the save stays as it is, nothing of it leaks into another game.
      if (!FullVersion.access.savedGame(loaded)) {
        lastLoadProblem = LoadProblem.needsFullVersion;
        return null;
      }
      if (!handOver) return loaded;
      await AutoHarvestSave.loadFor(store, saveKey);
      await RecordingSave.loadFor(store, saveKey);
      // Only a save that was read whole hands its explored area over (a damaged one must not leak into the next game).
      pendingExplored = explored;
      pendingViewed = viewed;
      if (await _gameOf(saveKey) case final id?) _gameOfState[loaded] = id;
      return loaded;
    } catch (e) {
      if (e is UnsupportedWorldException) lastLoadProblem = LoadProblem.removedWorld;
      debugPrint('Error loading game: $e');
      return null;
    }
  }
  
  /// [jsonDecode], with one `String` for all equal values. The decoder makes a new one for every occurrence, so the
  /// owner of each unit and building was a string of its own, and telling two owners apart meant reading them letter
  /// by letter: a loaded Europe 2020 game played its computer turns about a fifth slower than the same game never
  /// saved. In a browser the values are JavaScript strings, which this would not change.
  static dynamic decodeSharingStrings(String text) {
    if (kIsWeb) return jsonDecode(text);
    final seen = <String, String>{};
    return jsonDecode(text, reviver: (_, value) => value is String ? seen[value] ??= value : value);
  }

  /// Deletes a saved game by its key
  /// Returns true if successful, false otherwise
  static Future<bool> deleteSave(String saveKey) async {
    try {
      final store = await SaveStore.instance();

      // Remove the game state
      await _removeData(store, saveKey);

      // Remove from save list
      await _changeSaveList(store, (list) => [
            for (final item in list)
              if ((jsonDecode(item) as Map<String, dynamic>)['key'] != saveKey) item,
          ]);
      return true;
    } catch (e) {
      debugPrint('Error deleting save: $e');
      return false;
    }
  }

  /// Puts back what [loadGame] laid aside for the game screen: the save it read is not taken after all.
  static void dropLoaded() {
    AutoHarvestSave.dropPending();
    RecordingSave.pending = null;
    pendingExplored = null;
    pendingViewed = null;
  }

  /// A save that is about to be loaded: no autosave pushes it out, one that is being written already included.
  static String? spared;

  /// The name of the saves the game makes by itself.
  static const String autoSaveName = 'Autosave';

  /// How many autosaves are kept, older ones are deleted with their recordings: the newest and older ones about
  /// [autoSaveSpacing] apart, so that saving after every round still leaves a way back to before.
  static const int autoSavesKept = 3;

  /// The least time between two of the older autosaves that are kept.
  static const Duration autoSaveSpacing = Duration(minutes: 15);

  /// Saves the game as an autosave and deletes the autosaves beyond
  /// [autoSavesKept]. If the storage is full, the oldest ones go first and it is
  /// tried once more. True if the game was saved.
  static Future<bool> autoSave(GameState gameState) async {
    const name = autoSaveName;
    var ok = false;
    try {
      ok = await saveGame(gameState, name: name);
      if (!ok) {
        await _pruneAutoSaves(keep: 1);
        ok = await saveGame(gameState, name: name);
      }
      if (ok) await _pruneAutoSaves(keep: autoSavesKept);
    } catch (e) {
      // The list of saves cannot be read or written. Whoever saves on the way out must get an answer, not an error.
      debugPrint('Error autosaving: $e');
    }
    return ok;
  }

  static bool _isAutoSave(Map<String, dynamic> save) => (save['name'] as String? ?? '').startsWith(autoSaveName);

  static Future<void> _pruneAutoSaves({required int keep}) async {
    final autos = (await getSaveList()).where(_isAutoSave).toList();
    if (autos.length <= keep) return;
    // Not counted, and not dropped: the one about to be loaded, and those that can no longer be loaded (they are not
    // thrown away behind the player's back).
    final own = [
      for (final save in autos)
        if (save['key'] != spared && !await _isNoLongerLoadable(save)) save,
    ];
    while (own.length > keep) {
      final old = own.removeAt(autoSaveToDrop(own));
      // (asked for meanwhile: looking into the older ones takes a while)
      if (old['key'] != spared) await deleteSave(old['key'] as String);
    }
  }

  /// Which of [autos] (oldest first, at least two) makes room: the first that follows the one before it too closely
  /// (never the newest, nor the last one of a game), else the oldest. Where the clock was set back in between, how close
  /// they are is not known, and both stay.
  @visibleForTesting
  static int autoSaveToDrop(List<Map<String, dynamic>> autos) {
    bool tooClose(int i) {
      final before = savedAt(autos[i - 1]), at = savedAt(autos[i]);
      return before != null && at != null && !at.isBefore(before) && at.difference(before) < autoSaveSpacing;
    }

    for (var i = 1; i < autos.length - 1; i++) {
      if (autos[i]['game'] == autos[i + 1]['game'] && tooClose(i)) return i;
    }
    return 0;
  }

  /// What a save that was read once said about itself: true, it no longer loads.
  static final Map<String, bool> _readBefore = {};

  /// Whether [save] (an entry of the list) cannot be loaded as things are: the "Classic" world, a rebuilt mission, or
  /// something only the full version plays. A save that cannot be read says no. One written by this app is told by its
  /// entry; an older one is read once, off the main isolate where there is one (a late game takes a while).
  static Future<bool> _isNoLongerLoadable(Map<String, dynamic> save) async {
    final full = FullVersion.access.full;
    if (save['current'] == true && full) {
      final mission = save['mission'];
      if (mission is! String) return false;
      final now = Campaign.byId(mission);
      return now == null || Campaign.directedPlayers(now).isNotEmpty != (save['directed'] == true);
    }
    final key = save['key'] as String;
    // (what the full version may play differs, so each is remembered for itself)
    final seen = '$key/$full';
    final known = _readBefore[seen];
    if (known != null) return known;
    try {
      final stored = await (await SaveStore.instance()).read(key);
      if (stored == null) return false;
      final json = await compute(_decodeStored, stored);
      var gone = Campaign.isOutdated(json['scenario']) || TileMap.isRemovedWorld(json['map'] as Map<String, dynamic>);
      // Nor one that waits for the full version: it was promised to stay.
      gone = gone || (!full && !FullVersion.access.savedGame(GameState.fromJson(json)));
      return _readBefore[seen] = gone;
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic> _decodeStored(String stored) =>
      jsonDecode(SaveCodec.unpack(stored)) as Map<String, dynamic>;

  /// The newest save made by the game itself or by Quick Save, or null. [running]: only of a game that has not
  /// ended, as "Continue" offers it.
  static Future<Map<String, dynamic>?> latestAutoOrQuickSave({bool running = false}) async => (await getSaveList())
      .where((s) => (_isAutoSave(s) || s['name'] == 'Quick Save') && !(running && (s['over'] == true || s['ended'] == true)))
      .lastOrNull;

  static const String _recordingPrefix = 'game_recording_';

  /// Keeps a recording (see GameRecorder) in the storage. False if there is no room for it.
  static Future<bool> saveRecording(String text) async {
    try {
      final store = await SaveStore.instance();
      // Only the latest three are kept.
      final keys = (await store.keys()).where((k) => k.startsWith(_recordingPrefix)).toList()..sort();
      for (final old in keys.length >= 3 ? keys.take(keys.length - 2) : const <String>[]) {
        await store.remove(old);
      }
      await store.write('$_recordingPrefix${DateTime.now().millisecondsSinceEpoch}', RecordingCodec.encode(text));
      return true;
    } catch (e) {
      debugPrint('Error saving recording: $e');
      return false;
    }
  }
}
