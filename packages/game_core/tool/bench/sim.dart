import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// The shared shell of the benchmark and the behaviour lock: sets a game up
/// from a [GameSpec] and plays it, either to time it (`timing`, `profile`) or
/// to fingerprint everything it did (`verify`).
///
/// A spec fixes everything that matters: seed, players, levels, map, options
/// and length. Two runs of the same spec on the same code must give the same
/// fingerprint; a speed-up must not change it.

/// 64-bit FNV-1a (the VM's ints wrap at 64 bits; the tools run on the VM only).
class Hash64 {
  int h = -3750763034362895579; // 0xcbf29ce484222325
  static const int _prime = 0x100000001b3;

  void addString(String s) {
    var x = h;
    for (var i = 0; i < s.length; i++) {
      x = (x ^ s.codeUnitAt(i)) * _prime;
    }
    h = x;
  }

  void addInt(int v) {
    h = (h ^ (v & 0xff)) * _prime;
    h = (h ^ ((v >> 8) & 0xff)) * _prime;
    h = (h ^ ((v >> 16) & 0xff)) * _prime;
    h = (h ^ ((v >> 24) & 0xff)) * _prime;
  }

  String get hex =>
      ((h >>> 32) & 0xffffffff).toRadixString(16).padLeft(8, '0') + (h & 0xffffffff).toRadixString(16).padLeft(8, '0');

  static String of(String text) => (Hash64()..addString(text)).hex;
}

class GameSpec {
  final String name;
  final int seed;
  final int players;
  final StartDistance distance;

  /// `AiDifficulty` names by seat; the last one is used for the seats after it.
  final List<String> levels;
  final int turns;
  final bool fog;
  final bool deepDiplomacy;
  final bool classic;
  final EventFrequency events;
  final EventFrequency sky;

  /// The app keeps the event log on; it costs time per command.
  final bool eventLog;

  /// Start from a saved game (name of a file, see [loadSaveText]) instead of a new one.
  final String? save;

  /// Remove this completed technology from every player's research in the save.
  final String? stripTech;

  /// With a save: the first player is a human who only ends the turn (the AI
  /// reacts differently to a human opponent).
  final bool humanSeat;

  const GameSpec(
    this.name, {
    required this.seed,
    required this.players,
    required this.levels,
    required this.turns,
    this.distance = StartDistance.medium,
    this.fog = false,
    this.deepDiplomacy = false,
    this.classic = false,
    this.events = EventFrequency.off,
    this.sky = EventFrequency.off,
    this.eventLog = false,
    this.save,
    this.stripTech,
    this.humanSeat = false,
  });

  /// Everything that decides the game, as text (what [hash] covers).
  String get description => 'seed=$seed players=$players distance=${distance.name} levels=${levels.join(',')} '
      'turns=$turns fog=$fog deep=$deepDiplomacy classic=$classic events=${events.name} sky=${sky.name} '
      'evlog=$eventLog save=${save ?? '-'} human=$humanSeat'
      '${stripTech == null ? '' : ' stripTech=$stripTech'}';

  /// Covers the bytes of the save too: a regenerated or edited save is another scenario.
  String get hash => Hash64.of('$description savebytes=${save == null ? '-' : saveHash(save!)}');
}

/// Where a save can be: the bench's own folder first, then the older ones.
String? findSave(String name) {
  for (final p in [
    'tool/bench/saves/$name.json.gz',
    'tool/bench/saves/$name.json',
    'tool/saves/$name.json',
    'tool/$name.json',
  ]) {
    if (File(p).existsSync()) return p;
  }
  return null;
}

String loadSaveText(String name) {
  final path = findSave(name);
  if (path == null) throw StateError('save "$name" not found (run from packages/game_core)');
  return path.endsWith('.gz')
      ? utf8.decode(gzip.decode(File(path).readAsBytesSync()))
      : File(path).readAsStringSync();
}

final Map<String, String> _saveHashes = {};

