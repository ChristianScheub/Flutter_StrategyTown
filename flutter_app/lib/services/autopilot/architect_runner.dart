import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../../ui3d/render/scene_painter.dart' show PlacementGhost, plannedGhosts;
import '../auto_harvest/auto_harvest_service.dart';
import 'architect_settings.dart';
import 'architect_sites.dart';
import 'savings.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// What a job of the plan is doing, for the list.
enum JobState { queued, noArchitect, onTheWay, waitingForResources, noSite, blocked }

/// The architect autopilot: works through the build plan of every city. Each
/// city builds one thing at a time (the first line of its plan); a free
/// architect is sent to the site, and builds there as soon as the building
/// can be paid. It gives ordinary commands only (the architect's trip is an
/// order of the auto-harvest runner), so the rules and the recording see what
/// a click would give.
class ArchitectRunner extends ChangeNotifier {
  ArchitectRunner({
    required this.read,
    required this.dispatch,
    required this.hasOrder,
    required this.isHandsOff,
    required this.assign,
    this.buildMore,
    this.endRally,
    void Function(void Function())? schedule,
  }) : _schedule = schedule ?? scheduleMicrotask;

  final GameState Function() read;
  final ActionResult Function(GameCommand command) dispatch;

  /// Whether the unit has an order of its own / was taken over by the player.
  final bool Function(String unitId) hasOrder;
  final bool Function(String unitId) isHandsOff;

  /// Ends the way to a rally point (walking or waiting) of the units named.
  final void Function(Iterable<String> unitIds)? endRally;

  /// Sends the architect to [site] to build [type] there (false: cannot).
  final bool Function(String unitId, Position site, BuildingType type) assign;

  /// Architects with a blueprint of the player's: the autopilot leaves them alone.
  bool Function(String unitId)? reserved;

  /// What the player's blueprints will build, and where: not planned a second time.
  List<(BuildingType, Position)> Function(String me)? reservedSites;

  bool _isReserved(String unitId) => reserved?.call(unitId) ?? false;

  /// Whether the blueprints already fill the limit of [type] (libraries, ...).
  bool _limitTaken(GameState state, String me, BuildingType type) {
    final max = BuildRules.maxPerPlayer[type];
    if (max == null) return false;
    final planned = reservedSites?.call(me).where((s) => s.$1 == type).length ?? 0;
    return planned > 0 && state.buildings.where((b) => b.ownerID == me && b.type == type).length + planned >= max;
  }

  Set<Position> _takenSites(String me) => {
        for (final l in _plans.values)
          for (final j in l)
            if (j.site != null) j.site!,
        for (final s in reservedSites?.call(me) ?? const <(BuildingType, Position)>[]) s.$2,
      };

  /// Whether the research autopilot asks for more libraries and universities.
  final bool Function()? buildMore;

  void Function(List<AutoNotice> notices)? onNotices;
  final void Function(void Function()) _schedule;

  ArchitectSettings _settings = ArchitectSettings.off;
  ArchitectSettings get settings => _settings;

  /// The plans by city id.
  final Map<String, List<BuildJob>> _plans = {};
  Map<String, List<BuildJob>> get plans => {for (final e in _plans.entries) e.key: List.unmodifiable(e.value)};

  int _nextId = 1;

  /// "Stop all" of the hub.
  bool paused = false;

  /// What saving areas above keep from the architects (set by the hub).
  Map<ResourceType, int> Function(GameState state, String me)? held;

  /// The [BuildJob.source] of a building the goal "Research buildings" asked for. Saved with the job, so it stays
  /// English; the planning window shows it in the app's language.
  static const researchSource = 'Research buildings';

