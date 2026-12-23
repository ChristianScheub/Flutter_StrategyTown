import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../models/buildings/building.dart';
import '../models/game/fog_memory.dart';
import '../models/game/game_state.dart';
import '../models/units/unit.dart';
import '../models/game_rng.dart';
import '../services/game/turn_service.dart';
import 'command_codec.dart';
import 'command_executor.dart';
import 'game_command.dart';

/// The version of the game rules. It goes up whenever a rule changes (costs,
/// combat, research effects, diplomacy ...), so a recording can say what rules
/// it was played under; recordings of another version are not replayed, only
/// used as data. (The behaviour of the computer players is not part of it.)
const int rulesVersion = 4;

/// A recording of a game: where it started and every command that was accepted,
/// with a mark at the end of each round. Lines of JSON, one per entry:
///  * `{"e":"start", ...}` the start (rules version, seed, ids drawn, the
///    whole starting state, free notes such as the AI levels),
///  * `{"e":"cmd", "t":round, "c":{...}}` a command, as the command interface
///    sends it,
///  * `{"e":"round", "t":round, "h":checksum}` the end of a round and a checksum
///    of the state at that moment (what a replay checks itself against).
/// Because the computer players give their commands the same way as a human,
/// a recording holds everybody's moves.
class GameRecorder {
  /// The recording that is running now (null: none). Commands and rounds
  /// report themselves to it.
  static GameRecorder? active;

  final List<String> lines = [];

  GameRecorder._();

  /// Starts a recording at [state] (and makes it the active one).
  /// [notes] is free text data stored in the first line (levels, setup ...).
  static GameRecorder start(GameState state, {Map<String, dynamic> notes = const {}}) {
    final r = GameRecorder._().._styled = state.aiStyles.isNotEmpty;
    // Units and buildings made from here on must get the same ids in a replay.
    // A game that is not seeded gets a seed for its ids with every recording.
    final worldSeed = GameRng.worldSeed;
    if (worldSeed == null) GameRng.seedIds(Random().nextInt(0x7fffffff));
    r.lines.add(jsonEncode({
      'e': 'start',
      'rulesVersion': rulesVersion,
      'seed': worldSeed,
      if (worldSeed == null) 'idSeed': GameRng.idSeed,
      'idCalls': GameRng.idCalls,
      'notes': notes,
      'state': state.toJson(),
    }));
    active = r;
    return r;
  }

  void stop() {
    if (identical(active, this)) active = null;
  }

  /// [ids] is how many ids had been drawn when the command began.
  void command(GameState before, GameCommand c, int ids) {
    lines.add(jsonEncode({'e': 'cmd', 't': before.turn, 'i': ids, 'c': CommandCodec.toJson(c)}));
  }

  /// The levels of the computer players were changed: not a command, but part
  /// of the state a replay checks. The play styles that go with the levels are recorded when there are any, or when
  /// there were before (so that a style that is dropped is dropped in the replay too).
  void levels(GameState state) {
    final styled = state.aiStyles.isNotEmpty || _styled;
    lines.add(jsonEncode({'e': 'levels', 't': state.turn, 'levels': state.aiLevels, if (styled) 'styles': state.aiStyles}));
    _styled = state.aiStyles.isNotEmpty;
  }

  /// Whether the play styles of the game were not empty the last time they were written.
  bool _styled = false;

  void endRound(GameState state) {
    lines.add(jsonEncode({'e': 'round', 't': state.turn, 'i': GameRng.idCalls, 'h': checksum(state)}));
  }

  String toText() => '${lines.join('\n')}\n';

  /// A number that says the same for two states with the same game in them
  /// (the map's cache of tiles, the camera and who is selected do not count).
  static int checksum(GameState state) {
    // The hash of the JSON text, worked out while walking the values (the
    // text itself is not built); anything but plain values falls back to the
    // text from jsonEncode. Most buildings stay the same objects from round
    // to round: the text of each is kept and hashed where it stands.
    // The units are hashed field by field (building a map for each cost more
    // than the hashing).
    // The remembered buildings of a game with fog of war are hashed from their
    // kept texts too (as maps and text they were most of the work).
    final json = state.toJson(
        withMap: false, withView: false, withUnits: false, withBuildings: false, withFogMemory: false);
    _withoutSaveOnlyKeys(json);
    final hash = _JsonHash();
    if (hash.addState(json, state.units, state.buildings, state.fogOfWar ? state.fogMemory : const {})) return hash.h;
    return checksumOfText(state);
  }

  /// [checksum] worked out from the whole JSON text (for tests).
  static int checksumOfText(GameState state) {
    final json = state.toJson(withMap: false, withView: false);
    _withoutSaveOnlyKeys(json);
    return _hashText(0x811c9dc5, jsonEncode(json));
  }

