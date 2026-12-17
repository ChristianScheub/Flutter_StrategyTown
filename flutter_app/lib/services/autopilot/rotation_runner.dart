import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_service.dart';
import 'rotation_settings.dart';

/// The rotation of the fighters (app only): at the start of the player's turn
/// a wounded fighter that is not where it would heal walks to the nearest own
/// city (or barracks) as an order of the autopilot, heals there (the game's
/// own healing: a fifth of its health a round next to a home), and walks back
/// to where it was when it is well.
///
/// The player's commands always win: a fighter with an order of the player is
/// left alone, and a fighter that the player moves somewhere else is forgotten
/// by the rotation (it is no longer "ours"). Nothing but ordinary orders is
/// given (travel orders of the auto-harvest runner).
class RotationRunner extends ChangeNotifier {
  RotationRunner({
    required this.read,
    required this.orderOf,
    required this.assign,
  });

  final GameState Function() read;

  /// The standing order of a unit, if any (see [AutoOrder.auto]).
  final AutoOrderInfo? Function(String unitId) orderOf;

  /// Sends the unit to a position as an order of the autopilot (false: cannot).
  final bool Function(String unitId, Position to) assign;

  void Function(List<AutoNotice> notices)? onNotices;

  RotationSettings _settings = RotationSettings.off;
  RotationSettings get settings => _settings;

  /// "Stop all" of the hub.
  bool paused = false;

  /// The conductor starts the turn (see the hub's order).
  bool deferTurn = false;

  /// Fighters the rotation sent: unit id -> where it was.
  final Map<String, Position> _sent = {};
  Map<String, Position> get sent => Map.unmodifiable(_sent);

  /// Fighters the player took away from the rotation: left alone until they are
  /// no longer wounded (the player decided where they are).
  final Set<String> _released = {};
  Set<String> get released => Set.unmodifiable(_released);

  List<String> last = const [];

  void update(RotationSettings next) {
    if (next == _settings) return;
    _settings = next;
    notifyListeners();
    if (next.enabled) startTurn(read().currentPlayerId);
  }

  void clearAll() {
    _sent.clear();
    _released.clear();
    last = const [];
    if (_settings == RotationSettings.off) return;
    _settings = RotationSettings.off;
    notifyListeners();
  }

  void restore(RotationSettings settings, Map<String, Position> sent, [Set<String> released = const {}]) {
    _settings = settings;
    _sent
      ..clear()
      ..addAll(sent);
    _released
      ..clear()
      ..addAll(released);
    notifyListeners();
  }

  Map<String, dynamic>? toJson() => _settings == RotationSettings.off && _sent.isEmpty
      ? null
      : {
          'settings': _settings.toJson(),
          'sent': {for (final e in _sent.entries) e.key: {'x': e.value.x, 'y': e.value.y}},
          if (_released.isNotEmpty) 'released': _released.toList()..sort(),
        };

  static (RotationSettings, Map<String, Position>, Set<String>) fromJson(Object? json) {
    if (json is! Map) return (RotationSettings.off, const {}, const {});
    final sent = <String, Position>{};
    final raw = json['sent'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        if (e.key is String && v is Map && v['x'] is int && v['y'] is int) {
          sent[e.key as String] = Position(x: v['x'] as int, y: v['y'] as int);
        }
      }
    }
    final released = json['released'] is List ? (json['released'] as List).whereType<String>().toSet() : <String>{};
    return (RotationSettings.fromJson(json['settings']), sent, released);
  }

  /// Whether [u] stands where it heals (in or next to an own home).
  static bool atHome(GameState state, Unit u) => homes(state, u.ownerID, u).any((p) => p.manhattanDistance(u.position) <= 1);

  /// The positions of the own buildings that heal [u]: city centres, and
  /// barracks for fighters.
  static List<Position> homes(GameState state, String me, Unit u) => [
        for (final b in state.buildings)
          if (b.ownerID == me && (b.type == BuildingType.cityCenter || (u.isCombatUnit && b.type == BuildingType.barracks)))
            b.position,
      ];

  /// The nearest home of [u] (ties by y, x), or null.
  static Position? nearestHome(GameState state, String me, Unit u) {
    final list = homes(state, me, u)
      ..sort((a, b) {
        final d = a.manhattanDistance(u.position).compareTo(b.manhattanDistance(u.position));
        if (d != 0) return d;
        final y = a.y.compareTo(b.y);
        return y != 0 ? y : a.x.compareTo(b.x);
      });
    return list.firstOrNull;
  }

  void startTurn(String me) {
    if (!_settings.enabled || paused) return;
    final state = read();
    if (state.currentPlayerId != me || !state.isHumanPlayer(me) || state.isGameOver) return;
    final retreating = <String>[];
    final returning = <String>[];
    // 1. The fighters sent earlier: forget what the player took over, send the healed ones back.
    for (final id in _sent.keys.toList()) {
      final u = GameState.unitById(state.units, id);
      if (u == null || u.ownerID != me) {
        _sent.remove(id);
        continue;
      }
      final order = orderOf(id);
      if (order != null) {
        // Still walking on our order: wait. An order of the player: the unit is theirs again.
        if (!order.auto) {
          _sent.remove(id);
          _released.add(id);
        }
        continue;
      }
      if (!atHome(state, u)) {
        _sent.remove(id); // the player moved it away
        _released.add(id);
        continue;
      }
      if (u.currentHealth * 100 >= u.maxHealth * _settings.returnAt) {
        final back = _sent[id]!;
        if (back == u.position || assign(id, back)) {
          _sent.remove(id);
          if (back != u.position) returning.add(id);
        }
      }
    }
    // 2. Wounded fighters away from home retreat.
    final ids = <String>[
      for (final u in state.units)
        if (u.ownerID == me && u.isCombatUnit && u.type != UnitType.commander) u.id,
    ]..sort();
    for (final id in ids) {
      if (_sent.containsKey(id)) continue;
      final u = GameState.unitById(state.units, id)!;
      if (u.currentHealth * 100 >= u.maxHealth * _settings.retreatBelow) {
        _released.remove(id); // well again: the rotation looks at it anew
        continue;
      }
      if (_released.contains(id)) continue;
      if (atHome(state, u) || state.isEmbarked(id) || orderOf(id) != null) continue;
      final home = nearestHome(state, me, u);
      if (home == null) continue;
      final from = u.position;
      if (assign(id, home)) {
        _sent[id] = from;
        retreating.add(id);
      }
    }
    final parts = [
      if (retreating.isNotEmpty) '${retreating.length} ${retreating.length == 1 ? 'fighter retreats' : 'fighters retreat'} to heal',
      if (returning.isNotEmpty) '${returning.length} ${returning.length == 1 ? 'returns' : 'return'} healed',
    ];
    last = parts;
    notifyListeners();
    if (parts.isNotEmpty) {
      onNotices?.call([AutoNotice('', AutoNoticeKind.rotation, 'Rotation: ${parts.join(', ')}')]);
    }
  }
}

/// What the rotation needs to know about a unit's standing order.
class AutoOrderInfo {
  /// Whether the autopilot gave it (false: the player).
  final bool auto;
  const AutoOrderInfo(this.auto);
}