  /// The next building the plans pay for: one an architect is on the way to, else the line that would be started next.
  SavingTarget? savingTarget(GameState state, String me) {
    if (!_settings.enabled) return null;
    SavingTarget target(String cityId, BuildJob job) => SavingTarget(
        tr('savings:inCity', args: {'name': job.type.nameIn(null), 'city': CityArea.of(state).nameOf(cityId)}),
        ResearchRules.buildCost(state, me, job.type),
        reserve: _settings.reserve);
    for (final cityId in _plans.keys.toList()..sort()) {
      for (final job in _plans[cityId]!) {
        // A line that is built, or whose architect was taken over, is only cleared on the architects' next run.
        final u = job.unitId;
        if (u == null || GameState.unitById(state.units, u) == null || _isReserved(u) || isHandsOff(u) || !hasOrder(u)) continue;
        if (!_stands(state, me, job)) return target(cityId, job);
      }
    }
    // With no architect and none to be trained, nothing is going to be built.
    if (!_settings.trainArchitect && !state.units.any((u) => u.ownerID == me && u.type == UnitType.architect)) return null;
    for (final (cityId, job) in _heads(state, me)) {
      if (!ResearchRules.canBuild(state, me, job.type)) continue;
      if (job.site == null || !ArchitectSites.allowed(state, me, job.type, job.site!)) continue;
      return target(cityId, job);
    }
    return null;
  }

  static bool _stands(GameState state, String me, BuildJob job) =>
      job.site != null && state.buildings.any((b) => b.ownerID == me && b.type == job.type && b.position == job.site);

  /// The autopilot conductor starts the turn (see the hub's money order).
  bool deferTurn = false;

  void startTurn(String playerId) {
    if (_settings.enabled) _run(playerId);
  }

  final Set<(int, String)> _done = {};
  bool _running = false;

  /// What the last run did, for tests and the window.
  List<String> last = const [];

  List<BuildJob> jobsOf(String cityId) => List.unmodifiable(_plans[cityId] ?? const []);

  int get jobCount => _plans.values.fold(0, (n, l) => n + l.length);

  // ---- the player's edits ---------------------------------------------------

  /// Adds a line at the end of [cityId]'s plan. [site]: the place the player
  /// chose (null: the autopilot picks one).
  BuildJob add(String cityId, BuildingType type, {Position? site, String source = 'player'}) {
    final job = BuildJob(_nextId++, type, site: site, chosen: site != null, source: source);
    (_plans[cityId] ??= []).add(job);
    assignSites();
    _changed();
    return _plans[cityId]!.firstWhere((j) => j.id == job.id);
  }

  void remove(String cityId, int jobId) {
    final list = _plans[cityId];
    if (list == null) return;
    list.removeWhere((j) => j.id == jobId);
    if (list.isEmpty) _plans.remove(cityId);
    _changed();
  }

  /// Where the line [jobId] stands in [cityId]'s plan (-1: not there).
  int indexOf(String cityId, int jobId) => _plans[cityId]?.indexWhere((j) => j.id == jobId) ?? -1;

  /// Puts a line that was taken out back where it was, with its place. Its
  /// architect is assigned anew.
  void putBack(String cityId, BuildJob job, int index) {
    final list = _plans[cityId] ??= [];
    final back = BuildJob(job.id, job.type, site: job.site, chosen: job.chosen, source: job.source);
    list.insert(index.clamp(0, list.length), back);
    _changed();
  }

  /// Moves a line by [by] places (-1 up, +1 down); [toTop] puts it first.
  void move(String cityId, int jobId, {int by = 0, bool toTop = false}) {
    final list = _plans[cityId];
    if (list == null) return;
    final i = list.indexWhere((j) => j.id == jobId);
    if (i < 0) return;
    final to = toTop ? 0 : (i + by).clamp(0, list.length - 1);
    if (to == i) return;
    list.insert(to, list.removeAt(i));
    _changed();
  }

  /// Gives a line another place (the player's choice).
  void setSite(String cityId, int jobId, Position site) {
    final list = _plans[cityId];
    if (list == null) return;
    final i = list.indexWhere((j) => j.id == jobId);
    if (i < 0) return;
    list[i] = list[i].copyWith(site: site, chosen: true);
    _changed();
  }

  void update(ArchitectSettings next) {
    if (next == _settings) return;
    _settings = next;
    _changed();
    if (!next.enabled) return;
    final state = read();
    _done.add((state.turn, state.currentPlayerId));
    _run(state.currentPlayerId); // a change by the player acts at once
  }

  void clearAll() {
    _done.clear();
    last = const [];
    if (_settings == ArchitectSettings.off && _plans.isEmpty) return;
    _settings = ArchitectSettings.off;
    _plans.clear();
    _nextId = 1;
    _changed();
  }

  // ---- saving ------------------------------------------------------------------