  /// Keys the save of a building has and the checksum does not see: they say how the building was made (a mine
  /// on iron), which follows from the game so far, and leaving them out keeps the checksum of every game, and of
  /// every recording made before the key existed, as it was.
  static const _saveOnlyKeys = ['ironMine'];

  static void _withoutBuildingKeys(Object? building) {
    if (building is Map<String, dynamic>) building.removeWhere((k, _) => _saveOnlyKeys.contains(k));
  }

  /// Takes the save-only keys out of the buildings in [json] (a state's JSON, with its buildings and the
  /// buildings a player remembers under fog of war).
  static void _withoutSaveOnlyKeys(Map<String, dynamic> json) {
    final buildings = json['buildings'];
    if (buildings is List) buildings.forEach(_withoutBuildingKeys);
    final memory = json['fogMemory']; // player -> building id -> {round, building}
    if (memory is Map) {
      for (final ofPlayer in memory.values) {
        if (ofPlayer is! Map) continue;
        for (final seen in ofPlayer.values) {
          if (seen is Map) _withoutBuildingKeys(seen['building']);
        }
      }
    }
  }

  /// The JSON text of each building asked for (a building never changes), as
  /// the bytes to hash; the [String] itself when it has a character that does
  /// not fit a byte.
  static final Expando<Object> _buildingText = Expando();

  static Object _textOf(Building b) => _buildingText[b] ??= _bytesOf(jsonEncode(b.toJson()..removeWhere((k, _) => _saveOnlyKeys.contains(k))));

  static Object _bytesOf(String text) {
    final bytes = Uint8List(text.length);
    for (var i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (c > 0xff) return text;
      bytes[i] = c;
    }
    return bytes;
  }

  static int _hashText(int h, String text) {
    for (var i = 0; i < text.length; i++) {
      h = _fnv(h, text.codeUnitAt(i));
    }
    return h;
  }

  /// Whether the recording says how its new units got their ids. One made
  /// without cannot be replayed exactly (apps before this stored no seed).
  static bool canReplayExactly(String text) {
    final first = jsonDecode(const LineSplitter().convert(text).first) as Map<String, dynamic>;
    return first['seed'] != null || first['idSeed'] != null;
  }

  /// Plays a recording again from its start: the same commands in the same
  /// order. Returns the final state, and says whether every round checksum
  /// matched (i.e. the game really came out the same).
  static ReplayResult replay(String text) {
    final entries = [
      for (final line in const LineSplitter().convert(text))
        if (line.trim().isNotEmpty) jsonDecode(line) as Map<String, dynamic>,
    ];
    if (entries.isEmpty || entries.first['e'] != 'start') {
      throw const FormatException('A recording starts with a "start" line');
    }
    final start = entries.first;
    final version = start['rulesVersion'] as int? ?? 0;
    if (version != rulesVersion) {
      throw StateError('Recorded under rules version $version, these are version $rulesVersion');
    }
    final previous = active;
    active = null; // a replay must not record itself
    try {
      // Loading a state draws ids itself (every unit is made anew first), so the
      // id stream is set up after it, not before.
      var state = GameState.fromJson(start['state'] as Map<String, dynamic>);
      final seed = start['seed'] as int?;
      final idSeed = start['idSeed'] as int?;
      final idCalls = start['idCalls'] as int? ?? 0;
      if (seed != null) GameRng.restoreIds(seed, idCalls);
      if (idSeed != null) GameRng.restoreIdStream(idSeed, idCalls);
      var rounds = 0, checked = 0, mismatches = 0, rejected = 0;
      for (final e in entries.skip(1)) {
        switch (e['e']) {
          case 'cmd':
            // The computer players also draw ids while they think; the replay
            // stands where the game stood.
            GameRng.advanceIdsTo(e['i'] as int? ?? 0);
            final r = executeCommand(state, CommandCodec.fromJson(e['c'] as Map<String, dynamic>));
            if (r.ok) {
              state = r.state;
            } else {
              rejected++;
            }
          case 'levels':
            state = state.copyWith(
              aiLevels: (e['levels'] as Map<String, dynamic>).cast<String, String>(),
              aiStyles: e['styles'] == null ? null : (e['styles'] as Map<String, dynamic>).cast<String, String>(),
            );
          case 'round':
            GameRng.advanceIdsTo(e['i'] as int? ?? 0);
            if (e['h'] != null) {
              checked++;
              if (checksum(state) != e['h']) mismatches++;
            }
            state = TurnService.finishRound(state);
            rounds++;
        }
      }
      return ReplayResult(state, rounds, checked, mismatches, rejected);
    } finally {
      active = previous;
    }
  }
}

