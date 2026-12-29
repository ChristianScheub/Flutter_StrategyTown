import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../auto_harvest/auto_harvest_service.dart';
import '../auto_harvest/auto_travel_service.dart';
import 'package:game_ai/game_ai.dart';

export 'package:game_ai/game_ai.dart' show SettlerOutcome, SettlerReport;

/// The settler autopilot (app only, off by default): at the start of the
/// player's turn every free settler walks to new land and founds a city there,
/// with the computer players' own site search (see [SettlerPilot]).
///
/// A settler is the player's as soon as they move it or give it an order
/// ("Send to…", explore, "By hand"); it stays theirs until they give it back.
class SettlerRunner extends ChangeNotifier {
  SettlerRunner({
    required this.read,
    required this.dispatch,
    required this.hasOrder,
    required this.destinationOf,
    this.computerPlays,
    this.onRally,
    this.endRally,
  });

  final GameState Function() read;
  final ActionResult Function(GameCommand command) dispatch;

  /// Whether the unit has a standing order (only the player gives settlers one).
  final bool Function(String unitId) hasOrder;

  /// Where the unit's standing order leads, if anywhere.
  final Position? Function(String unitId) destinationOf;

  /// Whether the computer player is playing the player's side (the full mode): its moves are not the player's.
  final bool Function()? computerPlays;

  /// Whether the unit walks to a rally point or waits there, and the way to end that.
  final bool Function(String unitId)? onRally;
  final void Function(Iterable<String> unitIds)? endRally;

  void Function(List<AutoNotice> notices)? onNotices;

  /// What the last run did with each settler (for the window).
  final _last = <String, SettlerReport>{};
  final _routes = TravelRoutes(plain: true);

  SettlerReport? reportOf(String unitId) => _last[unitId];

  /// Whether the autopilot is bringing [unit] to a site right now (not paused, not the player's, nothing in the way).
  bool isLookingAfter(Unit unit) =>
      !paused &&
      enabledFor(unit.ownerID) &&
      !isByHand(unit.id) &&
      !const {SettlerOutcome.waitsForEnemy, SettlerOutcome.noSite, SettlerOutcome.blocked}.contains(_last[unit.id]?.outcome);

  /// How far [unit] still has to walk to its goal: the length of its way, else the distance as the crow flies.
  int? distanceToGoal(GameState state, Unit unit) {
    final goal = goalOf(unit);
    if (goal == null) return null;
    if (goal == unit.position) return 0;
    final route = routeOf(state, unit);
    // (the route's tiles start after the unit's own)
    return route == null ? unit.position.manhattanDistance(goal) : route.tiles.length;
  }

  /// The planned way of [unit] to the site the autopilot takes it to.
  TravelRoute? routeOf(GameState state, Unit unit) {
    final goal = goalOf(unit);
    return goal == null || goal == unit.position ? null : AutoTravelService.plannedRoute(state, unit, goal, _routes);
  }

  /// The name of the city of [player] nearest to [p] ('' without a city).
  static String nearestCity(GameState state, String player, Position p) {
    Building? best;
    for (final b in state.buildings) {
      if (b.ownerID != player || b.type != BuildingType.cityCenter) continue;
      if (best == null || b.position.manhattanDistance(p) < best.position.manhattanDistance(p)) best = b;
    }
    return best == null ? '' : CityArea.of(state).nameOf(best.id);
  }

  /// "Stop all" of the hub.
  bool paused = true;

  final Set<String> _enabled = {};
  final Set<String> _byHand = {};
  final _pilots = <String, SettlerPilot>{};

  /// Where the last run left the settlers it moved, to tell its moves from the player's.
  final _expected = <String, (Position, int)>{};
  bool _running = false;

  bool enabledFor(String player) => _enabled.contains(player);
  bool get enabled => enabledFor(read().currentPlayerId);

  /// The player has this settler: the autopilot leaves it alone.
  bool isByHand(String unitId) => _byHand.contains(unitId) || hasOrder(unitId);

  /// Where the autopilot takes [unit] (null: nowhere, or not its business).
  Position? goalOf(Unit unit) =>
      !paused && enabledFor(unit.ownerID) && !isByHand(unit.id) ? _pilots[unit.ownerID]?.goals[unit.id] : null;

  void setEnabled(bool on) {
    final state = read();
    final me = state.currentPlayerId;
    if (!state.isHumanPlayer(me) || on == enabledFor(me)) return;
    on ? _enabled.add(me) : _enabled.remove(me);
    // Switched off, the old sites are given up: the settlers may be moved by hand before it is on again.
    if (!on) _forgetSites(me);
    notifyListeners();
    if (on) _run(me, midTurn: true);
  }