  Map<String, dynamic>? toJson() {
    if (_settings == ArchitectSettings.off && _plans.isEmpty) return null;
    return {
      'settings': _settings.toJson(),
      'next': _nextId,
      'plans': {
        for (final e in _plans.entries) e.key: [for (final j in e.value) j.toJson()],
      },
    };
  }

  void restore(Object? json) {
    _done.clear();
    _plans.clear();
    _settings = ArchitectSettings.off;
    _nextId = 1;
    if (json is Map) {
      _settings = ArchitectSettings.fromJson(json['settings']);
      final next = json['next'];
      if (next is int) _nextId = next;
      final plans = json['plans'];
      if (plans is Map) {
        for (final e in plans.entries) {
          if (e.key is! String || e.value is! List) continue;
          final jobs = [for (final j in e.value as List) BuildJob.fromJson(j)].whereType<BuildJob>().toList();
          if (jobs.isNotEmpty) {
            _plans[e.key as String] = jobs;
            for (final j in jobs) {
              if (j.id >= _nextId) _nextId = j.id + 1;
            }
          }
        }
      }
    }
    _changed();
  }

  // ---- the turn ----------------------------------------------------------------

  /// A city founded (or taken) just now gets the template chosen for new
  /// cities. Only noted: the architects do not build from templates yet.
  void _noteNewCities(GameState before, GameState next) {
    final template = _settings.newCityTemplate;
    if (template == null || identical(before.buildings, next.buildings)) return;
    final me = next.currentPlayerId;
    if (me != before.currentPlayerId || !next.isHumanPlayer(me)) return;
    final old = {
      for (final c in CityArea.of(before).cities)
        if (c.ownerID == me) c.id,
    };
    for (final c in CityArea.of(next).cities) {
      if (c.ownerID != me || old.contains(c.id) || _settings.templates.containsKey(c.id)) continue;
      _settings = _settings.withTemplate(c.id, template);
      notifyListeners();
    }
  }