class ReplayResult {
  final GameState state;
  final int rounds;

  /// Rounds whose checksum was compared, and how many did not match.
  final int checked;
  final int mismatches;

  /// Commands that were accepted when recorded but not on replay.
  final int rejected;

  const ReplayResult(this.state, this.rounds, this.checked, this.mismatches, this.rejected);

  bool get exact => mismatches == 0 && rejected == 0;
}

/// Whether numbers are those of a browser.
const bool _web = identical(0, 0.0);

/// One step of the FNV-1a hash: `((h ^ c) * 0x01000193) mod 2^32`. The plain
/// product does not fit the numbers of a browser (they are exact up to 2^53),
/// so there it is split: 0x01000193 is 2^24 + 0x193. Web and native agree.
@pragma('vm:prefer-inline')
int _fnv(int h, int c) {
  if (!_web) return ((h ^ c) * 0x01000193) & 0xffffffff;
  final x = (h ^ c) & 0xffffffff;
  return (x * 0x193 + (x & 0xff) * 0x1000000) & 0xffffffff;
}

/// The hash of [GameRecorder.checksum] over the text jsonEncode would write
/// for a value, without writing it: maps, lists, strings, numbers, booleans
/// and null as jsonEncode writes them.
class _JsonHash {
  int h = 0x811c9dc5;

  void _unit(int c) => h = _fnv(h, c);

  void _text(String t) => h = GameRecorder._hashText(h, t);

  /// Adds the JSON of a state written without its units and buildings
  /// ([json]), with [units] and [buildings] in front as the state writes
  /// them first: the text the whole state would give. The units are added
  /// field by field as [Unit.toJson] writes them, the buildings as their
  /// kept texts.
  /// [fogMemory] (not in [json]) comes last, as [GameState.toJson] writes it.
  bool addState(Map<String, dynamic> json, List<Unit> units, List<Building> buildings, Map<String, FogMemory> fogMemory) {
    _unit(0x7b); // {
    _string('units');
    _unit(0x3a); // :
    _unit(0x5b); // [
    for (var i = 0; i < units.length; i++) {
      if (i > 0) _unit(0x2c);
      if (!_addUnit(units[i])) return false;
    }
    _unit(0x5d); // ]
    _unit(0x2c);
    _string('buildings');
    _unit(0x3a);
    _unit(0x5b);
    for (var i = 0; i < buildings.length; i++) {
      if (i > 0) _unit(0x2c);
      _building(buildings[i]);
    }
    _unit(0x5d);
    for (final e in json.entries) {
      _unit(0x2c);
      _string(e.key);
      _unit(0x3a);
      if (!add(e.value)) return false;
    }
    if (fogMemory.values.any((m) => !m.isEmpty)) _addFogMemory(fogMemory);
    _unit(0x7d); // }
    return true;
  }

  /// The key `fogMemory` and its value, as [FogMemory.toJson] writes each
  /// player's: building id -> {round, building}.
  void _addFogMemory(Map<String, FogMemory> fogMemory) {
    _unit(0x2c);
    _string('fogMemory');
    _unit(0x3a);
    _unit(0x7b);
    var firstPlayer = true;
    for (final e in fogMemory.entries) {
      if (e.value.isEmpty) continue;
      if (!firstPlayer) _unit(0x2c);
      firstPlayer = false;
      _string(e.key);
      _unit(0x3a);
      _unit(0x7b);
      var first = true;
      for (final seen in e.value.buildings.entries) {
        if (!first) _unit(0x2c);
        first = false;
        _string(seen.key);
        _raw(_round);
        _int(seen.value.round);
        _raw(_buildingKey);
        _building(seen.value.building);
        _unit(0x7d);
      }
      _unit(0x7d);
    }
    _unit(0x7d);
  }

  static final Uint8List _round = Uint8List.fromList(':{"round":'.codeUnits),
      _buildingKey = Uint8List.fromList(',"building":'.codeUnits);

  void _building(Building b) {
    final text = GameRecorder._textOf(b);
    if (text is Uint8List) {
      _raw(text);
    } else {
      _text(text as String);
    }
  }

  /// The text in front of each value of a unit: the brace or comma, the key
  /// in quotes and the colon (plain ASCII, nothing to escape).
  static final List<Uint8List> _unitKeys = [
    for (final k in const [
      '{"id":', ',"type":', ',"position":{"x":', ',"y":', '},"maxActions":', //
      ',"actionsLeft":', ',"isSelected":', ',"attackValue":', ',"defenseValue":',
      ',"maxHealth":', ',"currentHealth":', ',"isCombatUnit":', ',"ownerID":',
      ',"xp":', ',"guardRound":', ',"exposedRound":',
    ])
      Uint8List.fromList(k.codeUnits),
  ];

