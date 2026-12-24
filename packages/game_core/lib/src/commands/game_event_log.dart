import 'dart:async';
import 'dart:collection';

import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../rules/game_changes.dart';
import '../rules/stealth_rules.dart';
import 'game_command.dart';

/// A readable trace of what happens in a game: every accepted command of
/// every player plus its consequences (buildings captured or destroyed, units
/// lost). Off by default; started with `flutter run --dart-define=EVENT_LOG=true`
/// the app switches it on and prints one `[EVENT]` line per entry, so a lost
/// game can be replayed from the console afterwards.
class GameEventLog {
  GameEventLog._();

  static bool enabled = false;

  /// Whether every entry is also printed (tools turn this off and read [entries]).
  static bool echo = true;

  /// Whether the printed lines are gathered and printed together once the
  /// work at hand is done (the same lines, in one print): printing every line
  /// on its own took as long as the computer players' moves in the browser.
  /// The lines then come after other prints of the same work, as one entry
  /// of the console; [entries] is the same either way.
  static bool printTogether = false;
  static final List<String> _toPrint = [];

  /// Moves are the bulk of the lines; turn this off to keep only the rest.
  static bool includeMoves = true;

  static const int _maxEntries = 20000;

  /// The latest entries, at most [_maxEntries], oldest first.
  static final List<String> entries = _Latest(_maxEntries);

  static String _p(Position p) => '(${p.x},${p.y})';

  /// Records [command] and what changed between [before] and [after].
  static void record(GameState before, GameState after, GameCommand command) {
    if (!enabled) return;
    final t = before.turn;
    final who = command.playerId;
    final lines = <String>[];

    switch (command) {
      case MoveUnit c:
        if (includeMoves) {
          final u = GameState.unitById(before.units, c.unitId);
          lines.add('$who move${c.covert ? ' covert' : ''} ${u?.type.name} ${u == null ? '?' : _p(u.position)} -> ${_p(c.target)}');
        }
      case Attack c:
        final u = GameState.unitById(before.units, c.unitId);
        final firstStrike = u != null && StealthRules.strikeFactor(before, u) > 1;
        lines.add('$who attack ${u?.type.name} ${u == null ? '?' : _p(u.position)} -> ${_p(c.target)}${firstStrike ? ' [stealth strike]' : ''}');
      // Diplomacy with its content, so a game's diplomacy can be read back.
      case Propose c:
        final terms = c.terms;
        lines.add('$who propose ${c.kind.name} -> ${c.other}${terms == null || terms.isEmpty ? '' : ' ${terms.toJson()}'}');
      case Respond c:
        lines.add('$who respond ${c.accept ? 'yes' : 'no'} <- ${c.from}${c.kind == null ? '' : ' ${c.kind!.name}'}');
      case DeclareWar c:
        lines.add('$who declareWar -> ${c.other}');
      case EndDeal c:
        lines.add('$who endDeal -> ${c.other}');
      case StealTechnology c:
        lines.add('$who stole ${c.techId}');
      case Hack c:
        lines.add('$who hack -> ${c.target}');
      case UpgradeUnit c:
        final u = GameState.unitById(before.units, c.unitId);
        lines.add('$who upgradeUnit ${u?.type.name ?? '?'} -> ${u?.spec.successor?.name ?? '?'}');
      default:
        lines.add('$who ${command.type}');
    }
    lines.addAll(describeChanges(before, after, actor: who));
    _add(t, lines);
  }

  /// Consequences only (used for tower fire at the end of a round).
  ///
  /// [starved] holds the ids of units that deserted for want of food: they are
  /// told as STARVED, not as killed by [source].
  static void recordChanges(GameState before, GameState after, String source, {Set<String>? starved}) {
    if (!enabled) return;
    _add(before.turn, describeChanges(before, after, actor: source, starved: starved));
  }

  /// Buildings that changed owner or disappeared, and units that died: [GameChanges] as lines of the log.
  static List<String> describeChanges(GameState before, GameState after,
          {required String actor, Set<String>? starved}) =>
      [
        for (final c in GameChanges.between(before, after, starved: starved))
          switch (c) {
            BuildingChange(kind: ChangeKind.gone) => '  DESTROYED ${c.before.type.name} ${_p(c.before.position)} of ${c.before.ownerID} by $actor',
            BuildingChange(kind: ChangeKind.captured) => '  CAPTURED ${c.before.type.name} ${_p(c.before.position)} ${c.before.ownerID} -> ${c.after!.ownerID}',
            BuildingChange() => '  DAMAGED ${c.before.type.name} ${_p(c.before.position)} of ${c.before.ownerID}: ${c.before.currentHealth} -> ${c.after!.currentHealth}',
            UnitChange(kind: ChangeKind.starved) => '  STARVED ${c.before.type.name} ${_p(c.before.position)} of ${c.before.ownerID} (deserted, no food)',
            UnitChange(kind: ChangeKind.gone) => '  KILLED ${c.before.type.name} ${_p(c.before.position)} of ${c.before.ownerID} (by $actor)',
            UnitChange() => '  HIT ${c.before.type.name} ${_p(c.before.position)} of ${c.before.ownerID}: ${c.before.currentHealth} -> ${c.after!.currentHealth}',
          },
      ];

  static void _printGathered() {
    if (_toPrint.isEmpty) return;
    // ignore: avoid_print
    print(_toPrint.join('\n'));
    _toPrint.clear();
  }

  static void _add(int turn, List<String> lines) {
    for (final line in lines) {
      final text = '[EVENT] t$turn $line';
      entries.add(text); // a full list forgets its oldest entry
      if (!echo) continue;
      if (printTogether) {
        if (_toPrint.isEmpty) scheduleMicrotask(_printGathered);
        _toPrint.add(text);
      } else {
        // ignore: avoid_print
        print(text);
      }
    }
  }
}

/// A list that keeps only its latest [capacity] entries: adding to a full
/// list drops the oldest one. Unlike removing the first entry of a plain
/// list, that costs nothing however long the list is. It grows by [add] only
/// (and shrinks by [clear], [removeAt] and the like).
class _Latest extends ListBase<String> {
  final int capacity;
  final List<String?> _ring;
  int _first = 0;
  int _length = 0;

  _Latest(this.capacity) : _ring = List<String?>.filled(capacity, null);

  int _at(int index) => (_first + index) % capacity;

  @override
  int get length => _length;

  @override
  set length(int value) {
    if (value < 0 || value > _length) throw UnsupportedError('A list of the latest entries only shrinks');
    for (var i = value; i < _length; i++) {
      _ring[_at(i)] = null;
    }
    _length = value;
    if (_length == 0) _first = 0;
  }

  @override
  String operator [](int index) {
    RangeError.checkValidIndex(index, this, 'index', _length);
    return _ring[_at(index)]!;
  }

  @override
  void operator []=(int index, String value) {
    RangeError.checkValidIndex(index, this, 'index', _length);
    _ring[_at(index)] = value;
  }

  @override
  void add(String element) {
    if (_length < capacity) {
      _ring[_at(_length)] = element;
      _length++;
    } else {
      _ring[_first] = element;
      _first = (_first + 1) % capacity;
    }
  }

  @override
  void clear() => length = 0;
}