  void observe(GameState? before, GameState next) {
    if (before == null || _running) return;
    _noteNewCities(before, next);
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && !deferTurn && next.isHumanPlayer(player) && !next.isGameOver && _settings.enabled) {
      if (_done.add((next.turn, player))) _schedule(() => _run(player));
    }
    // The ghosts follow the game: a building that stands now is no ghost.
    if (_plans.isNotEmpty) _publish();
  }

  /// The state of the first line of every city's plan (the others: queued).
  JobState stateOf(GameState state, String cityId, BuildJob job) {
    final me = state.currentPlayerId;
    final head = _plans[cityId]?.firstOrNull;
    if (head?.id != job.id) return JobState.queued;
    if (job.site == null) return JobState.noSite;
    if (!ArchitectSites.allowed(state, me, job.type, job.site!)) return JobState.blocked;
    if (job.unitId != null) {
      final u = GameState.unitById(state.units, job.unitId!);
      if (u != null) {
        final cost = ResearchRules.buildCost(state, me, job.type);
        final free = Savings.without(state.getPlayerResources(me), held?.call(state, me) ?? const {});
        return free.hasEnoughMultiple(cost) ? JobState.onTheWay : JobState.waitingForResources;
      }
    }
    if (!ResearchRules.canBuild(state, me, job.type)) return JobState.blocked;
    return JobState.noArchitect;
  }


  /// Gives every line a place that has none (or whose picked place is no
  /// longer allowed), so the whole plan shows on the map even while the
  /// autopilot is off. A place the player chose stays; one a unit is on its
  /// way to stays.
  void assignSites() {
    final state = read();
    final me = state.currentPlayerId;
    assignSitesFor(state, me, _takenSites(me));
  }

  void assignSitesFor(GameState state, String me, Set<Position> taken) {
    for (final e in _plans.entries) {
      for (final j in [...e.value]) {
        final ok = j.site != null && (j.chosen || ArchitectSites.allowed(state, me, j.type, j.site!));
        if (ok || j.unitId != null) continue;
        taken.remove(j.site);
        final site = ArchitectSites.pick(state, me, e.key, j.type, taken: taken);
        if (site != null) taken.add(site);
        _replace(e.key, j.copyWith(site: site, clearSite: site == null));
      }
    }
  }

  void _run(String playerId) {
    if (_running || paused || !_settings.enabled) return;
    final start = read();
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    // The architects are this autopilot's while it is on: it goes before a rally point.
    endRally?.call([
      for (final u in start.units)
        if (u.ownerID == playerId && u.type == UnitType.architect) u.id,
    ]);
    _running = true;
    final lines = <String>[];
    try {
      _cleanup(start, playerId, lines);
      _goals(start, playerId);
      _work(start, playerId, lines);
    } finally {
      _running = false;
    }
    last = lines;
    _changed();
    if (lines.isNotEmpty) {
      onNotices?.call([AutoNotice('', AutoNoticeKind.architect, tr('architectRunner:notice', args: {'parts': lines.join(', ')}))]);
    }
  }

  /// Drops lines whose city is gone and lines whose building now stands.
  void _cleanup(GameState state, String me, List<String> lines) {
    final cities = {
      for (final b in state.buildings)
        if (b.ownerID == me && b.type == BuildingType.cityCenter) b.id,
    };
    _plans.removeWhere((id, _) => !cities.contains(id));
    for (final list in _plans.values) {
      final kept = <BuildJob>[];
      for (final j in list) {
        if (_stands(state, me, j)) {
          lines.add(tr('architectRunner:built', args: {'name': j.type.nameIn(null)}));
          continue;
        }
        // An architect that is gone or was taken over no longer works on it.
        final u = j.unitId;
        if (u != null && (GameState.unitById(state.units, u) == null || _isReserved(u) || isHandsOff(u) || !hasOrder(u))) {
          kept.add(j.copyWith(clearUnit: true));
        } else {
          kept.add(j);
        }
      }
      list
        ..clear()
        ..addAll(kept);
    }
    _plans.removeWhere((_, l) => l.isEmpty);
  }

  /// The goal "Research buildings": a library or university line when the
  /// research autopilot asks for more and none is planned.
  void _goals(GameState state, String me) {
    if (buildMore?.call() != true) return;
    final city = _firstCity(state, me);
    if (city == null) return;
    int have(BuildingType t) => state.buildings.where((b) => b.ownerID == me && b.type == t).length;
    bool planned(BuildingType t) => _plans.values.any((l) => l.any((j) => j.type == t));
    if (have(BuildingType.library) < 3 && !planned(BuildingType.library) && ResearchRules.canBuild(state, me, BuildingType.library)) {
      add(city, BuildingType.library, source: researchSource);
    }
    final area = CityArea.of(state);
    for (final c in area.cities) {
      if (c.ownerID != me) continue;
      final cap = CityArea.universitiesFor(c.level);
      final here = state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.university).length;
      if (have(BuildingType.library) > 0 &&
          here < cap &&
          !planned(BuildingType.university) &&
          ResearchRules.canBuild(state, me, BuildingType.university)) {
        add(c.id, BuildingType.university, source: researchSource);
        break;
      }
    }
  }

  String? _firstCity(GameState state, String me) {
    final ids = [
      for (final b in state.buildings)
        if (b.ownerID == me && b.type == BuildingType.cityCenter) b.id,
    ]..sort();
    return ids.firstOrNull;
  }

  void _work(GameState state, String me, List<String> lines) {
    final stock = state.getPlayerResources(me);
    // What the architects leave alone this round (a share of the store at
    // the start of the round).
    final keep = {
      for (final t in ResourceType.values) t: (stock.getAmount(t) * _settings.reserve / 100).floor(),
    };
    final kept = held?.call(state, me) ?? const <ResourceType, int>{};
    var budget = {for (final t in ResourceType.values) t: stock.getAmount(t) - keep[t]! - (kept[t] ?? 0)};
    assignSitesFor(state, me, _takenSites(me));
    final heads = _heads(state, me);
    final busy = <String>{
      for (final l in _plans.values)
        for (final j in l)
          if (j.unitId != null) j.unitId!,
    };
    var trained = false;
    for (final (cityId, job0) in heads) {
      var job = job0;
      if (!ResearchRules.canBuild(state, me, job.type)) continue;
      if (job.site == null || !ArchitectSites.allowed(state, me, job.type, job.site!)) continue;
      if (job.unitId != null) continue; // an architect is on its way
      // A blueprint of the player has the tile or fills the limit already.
      if (_limitTaken(state, me, job.type) || (reservedSites?.call(me).any((s) => s.$2 == job.site) ?? false)) continue;
      final cost = ResearchRules.buildCost(state, me, job.type);
      final affordable = cost.entries.every((e) => (budget[e.key] ?? 0) >= e.value);
      if (!affordable) continue; // saves up: later lines of this plan wait
      final (architect, hasIdle) = _freeArchitect(state, me, job.site!, busy);
      if (architect == null) {
        if (!hasIdle && _settings.trainArchitect && !trained) {
          final centre = state.buildings.where((b) => b.id == cityId).firstOrNull;
          if (centre != null && _leavesHeld(me, centre, kept) && dispatch(TrainUnit(me, centre.id, UnitType.architect)).ok) {
            trained = true;
            lines.add(tr('architectRunner:trained'));
          }
        }
        continue;
      }
      if (!assign(architect.id, job.site!, job.type)) continue;
      busy.add(architect.id);
      _replace(cityId, job.copyWith(unitId: architect.id));
      for (final e in cost.entries) {
        budget[e.key] = (budget[e.key] ?? 0) - e.value;
      }
      lines.add(tr('architectRunner:started', args: {'name': job.type.nameIn(null)}));
    }
  }

  /// The first line of every city's plan that the architects work on: in war, defence first; then by city id.
  List<(String, BuildJob)> _heads(GameState state, String me) {
    final atWar = state.activePlayerIds.any((p) => p != me && state.diplomacy.status(me, p) == DiplomaticStatus.war);
    bool defence(BuildingType t) => t == BuildingType.defensiveTower || t == BuildingType.wall || t == BuildingType.flakTower;
    return [
      for (final e in _plans.entries)
        if (!_settings.offCities.contains(e.key) && e.value.isNotEmpty) (e.key, e.value.first),
    ]..sortSame((a, b) {
        if (_settings.defenceFirst && atWar) {
          final d = (defence(a.$2.type) ? 0 : 1).compareTo(defence(b.$2.type) ? 0 : 1);
          if (d != 0) return d;
        }
        return a.$1.compareTo(b.$1);
      });
  }

  /// Whether training an architect at [centre] leaves what is saved up untouched.
  bool _leavesHeld(String me, Building centre, Map<ResourceType, int> kept) {
    if (kept.isEmpty || centre is! UnitTrainer) return true;
    final state = read();
    final cost = ResearchRules.trainingCost(state, me, centre as UnitTrainer, UnitType.architect);
    return Savings.without(state.getPlayerResources(me), kept).hasEnoughMultiple(cost);
  }

  // Distinguish an unreachable job from a shortage of architects.
  (Unit?, bool) _freeArchitect(GameState state, String me, Position site, Set<String> busy) {
    Unit? best;
    var hasIdle = false;
    var bestD = 1 << 30;
    for (final u in state.units) {
      if (u.ownerID != me || u.type != UnitType.architect || busy.contains(u.id)) continue;
      if (_isReserved(u.id) || hasOrder(u.id) || isHandsOff(u.id) || state.isEmbarked(u.id)) continue;
      hasIdle = true;
      final d = u.position.manhattanDistance(site);
      if (d < bestD || (d == bestD && best != null && u.id.compareTo(best.id) < 0)) {
        if (d > 0 && PathFinder.path(state, u, site) == null) continue;
        best = u;
        bestD = d;
      }
    }
    return (best, hasIdle);
  }

  void _replace(String cityId, BuildJob job) {
    final list = _plans[cityId];
    if (list == null) return;
    final i = list.indexWhere((j) => j.id == job.id);
    if (i >= 0) list[i] = job;
  }

  void _changed() {
    _publish();
    notifyListeners();
  }

  /// Publishes the planned buildings that have a place as ghosts.
  void _publish() {
    final state = read();
    final me = state.currentPlayerId;
    final ghosts = <PlacementGhost>[];
    for (final e in _plans.entries) {
      for (final j in e.value) {
        final site = j.site;
        if (site == null) continue;
        if (state.buildings.any((b) => b.position == site && b.ownerID == me && b.type == j.type)) continue;
        ghosts.add(PlacementGhost(j.type, site, ok: true));
      }
    }
    if (!listEquals(ghosts, plannedGhosts.value)) plannedGhosts.value = ghosts;
  }
}
