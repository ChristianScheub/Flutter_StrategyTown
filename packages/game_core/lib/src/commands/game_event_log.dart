import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/units/unit.dart';
import '../models/map/position.dart';
import 'game_command.dart';

/// A readable trace of what happens in a game: every accepted command of
/// every player plus its consequences (buildings captured or destroyed, units
/// lost). Off by default; the app switches it on and prints one `[EVENT]` line
/// per entry, so a lost game can be replayed from the console afterwards.
class GameEventLog {
  GameEventLog._();

  static bool enabled = false;

  /// Whether every entry is also printed (tools turn this off and read [entries]).
  static bool echo = true;

  /// Moves are the bulk of the lines; turn this off to keep only the rest.
  static bool includeMoves = true;

  static const int _maxEntries = 20000;
  static final List<String> entries = [];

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
          final u = before.units.where((u) => u.id == c.unitId).firstOrNull;
          lines.add('$who move ${u?.type.name} ${u == null ? '?' : _p(u.position)} -> ${_p(c.target)}');
        }
      case Attack c:
        final u = before.units.where((u) => u.id == c.unitId).firstOrNull;
        lines.add('$who attack ${u?.type.name} ${u == null ? '?' : _p(u.position)} -> ${_p(c.target)}');
      default:
        lines.add('$who ${command.type}');
    }
    lines.addAll(describeChanges(before, after, actor: who));
    _add(t, lines);
  }

  /// Consequences only (used for tower fire at the end of a round).
  static void recordChanges(GameState before, GameState after, String source) {
    if (!enabled) return;
    _add(before.turn, describeChanges(before, after, actor: source));
  }

  /// Buildings that changed owner or disappeared, and units that died.
  static List<String> describeChanges(GameState before, GameState after, {required String actor}) {
    final out = <String>[];
    // Most commands change one or two entries: where both lists hold the same
    // ids in the same order, each entry is compared with its counterpart
    // only (same lines as the look-up by id, without building maps).
    final sameBuildings = _sameIds(before.buildings, after.buildings, (b) => b.id);
    final afterBuildings =
        sameBuildings ? const <String, Building>{} : {for (final b in after.buildings) b.id: b};
    for (var i = 0; i < before.buildings.length; i++) {
      final b = before.buildings[i];
      if (sameBuildings && identical(b, after.buildings[i])) continue;
      final now = sameBuildings ? after.buildings[i] : afterBuildings[b.id];
      if (now == null) {
        out.add('  DESTROYED ${b.type.name} ${_p(b.position)} of ${b.ownerID} by $actor');
      } else if (now.ownerID != b.ownerID) {
        out.add('  CAPTURED ${b.type.name} ${_p(b.position)} ${b.ownerID} -> ${now.ownerID}');
      } else if (now.currentHealth < b.currentHealth) {
        out.add('  DAMAGED ${b.type.name} ${_p(b.position)} of ${b.ownerID}: ${b.currentHealth} -> ${now.currentHealth}');
      }
    }
    final sameUnits = _sameIds(before.units, after.units, (u) => u.id);
    final afterUnits = sameUnits ? const <String, Unit>{} : {for (final u in after.units) u.id: u};
    for (var i = 0; i < before.units.length; i++) {
      final u = before.units[i];
      if (sameUnits && identical(u, after.units[i])) continue;
      final now = sameUnits ? after.units[i] : afterUnits[u.id];
      if (now == null) {
        out.add('  KILLED ${u.type.name} ${_p(u.position)} of ${u.ownerID} (by $actor)');
      } else if (now.currentHealth < u.currentHealth) {
        out.add('  HIT ${u.type.name} ${_p(u.position)} of ${u.ownerID}: ${u.currentHealth} -> ${now.currentHealth}');
      }
    }
    return out;
  }

  /// Whether [a] and [b] hold entries with the same ids in the same order
  /// (ids are unique within a list).
  static bool _sameIds<T>(List<T> a, List<T> b, String Function(T) id) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i]) && id(a[i]) != id(b[i])) return false;
    }
    return true;
  }

  static void _add(int turn, List<String> lines) {
    for (final line in lines) {
      final text = '[EVENT] t$turn $line';
      entries.add(text);
      if (entries.length > _maxEntries) entries.removeAt(0);
      // ignore: avoid_print
      if (echo) print(text);
    }
  }
}