  /// "By hand": the autopilot leaves [unitId] alone.
  void takeOver(String unitId) {
    if (_take(unitId)) notifyListeners();
  }

  /// Gives [unitId] back to the autopilot; it goes on at once if it can. A
  /// standing order of the player has to be ended first (the caller does that).
  void giveBack(String unitId) {
    if (!_byHand.remove(unitId)) return;
    _expected.remove(unitId);
    notifyListeners();
    _run(read().currentPlayerId, midTurn: true);
  }

  void _forgetSites(String player) {
    final gone = _pilots.remove(player);
    for (final id in {...?gone?.goals.keys, ..._last.keys}) {
      _last.remove(id);
      _expected.remove(id);
    }
  }

  bool _take(String unitId) {
    for (final p in _pilots.values) {
      p.forget(unitId);
    }
    _expected.remove(unitId);
    _last.remove(unitId);
    return _byHand.add(unitId);
  }

  void startTurn(String me) => _run(me);

  /// To be called on every change of the game state: a settler the player moved
  /// or gave an order to is theirs.
  void observe(GameState? before, GameState next) {
    if (before == null) return;
    final me = next.currentPlayerId;
    if (!next.isHumanPlayer(me)) return;
    if (computerPlays?.call() ?? false) {
      // It moves the settlers as it likes; what the autopilot had planned is out of date.
      if (_pilots.containsKey(me)) {
        _forgetSites(me);
        notifyListeners();
      }
      return;
    }
    var changed = false;
    final sameTurn = next.turn == before.turn && before.currentPlayerId == me;
    for (final u in next.units) {
      // (the kind first: most of the thousands of units are no settlers, and telling owners apart takes longer)
      if (u.type != UnitType.settler || u.ownerID != me || _byHand.contains(u.id)) continue;
      if (hasOrder(u.id)) {
        changed |= _take(u.id);
        continue;
      }
      // The way to a rally point is not the player's hand (it goes on while the autopilot rests).
      if (onRally?.call(u.id) ?? false) {
        _expected.remove(u.id);
        continue;
      }
      // The engine moves units between turns (closed land); in a turn only commands do.
      if (_running || !sameTurn || !enabledFor(me)) continue;
      final was = GameState.unitById(before.units, u.id);
      if (was == null || (was.position == u.position && was.actionsLeft <= u.actionsLeft)) continue;
      if (_expected[u.id] != (u.position, u.actionsLeft)) changed |= _take(u.id);
    }
    if (changed) notifyListeners();
  }

  void _run(String me, {bool midTurn = false}) {
    if (_running || paused || !_enabled.contains(me)) return;
    final state = read();
    if (state.currentPlayerId != me || !state.isHumanPlayer(me) || state.isGameOver) return;
    final pilot = _pilots.putIfAbsent(me, SettlerPilot.new);
    // The settlers are this autopilot's while it is on: it goes before a rally point.
    endRally?.call([
      for (final u in state.units)
        if (u.ownerID == me && u.type == UnitType.settler && !_byHand.contains(u.id)) u.id,
    ]);
    final held = <String>{};
    final taken = <Position>[];
    for (final u in state.units) {
      if (u.ownerID != me || u.type != UnitType.settler) continue;
      if (hasOrder(u.id)) _take(u.id);
      if (_byHand.contains(u.id)) {
        held.add(u.id);
        final to = destinationOf(u.id);
        if (to != null) taken.add(to);
      } else if (midTurn && u.actionsLeft < u.maxActions && !pilot.goals.containsKey(u.id)) {
        // Already used this turn by someone else: from the next turn on.
        held.add(u.id);
      }
    }
    _running = true;
    final before = <String, SettlerOutcome?>{};
    final List<SettlerReport> reports;
    try {
      reports = pilot.run(state, me, dispatch: dispatch, held: held, taken: taken);
      final after = read();
      for (final r in reports) {
        // The way is looked at anew each turn: borders close and open.
        _routes.forget(r.unitId);
        before[r.unitId] = _last[r.unitId]?.outcome;
        _last[r.unitId] = r;
        final u = GameState.unitById(after.units, r.unitId);
        if (u != null) _expected[r.unitId] = (u.position, u.actionsLeft);
      }
    } finally {
      _running = false;
    }
    notifyListeners();
    final after = read();
    final notices = _notices(after, me, reports, before);
    if (notices.isNotEmpty) onNotices?.call(notices);
  }