/// A hash of the text of a save (what the scenarios that use it depend on).
GameState withoutTechnology(GameState state, String? stripTech) {
  if (stripTech == null) return state;
  return state.copyWith(research: {
    for (final entry in state.research.entries)
      entry.key: entry.value.copyWith(completed: {...entry.value.completed}..remove(stripTech)),
  });
}

String saveHash(String name) => _saveHashes[name] ??= Hash64.of(loadSaveText(name));

class SimGame {
  final ProviderContainer container;
  final GameStateNotifier notifier;
  final GameController ctl;
  final List<String> ids;
  SimGame(this.container, this.notifier, this.ctl, this.ids);

  GameState get state => container.read(gameStateProvider);
  void dispose() => container.dispose();
}

/// Sets the game of [spec] up exactly like `tool/determinism_check.dart` does,
/// so the lines of both tools agree for the same arguments.
SimGame setup(GameSpec spec) {
  TurnOrchestrator.verbose = false;
  GameEventLog.enabled = spec.eventLog;
  GameEventLog.echo = false;
  GameEventLog.entries.clear();
  GameRng.seed(spec.seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(
        aiPlayerCount: spec.players,
        distance: spec.distance,
        worldStyle: spec.classic ? WorldStyle.classic : WorldStyle.realistic,
      );
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  if (spec.save != null) {
    final json = jsonDecode(loadSaveText(spec.save!)) as Map<String, dynamic>;
    if (spec.humanSeat) {
      final players = (json['playerManager'] as Map<String, dynamic>)['players'] as Map<String, dynamic>;
      (players.values.first as Map<String, dynamic>)['type'] = 'human';
    }
    notifier.updateState(withoutTechnology(GameState.fromJson(json), spec.stripTech));
  }
  notifier.setEventFrequency(spec.events);
  notifier.setSkyFrequency(spec.sky);
  if (spec.fog) notifier.setFogOfWar(true);
  if (spec.deepDiplomacy) notifier.setDiplomacyDeep(true);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  for (var i = 0; i < ids.length; i++) {
    if (c.read(gameStateProvider).playerManager.isHumanPlayer(ids[i])) continue;
    final level = AiDifficulty.byName(spec.levels[i < spec.levels.length ? i : spec.levels.length - 1]) ??
        AiDifficulty.easy;
    notifier.setAiPlayerProfile(ids[i], level.profile);
    if (spec.save == null && !level.profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
    }
  }
  return SimGame(c, notifier, ctl, ids);
}

/// How a game is played.
enum Mode {
  /// Only the end of each round is timed (nothing else runs in the timed part).
  timing,

  /// Like [timing] with the per-module clocks and call counters switched on.
  profile,

  /// Every accepted command, every round and the state are fingerprinted.
  verify,
}

/// Plays [spec] and returns what happened as JSON-able data.
///
/// `behaviour` is the same in every mode (and equals the line of
/// `tool/determinism_check.dart` for the same game); `commands` and `trail`
/// only come with [Mode.verify].
Map<String, dynamic> playGame(GameSpec spec, Mode mode) {
  TurnOrchestrator.agentErrors = 0;
  final g = setup(spec);
  GameRecorder? rec;
  final trail = Hash64();
  final stateTrail = Hash64();
  final eventTrail = Hash64();
  // The command trail every 10 rounds: where two runs part ways (see golden.dart).
  final checkpoints = <String, String>{};
  var commands = 0, recorderLines = 0, eventLines = 0;
  if (mode == Mode.verify) {
    rec = GameRecorder.start(g.state, notes: {'spec': spec.name});
    for (final l in rec.lines) {
      trail.addString(l);
    }
    rec.lines.clear();
  }
  if (mode == Mode.profile) {
    RuleBasedAgent.measure = true;
    RuleBasedAgent.timings.clear();
    PathFinder.measure = true;
    PathFinder.pathCalls = PathFinder.pathMicros = PathFinder.reachCalls = PathFinder.reachMicros = 0;
    PathFinder.pathNodes = PathFinder.reachNodes = 0;
    GameState.measure = true;
    GameState.gameOverRuns = 0;
    ResearchRules.victorsRuns = 0;
    Perception.measure = true;
    Perception.perceptionScans = Perception.concealTiles = 0;
  }
  final roundUs = <int>[];
  final sw = Stopwatch();
  var rounds = 0x811c9dc5;
  for (var t = 0; t < spec.turns; t++) {
    if (g.state.isGameOver) break;
    if (spec.eventLog) GameEventLog.entries.clear();
    sw
      ..reset()
      ..start();
    g.ctl.endTurn();
    sw.stop();
    roundUs.add(sw.elapsedMicroseconds);
    final s = g.state;
    // Not timed: the chain of per-round checksums of tool/determinism_check.dart.
    rounds = ((rounds ^ GameRecorder.checksum(s)) * 0x01000193) & 0xffffffff;
    if (rec != null) {
      for (final l in rec.lines) {
        trail.addString(l);
        trail.addInt(0x0a);
        recorderLines++;
        if (l.startsWith('{"e":"cmd"')) commands++;
      }
      rec.lines.clear();
      if (s.turn % 10 == 0) checkpoints['${s.turn}'] = trail.hex;
      // The whole state, map and history included (the checksum leaves them out).
      if (s.turn % 25 == 0) stateTrail.addString(jsonEncode(s.toJson()));
      if (spec.eventLog) {
        for (final line in GameEventLog.entries) {
          eventTrail.addString(line);
          eventTrail.addInt(0x0a);
          eventLines++;
        }
      }
    }
  }
  rec?.stop();
  final end = g.state;
  final out = <String, dynamic>{
    'behaviour': {
      'winner': end.isGameOver && end.winnerIds.isNotEmpty ? end.winnerIds.join('+') : 'none',
      'turn': end.turn,
      'final': GameRecorder.checksum(end),
      'rounds': rounds,
      'ids': GameRng.idCalls,
      // A computer player that crashed is caught and skipped by the game; a
      // crash must never pass for "faster".
      'agentErrors': TurnOrchestrator.agentErrors,
    },
    'roundMs': [for (final u in roundUs) double.parse((u / 1000).toStringAsFixed(3))],
    'totalMs': double.parse((roundUs.fold<int>(0, (a, b) => a + b) / 1000).toStringAsFixed(3)),
    'units': end.units.length,
    'buildings': end.buildings.length,
    'peakRssMb': (ProcessInfo.maxRss / (1024 * 1024)).round(),
  };
  if (mode == Mode.verify) {
    stateTrail.addString(jsonEncode(end.toJson()));
    out['verify'] = {
      'commands': commands,
      'lines': recorderLines,
      'trail': trail.hex,
      'checkpoints': checkpoints,
      'stateTrail': stateTrail.hex,
      if (spec.eventLog) 'eventLines': eventLines,
      if (spec.eventLog) 'eventTrail': eventTrail.hex,
    };
  }
  if (mode == Mode.profile) {
    out['modulesMs'] = {
      for (final e in RuleBasedAgent.timings.entries) e.key: double.parse((e.value / 1000).toStringAsFixed(1)),
    };
    out['counters'] = {
      'pathCalls': PathFinder.pathCalls,
      'reachCalls': PathFinder.reachCalls,
      'idCalls': GameRng.idCalls,
      // The work counters of the performance gate (arsenal concept N-02).
      'pathNodes': PathFinder.pathNodes,
      'reachNodes': PathFinder.reachNodes,
      'gameOverRuns': GameState.gameOverRuns,
      'victorsRuns': ResearchRules.victorsRuns,
      // The concealment layer (N-02b, stage 2): the concealed sets worked out and the tiles they looked at.
      'perceptionScans': Perception.perceptionScans,
      'concealTiles': Perception.concealTiles,
    };
    out['pathMs'] = double.parse(((PathFinder.pathMicros + PathFinder.reachMicros) / 1000).toStringAsFixed(1));
    RuleBasedAgent.measure = false;
    PathFinder.measure = false;
    GameState.measure = false;
    Perception.measure = false;
  }
  g.dispose();
  return out;
}