  void _raw(Uint8List bytes) {
    var x = h;
    var i = 0;
    if (!_web) {
      // The low 32 bits of each product depend only on the low 32 bits before
      // it, so the native loop cuts to 32 bits once, at the end; in fours,
      // which saves a good part of the loop's own work.
      for (final end = bytes.length - 3; i < end; i += 4) {
        x = (x ^ bytes[i]) * 0x01000193;
        x = (x ^ bytes[i + 1]) * 0x01000193;
        x = (x ^ bytes[i + 2]) * 0x01000193;
        x = (x ^ bytes[i + 3]) * 0x01000193;
      }
      x &= 0xffffffff;
    }
    for (; i < bytes.length; i++) {
      x = _fnv(x, bytes[i]);
    }
    h = x;
  }

  /// A unit as [Unit.toJson] writes it, without the map.
  bool _addUnit(Unit u) {
    final keys = _unitKeys;
    _raw(keys[0]);
    _string(u.id);
    _raw(keys[1]);
    _string(u.type.name);
    _raw(keys[2]);
    _int(u.position.x);
    _raw(keys[3]);
    _int(u.position.y);
    // The values have fixed types: each is added as [add] adds its type.
    _raw(keys[4]);
    _int(u.maxActions);
    _raw(keys[5]);
    _int(u.actionsLeft);
    _raw(keys[6]);
    _raw(u.isSelected ? _true : _false);
    _raw(keys[7]);
    _int(u.attackValue);
    _raw(keys[8]);
    _int(u.defenseValue);
    _raw(keys[9]);
    _int(u.maxHealth);
    _raw(keys[10]);
    _int(u.currentHealth);
    _raw(keys[11]);
    _raw(u.isCombatUnit ? _true : _false);
    _raw(keys[12]);
    _string(u.ownerID);
    final xp = u.xp;
    if (xp > 0) {
      _raw(keys[13]);
      _int(xp);
    }
    final guard = u.combatCapability?.guardRound ?? 0;
    if (guard > 0) {
      _raw(keys[14]);
      _int(guard);
    }
    final exposed = u.combatCapability?.exposedRound ?? 0;
    if (exposed > 0) {
      _raw(keys[15]);
      _int(exposed);
    }
    _unit(0x7d);
    return true;
  }

  static final Uint8List _true = Uint8List.fromList('true'.codeUnits),
      _false = Uint8List.fromList('false'.codeUnits);

  /// Adds [value]; false if it holds anything else (then [h] is of no use).
  bool add(Object? value) {
    if (value is String) {
      _string(value);
    } else if (value is int) {
      _int(value);
    } else if (value is double) {
      if (!value.isFinite) return false;
      _text(jsonEncode(value));
    } else if (value is bool) {
      _text(value ? 'true' : 'false');
    } else if (value == null) {
      _text('null');
    } else if (value is List) {
      _unit(0x5b); // [
      for (var i = 0; i < value.length; i++) {
        if (i > 0) _unit(0x2c); // ,
        if (!add(value[i])) return false;
      }
      _unit(0x5d); // ]
    } else if (value is Map) {
      _unit(0x7b); // {
      var first = true;
      for (final e in value.entries) {
        final key = e.key;
        if (key is! String) return false;
        if (!first) _unit(0x2c);
        first = false;
        _string(key);
        _unit(0x3a); // :
        if (!add(e.value)) return false;
      }
      _unit(0x7d); // }
    } else {
      return false;
    }
    return true;
  }

  /// A string in quotes; one with anything to escape as jsonEncode writes it.
  /// Hashed while it is looked at: on the first character to escape the hash
  /// goes back to where the string began and takes the encoded text instead.
  void _string(String t) {
    final start = h;
    var x = _fnv(start, 0x22);
    for (var i = 0; i < t.length; i++) {
      final c = t.codeUnitAt(i);
      if (c < 0x20 || c > 0x7e || c == 0x22 || c == 0x5c) {
        h = start;
        _text(jsonEncode(t));
        return;
      }
      x = _fnv(x, c);
    }
    h = _fnv(x, 0x22);
  }

  /// The digits of [v] as [int.toString] writes them, without the text.
  void _int(int v) {
    if (v < 0) {
      // The smallest int has no positive counterpart: leave it to the text.
      if (v == -v) {
        _text(v.toString());
        return;
      }
      _unit(0x2d); // -
      v = -v;
    }
    var div = 1;
    while (v ~/ div >= 10) {
      div *= 10;
    }
    var x = h;
    while (div > 0) {
      x = _fnv(x, (0x30 + (v ~/ div) % 10));
      div ~/= 10;
    }
    h = x;
  }
}