  /// What the round report says. Settlers that are just walking share one
  /// line; a founding and an arrival have their own; a problem is told once, not
  /// every round it lasts.
  List<AutoNotice> _notices(
      GameState state, String me, List<SettlerReport> reports, Map<String, SettlerOutcome?> before) {
    final out = <AutoNotice>[];
    final walking = <SettlerReport>[];
    for (final r in reports) {
      final arrived = r.outcome == SettlerOutcome.arrived ||
          (r.outcome == SettlerOutcome.walking && r.goal == r.at);
      if (arrived) {
        final city = nearestCity(state, me, r.at);
        out.add(AutoNotice(r.unitId, AutoNoticeKind.settlerWaits,
            city.isEmpty ? tr('settlerRunner:arrivedFirst') : tr('settlerRunner:arrived', args: {'city': city}),
            at: r.at));
        continue;
      }
      if (r.outcome == SettlerOutcome.walking && r.goal != null) {
        walking.add(r);
        continue;
      }
      if (r.outcome == SettlerOutcome.founded) {
        final name = CityArea.of(state).nameOf(state.getBuildingAt(r.at)?.id ?? '');
        out.add(AutoNotice(r.unitId, AutoNoticeKind.settling, tr('settlerRunner:founded', args: {'name': name}), at: r.at));
        continue;
      }
      if (before[r.unitId] == r.outcome) continue;
      final key = switch (r.outcome) {
        SettlerOutcome.waitsForEnemy => 'settlerRunner:waitsForEnemy',
        SettlerOutcome.noSite => 'settlerRunner:noSite',
        SettlerOutcome.siteRefused => 'settlerRunner:siteRefused',
        _ => 'settlerRunner:blocked',
      };
      out.add(AutoNotice(r.unitId, AutoNoticeKind.settlerWaits, tr(key), at: r.at));
    }
    if (walking.length == 1) {
      final r = walking.single;
      final left = _wayLeft(state, r);
      final city = nearestCity(state, me, r.goal!);
      out.add(AutoNotice(
          r.unitId,
          AutoNoticeKind.settling,
          city.isEmpty
              ? tr('settlerRunner:walkingFirst', count: left)
              : tr('settlerRunner:walking', count: left, args: {'city': city}),
          at: r.at));
    } else if (walking.length > 1) {
      final tiles = [for (final r in walking) _wayLeft(state, r)]..sort();
      final list = tiles.length == 2
          ? tr('settlerRunner:and', args: {'first': tiles.first, 'last': tiles.last})
          : tiles.join(', ');
      out.add(AutoNotice(walking.first.unitId, AutoNoticeKind.settling,
          tr('settlerRunner:walkingMany', args: {'count': walking.length, 'tiles': list}),
          at: walking.first.at));
    }
    return out;
  }

  int _wayLeft(GameState state, SettlerReport r) {
    final unit = GameState.unitById(state.units, r.unitId);
    return (unit == null ? null : distanceToGoal(state, unit)) ?? r.goal!.manhattanDistance(r.at);
  }

  /// "1", "2", … when the player has more than one settler (else null): the
  /// window and the map call them by it.
  static int? numberOf(GameState state, Unit unit) {
    final own = [
      for (final u in state.units)
        if (u.ownerID == unit.ownerID && u.type == UnitType.settler) u.id,
    ];
    return own.length < 2 ? null : own.indexOf(unit.id) + 1;
  }

  void clearAll() {
    _pilots.clear();
    _expected.clear();
    _last.clear();
    if (_enabled.isEmpty && _byHand.isEmpty) return;
    _enabled.clear();
    _byHand.clear();
    notifyListeners();
  }

  Map<String, dynamic>? toJson() {
    final alive = {for (final u in read().units) u.id};
    final byHand = _byHand.where(alive.contains).toList()..sort();
    if (_enabled.isEmpty && byHand.isEmpty) return null;
    return {
      'players': _enabled.toList()..sort(),
      if (byHand.isNotEmpty) 'byHand': byHand,
      'goals': {
        for (final p in _pilots.entries)
          p.key: {for (final g in p.value.goals.entries) g.key: {'x': g.value.x, 'y': g.value.y}},
      },
    };
  }

  void restore(Object? json) {
    _pilots.clear();
    _expected.clear();
    _last.clear();
    _enabled.clear();
    _byHand.clear();
    if (json is Map) {
      final players = json['players'], byHand = json['byHand'], goals = json['goals'];
      if (players is List) _enabled.addAll(players.whereType<String>());
      if (byHand is List) _byHand.addAll(byHand.whereType<String>());
      if (goals is Map) {
        for (final e in goals.entries) {
          if (e.key is! String || e.value is! Map) continue;
          final to = <String, Position>{};
          for (final g in (e.value as Map).entries) {
            final v = g.value;
            if (g.key is String && v is Map && v['x'] is int && v['y'] is int) {
              to[g.key as String] = Position(x: v['x'] as int, y: v['y'] as int);
            }
          }
          _pilots[e.key as String] = SettlerPilot()..restore(to);
        }
      }
    }
    notifyListeners();
  }
}
