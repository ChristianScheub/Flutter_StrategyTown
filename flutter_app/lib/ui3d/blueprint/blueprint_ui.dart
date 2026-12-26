import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/blueprint/blueprint.dart';
import '../../services/blueprint/blueprint_rules.dart';
import '../../services/blueprint/blueprint_runner.dart';
import '../camera/iso_camera.dart' show TileRect;
import '../hud/hud_style.dart';
import '../plan/wall_plan.dart';
import '../plan/wall_plan_draft.dart';
import '../widgets/game_map_3d.dart' show MapTileInput;
import 'blueprint_card.dart';
import 'blueprint_dock.dart';
import 'orphan_panel.dart';
import 'step_strip.dart';

/// A building the city's build plan (the autopilot's) has a place for.
typedef CityJob = ({String cityId, int jobId, BuildingType type, Position site});

/// The city plan as the blueprint mode sees it.
class CityPlanAccess {
  /// The jobs that have a place.
  final List<CityJob> Function() jobs;

  /// Takes the job out of the city plan; the result puts it back.
  final VoidCallback Function(CityJob job) take;

  const CityPlanAccess({required this.jobs, required this.take});

  static final CityPlanAccess none = CityPlanAccess(jobs: () => const [], take: (_) => () {});
}

/// The blueprint mode of a game screen: which architect is drawn, the brush,
/// what the map shows of blueprints, how map taps reach them, and the panels.
/// The screen owns one of these for as long as it lives.
class BlueprintUi extends ChangeNotifier {
  BlueprintUi({required this.runner, CityPlanAccess? cityPlan}) : cityPlan = cityPlan ?? CityPlanAccess.none;

  final BlueprintRunner Function() runner;
  final CityPlanAccess cityPlan;

  /// What the map draws of blueprints.
  final ValueNotifier<WallPlanView?> view = ValueNotifier(null);

  /// The tiles the map should bring into view (a new ring).
  final ValueNotifier<TileRect?> frame = ValueNotifier(null);
  (Position, int)? _framed;

  /// Says something to the player (set by the screen).
  void Function(String text)? onMessage;

  /// Selects another architect on the screen (set by the screen).
  void Function(String unitId)? onSwitch;

  String? _unitId;
  GameState? _state;

  /// The brush: what a tap puts on the map (null: a tap picks a step).
  BuildingType? brush;

  /// The row being drawn with the wall or dam brush.
  WallPlanDraft? draft;

  /// The row step whose tiles [draft] replaces.
  int? _redrawing;

  int? selectedStep;

  /// While the player puts things on the map only a narrow bar stands on it; the tools are behind it.
  bool slim = false;

  /// Sideways there is room for one row only: the steps instead of the brushes.
  bool stepsShown = false;

  void toggleSteps() {
    stepsShown = !stepsShown;
    notifyListeners();
  }

  void expand() {
    slim = false;
    notifyListeners();
  }

  /// The map was used to put something there: the panel gets out of the way.
  void _makeRoom() {
    if (slim) return;
    slim = true;
    notifyListeners();
  }

  /// The step that waits for a tap on its new tile.
  int? movingStep;

  CityJob? pickedCityJob;

  final List<VoidCallback> _undo = [];

  /// Something was drawn or changed since the mode was opened: Done starts building.
  bool get changed => _undo.isNotEmpty || _draftChanges;

  /// Whether putting the row being drawn away would change anything: a row
  /// only opened to be looked at does not.
  bool get _draftChanges {
    if (draft == null) return false;
    if (_redrawing == null) return draftTiles.isNotEmpty;
    final own = steps.where((s) => s.id == _redrawing).firstOrNull;
    return own == null || !listEquals(draftTiles, BlueprintRules.open(_state!, _me, own));
  }

  /// Whether the blueprint was paused when the mode was opened ([abort] puts that back).
  bool _pausedAtOpen = false;

  /// The row tool is put away: what was drawn is a step, and the brushes are back.
  void keepRow() {
    if (draft == null) return;
    draft!.dragEnd();
    commitDraft();
    brush = null;
    slim = false;
    _refresh();
    notifyListeners();
  }

  /// Ends the mode and forgets what was being drawn: another game has entered.
  void discard() {
    _dropDraft();
    _forget();
    openOrphan = null;
    view.value = null;
    _state = null;
    notifyListeners();
  }

  /// Leaves the mode's choices.
  void _forget() {
    _unitId = null;
    slim = false;
    stepsShown = false;
    brush = null;
    selectedStep = null;
    movingStep = null;
    pickedCityJob = null;
    _redrawing = null;
    _undo.clear();
  }

  /// An orphaned blueprint looked at.
  OrphanBlueprint? openOrphan;

  String? get unitId => _unitId;
  bool get planning => _unitId != null;
  GameState get state => _state!;
  Unit? get unit => _unitId == null || _state == null ? null : GameState.unitById(_state!.units, _unitId!);
  String get _me => unit?.ownerID ?? _state!.currentPlayerId;
  List<BuildStep> get steps => runner().stepsOf(_unitId!);
  bool get canUndo => movingStep != null || (draft?.canUndo ?? false) || draft?.mode == PlanMode.ring || _undo.isNotEmpty;

  // ---- the mode -------------------------------------------------------------

  /// Starts drawing the blueprint of [unitId].
  void open(String unitId, GameState state) {
    if (_unitId != null) _leave(run: changed, announce: changed);
    _unitId = unitId;
    _pausedAtOpen = runner().planOf(unitId)?.paused ?? false;
    _savedWhileOpen = false;
    _state = state;
    openOrphan = null;
    runner().editing = unitId;
    _framed = null;
    _refresh();
    notifyListeners();
  }

  /// Something was saved while the mode was open ([abort] then has it saved again).
  bool _savedWhileOpen = false;

  /// Called when what was saved last no longer holds (set by the screen).
  VoidCallback? onStaleSave;

  /// The game is about to be saved: the row being drawn goes into it.
  void beforeSave() {
    if (_unitId != null) _savedWhileOpen = true;
    keepRow();
  }

  /// Ends the mode; what was drawn goes to the architect, who begins at once.
  /// [byButton]: "Start building" itself was pressed; every other way says that building starts.
  void done({bool byButton = false}) {
    if (_unitId == null) return;
    // "Close" (nothing changed) starts nothing.
    _leave(run: changed, announce: changed && !byButton);
    _refresh();
    notifyListeners();
  }

  /// Ends the mode and takes back everything done since it was opened, taken
  /// over jobs of the city plan included. Nothing starts.
  void abort() {
    final id = _unitId;
    if (id == null) return;
    _dropDraft();
    while (_undo.isNotEmpty) {
      _undo.removeLast()();
    }
    final r = runner();
    if (_pausedAtOpen) r.setPaused(id, true);
    _forget();
    if (r.editing == id) r.editing = null;
    _refresh();
    notifyListeners();
    if (_savedWhileOpen) onStaleSave?.call();
  }

  void _leave({required bool run, bool announce = false}) {
    final id = _unitId;
    if (id == null) return;
    commitDraft();
    _forget();
    final r = runner();
    if (r.editing == id) r.editing = null;
    if (run) {
      r.take(id);
      r.runNow(id, announce: announce);
    }
    // Everything taken back by "Undo": a save from in between no longer holds either.
    if (!run && _savedWhileOpen) onStaleSave?.call();
  }

  /// The next architect of the player to draw for (null: only one).
  Unit? get otherArchitect {
    final u = unit;
    if (u == null) return null;
    final all = [
      for (final a in _state!.units)
        if (a.ownerID == u.ownerID && a.type == UnitType.architect) a
    ]..sort((a, b) => runner().numberOf(a).compareTo(runner().numberOf(b)));
    if (all.length < 2) return null;
    return all[(all.indexWhere((a) => a.id == u.id) + 1) % all.length];
  }

  // ---- brushes and steps ----------------------------------------------------

  void chooseBrush(BuildingType? type) {
    commitDraft();
    brush = type == brush ? null : type;
    selectedStep = null;
    movingStep = null;
    pickedCityJob = null;
    if (brush != null && BuildStep.isRowType(brush!)) _newDraft(brush!);
    // A building has nothing to set: the map is free at once. A row's tools stay until the map is used.
    slim = brush != null && !BuildStep.isRowType(brush!);
    _refresh();
    notifyListeners();
  }

  void _newDraft(BuildingType type, {List<Position>? tiles}) {
    _dropDraft();
    final d = WallPlanDraft(unitId: _unitId!, state: _state!, type: type);
    // A ring is never there just by taking the brush: it is chosen.
    if (d.mode == PlanMode.ring) d.mode = PlanMode.tap;
    if (tiles != null) {
      d.mode = PlanMode.tap;
      d.picked.addAll(tiles);
      d.changing = true;
    }
    d.addListener(_onDraft);
    draft = d;
    _framed = null;
    _frame(d);
  }

  void _dropDraft() {
    draft?.removeListener(_onDraft);
    draft?.dispose();
    draft = null;
  }

  void _onDraft() {
    final d = draft;
    if (d != null) _frame(d);
    _refresh();
    notifyListeners();
  }

  void _frame(WallPlanDraft d) {
    final c = d.center;
    if (d.mode != PlanMode.ring || c == null) return;
    final key = (c, d.radius);
    if (key == _framed) return;
    _framed = key;
    final t = d.tiles;
    if (t.isEmpty) return;
    final xs = t.map((p) => p.x), ys = t.map((p) => p.y);
    frame.value = TileRect(xs.reduce(math.min), ys.reduce(math.min), xs.reduce(math.max), ys.reduce(math.max));
  }

  /// The tiles the drawn row would take (walls still to build, not taken by another step).
  List<Position> get draftTiles {
    final d = draft;
    if (d == null) return const [];
    final taken = {
      for (final (_, t) in runner().reservedSites(_me)) t,
    };
    final own = _redrawing == null ? null : steps.where((s) => s.id == _redrawing).firstOrNull;
    if (own != null) taken.removeAll(own.tiles);
    final old = {...?own?.tiles};
    // What can be built, and what the redrawn step waited for already (a tile taken for now stays).
    return [
      for (final t in d.classified)
        if ((t.spot == PlanSpot.wall || (t.spot == PlanSpot.blocked && old.contains(t.at))) && !taken.contains(t.at)) t.at
    ];
  }

  /// Puts the drawn row into the blueprint.
  void commitDraft() {
    final d = draft;
    if (d == null || _unitId == null) return;
    if (!_draftChanges) {
      _redrawing = null;
      _dropDraft();
      return;
    }
    final tiles = draftTiles;
    final redrawing = _redrawing;
    _redrawing = null;
    if (redrawing != null || tiles.isNotEmpty) _keep(steps);
    _putRow(runner(), _unitId!, d.type, tiles, redrawing);
    _dropDraft();
  }

  /// A drawn row as a step: in place of the step it redraws, else at the end.
  static void _putRow(BlueprintRunner r, String unitId, BuildingType type, List<Position> tiles, int? redrawing) {
    if (redrawing != null) {
      r.setSteps(unitId, [
        for (final s in r.stepsOf(unitId))
          if (s.id != redrawing) s else if (tiles.isNotEmpty) s.withTiles(tiles)
      ]);
    } else if (tiles.isNotEmpty) {
      r.add(unitId, type, tiles);
    }
  }

  void _keep(List<BuildStep> before) {
    final id = _unitId!;
    _undo.add(() => runner().setSteps(id, before));
  }

  void undo() {
    // Waiting for a step's new tile, Undo only calls the move off.
    if (movingStep != null) {
      movingStep = null;
      slim = false;
      _refresh();
      notifyListeners();
      return;
    }
    final d = draft;
    if (d != null && d.canUndo) {
      d.undo();
      return;
    }
    // A ring without gates is taken back as a whole.
    if (d != null && d.mode == PlanMode.ring) {
      d.setMode(PlanMode.tap);
      return;
    }
    if (_undo.isEmpty) return;
    _undo.removeLast()();
    selectedStep = null;
    movingStep = null;
    _refresh();
    notifyListeners();
  }

  void select(int? stepId) {
    slim = false;
    commitDraft();
    brush = null;
    pickedCityJob = null;
    movingStep = null;
    selectedStep = stepId;
    _refresh();
    notifyListeners();
  }

  /// Moves the step [id] by [by] places (-1 earlier, +1 later).
  void moveStep(int id, int by) {
    final before = steps;
    final list = [...before];
    final i = list.indexWhere((s) => s.id == id);
    final to = i + by;
    if (i < 0 || to < 0 || to >= list.length) return;
    list.insert(to, list.removeAt(i));
    _keep(before);
    runner().setSteps(_unitId!, list);
    _refresh();
    notifyListeners();
  }

  void removeStep(int id) {
    final before = steps;
    _keep(before);
    runner().setSteps(_unitId!, [for (final s in before) if (s.id != id) s]);
    selectedStep = null;
    movingStep = null;
    _refresh();
    notifyListeners();
  }

  /// A row is drawn anew from its tiles; a building waits for a tap on its new tile.
  void change(BuildStep step) {
    if (step.isRow) {
      commitDraft();
      brush = step.type;
      _redrawing = step.id;
      selectedStep = null;
      _newDraft(step.type, tiles: BlueprintRules.open(_state!, _me, step));
    } else {
      movingStep = step.id;
      slim = true;
    }
    _refresh();
    notifyListeners();
  }

  /// Takes the city plan's job into this blueprint.
  void takeOver(CityJob job) {
    final before = steps;
    final putBack = cityPlan.take(job);
    runner().add(_unitId!, job.type, [job.site]);
    final id = _unitId!;
    _undo.add(() {
      runner().setSteps(id, before);
      putBack();
    });
    pickedCityJob = null;
    _refresh();
    notifyListeners();
  }

  /// The tiles the drawn architect cannot have, because another blueprint of the
  /// player has them: what is planned there and the number of the architect who
  /// has (or had) it.
  Map<Position, (int, BuildingType)> _takenByOthers(GameState s, String me, String unitId) {
    final r = runner();
    return {
      for (final o in r.orphansOf(me))
        for (final step in o.steps)
          for (final t in BlueprintRules.held(s, me, step)) t: (o.number, step.type),
      for (final plan in r.plans.values)
        if (plan.owner == me && plan.unitId != unitId)
          if (GameState.unitById(s.units, plan.unitId) case final other?)
            for (final step in plan.steps)
              for (final t in BlueprintRules.held(s, me, step)) t: (r.numberOf(other), step.type),
    };
  }

  static String _plannedBy(int n) => tr('blueprint:tilePlannedBy', args: {'n': n});

  /// Why the row being drawn cannot have [p] (null: the tap goes to the row).
  String? _rowRefusal(Position p) {
    final d = draft!;
    final other = _takenByOthers(_state!, _me, _unitId!)[p]?.$1;
    final own = steps.any((e) => e.id != _redrawing && BlueprintRules.held(_state!, _me, e).contains(p));
    if (other == null && !own) return null;
    // A tile that is in the row already can be taken out again.
    if (!d.gateTool && d.mode == PlanMode.tap && d.picked.contains(p)) return null;
    // A drawn line may have a corner there and run on; it only makes no gate.
    if (!d.gateTool && d.mode == PlanMode.line && !(!d.isDam && d.tiles.contains(p) && d.corners.length > 1)) return null;
    return other != null ? _plannedBy(other) : tr('blueprint:tilePlanned');
  }

  /// Whether a building can be planned at [p]; the text says why not.
  String? refusal(BuildingType type, Position p, {int? moving}) {
    final s = _state!;
    final name = type.nameIn(null);
    if (!s.map.isValidPosition(p)) return tr('blueprint:notThere', args: {'name': name});
    final tile = s.map.getTile(p);
    final ground = Tile.isDefence(type) ? tile.canBuildDefenceOn : tile.type != TileType.water && tile.type != TileType.mountain;
    final coast = type != BuildingType.harbour || BuildRules.touchesWater(s, p);
    if (!ground || !coast) {
      final why = BlueprintRules.reason(s, p, ground ? ActionError.needsCoast : ActionError.cannotBuildHere)!;
      return tr('blueprint:notThereWhy', args: {'name': name, 'reason': why});
    }
    if (s.getBuildingAt(p) != null) return tr('blueprint:tileTaken');
    final own = moving == null ? null : steps.where((e) => e.id == moving).firstOrNull;
    final reserved = [
      for (final r in runner().reservedSites(_me))
        if (own == null || !own.tiles.contains(r.$2)) r
    ];
    if (reserved.any((r) => r.$2 == p)) {
      final other = _takenByOthers(s, _me, _unitId!)[p]?.$1;
      return other != null ? _plannedBy(other) : tr('blueprint:tilePlanned');
    }
    final max = BuildRules.maxPerPlayer[type];
    if (max != null && s.buildings.where((b) => b.ownerID == _me && b.type == type).length + reserved.where((r) => r.$1 == type).length >= max) {
      return tr('blueprint:limit', args: {'name': name});
    }
    return null;
  }

  /// A tap on the map in the mode.
  void tapTile(Position p) {
    final s = _state;
    if (s == null || _unitId == null) return;
    final moving = movingStep;
    if (moving != null) {
      final step = steps.where((e) => e.id == moving).firstOrNull;
      if (step == null) return;
      final no = refusal(step.type, p, moving: moving);
      if (no != null) {
        onMessage?.call(no);
        return;
      }
      final before = steps;
      _keep(before);
      runner().setSteps(_unitId!, [for (final e in before) e.id == moving ? e.withTiles([p]) : e]);
      movingStep = null;
      slim = false;
      _refresh();
      notifyListeners();
      return;
    }
    if (draft != null) {
      final no = _rowRefusal(p);
      if (no != null) {
        onMessage?.call(no);
        return;
      }
      draft!.tapTile(p);
      _makeRoom();
      return;
    }
    final at = steps.where((e) => BlueprintRules.open(s, _me, e).contains(p)).firstOrNull;
    final job = cityPlan.jobs().where((j) => j.site == p).firstOrNull;
    final type = brush;
    final other = _takenByOthers(s, _me, _unitId!)[p]?.$1;
    if (at != null) {
      select(at.id);
    } else if (other != null) {
      onMessage?.call(_plannedBy(other));
    } else if (job != null) {
      slim = false;
      pickedCityJob = job;
      brush = null;
      selectedStep = null;
      _refresh();
      notifyListeners();
    } else if (type != null) {
      final no = refusal(type, p);
      if (no != null) {
        onMessage?.call(no);
        return;
      }
      _keep(steps);
      slim = true;
      final step = runner().add(_unitId!, type, [p]);
      final problem = BlueprintRules.problemOf(s, _me, unit!, step);
      if (problem == StepProblem.blocked) {
        final why = BlueprintRules.reason(s, p, BlueprintRules.buildError(s, _me, unit!, step), type: type);
        onMessage?.call(why == null
            ? tr('blueprint:notYetThere', args: {'name': type.nameIn(null)})
            : tr('blueprint:notYetThereWhy', args: {'name': type.nameIn(null), 'reason': why}));
      }
      _refresh();
      notifyListeners();
    } else {
      selectedStep = null;
      pickedCityJob = null;
      _refresh();
      notifyListeners();
    }
  }

  // ---- the screen -----------------------------------------------------------

  /// Map taps and drags in the mode (null otherwise).
  MapTileInput? get input {
    if (_unitId == null) return null;
    final d = draft;
    final line = d?.mode == PlanMode.line;
    return MapTileInput(
      onTap: tapTile,
      // Asked for anew each time: the row may have been put away in mid-stroke (a save).
      onDragStart: line
          ? (p) {
              draft?.dragStart(p);
              _makeRoom();
            }
          : null,
      onDragUpdate: line ? (p) => draft?.dragUpdate(p) : null,
      onDragEnd: line ? () => draft?.dragEnd() : null,
    );
  }

  /// Brings the mode and the map up to date with [state] and the selected
  /// unit; called while the screen builds, so it never notifies.
  void sync(GameState state, String? selectedUnitId) {
    _state = state;
    if (_unitId != null) {
      final u = GameState.unitById(state.units, _unitId!);
      if (u == null || selectedUnitId != _unitId || u.ownerID != state.currentPlayerId) {
        final run = changed && u != null && u.ownerID == state.currentPlayerId;
        final id = _unitId!;
        final r = runner();
        if (r.editing == id) r.editing = null;
        // What was drawn is kept, as Done would; the runner may not be changed while the screen builds.
        final d = draft;
        final tiles = d == null || u == null || !_draftChanges ? null : draftTiles;
        final type = d?.type;
        final redrawing = _redrawing;
        _dropDraft();
        _forget();
        final generation = r.generation;
        Future.microtask(() {
          if (r.generation != generation) return;
          if (tiles != null) _putRow(r, id, type!, tiles, redrawing);
          if (run) {
            r.take(id);
            r.runNow(id, announce: true);
          }
        });
      } else {
        draft?.updateState(state);
      }
    }
    final orphan = openOrphan;
    if (orphan != null && (selectedUnitId != null || !runner().orphansOf(state.currentPlayerId).contains(orphan))) {
      openOrphan = null;
    }
    _refresh(selectedUnitId);
  }

  void _refresh([String? selectedUnitId]) {
    final s = _state;
    if (s == null) return;
    view.value = _viewOf(s, _unitId ?? selectedUnitId);
  }

  WallPlanView? _viewOf(GameState s, String? unitId) {
    final r = runner();
    final u = unitId == null ? null : GameState.unitById(s.units, unitId);
    final me = s.currentPlayerId;
    final mine = u != null && u.ownerID == me && u.type == UnitType.architect ? u : null;
    final orphans = r.orphansOf(me);
    if (mine == null && orphans.isEmpty) return null;
    final tiles = <PlanTile>[];
    final labels = <Position, String>{};
    final buildings = <(BuildingType, Position)>[];
    final grey = <(BuildingType, Position)>[];
    Position? next;
    final others = <Position, String>{};
    if (mine != null) {
      if (_unitId != null) {
        for (final e in _takenByOthers(s, me, mine.id).entries) {
          others[e.key] = tr('blueprint:tag', args: {'n': e.value.$1});
          // Faint like a job of the city plan; the tag is what tells them apart. (Orphans are added below.)
          if (!r.orphansOf(me).any((o) => o.number == e.value.$1)) grey.add((e.value.$2, e.key));
        }
      }
      final list = r.stepsOf(mine.id);
      final current = BlueprintRules.current(s, me, mine, list, noWay: r.noWayOf(mine.id));
      for (var i = 0; i < list.length; i++) {
        final step = list[i];
        if (step.id == _redrawing) continue;
        final open = BlueprintRules.open(s, me, step);
        final blocked = BlueprintRules.problemOf(s, me, mine, step) == StepProblem.blocked;
        for (final t in open) {
          labels[t] = '${i + 1}';
          if (step.isRow) {
            tiles.add(PlanTile(t, WallPlanner.spotOf(s, me, t, type: step.type)));
          } else {
            buildings.add((step.type, t));
            if (blocked) tiles.add(PlanTile(t, PlanSpot.blocked));
          }
          if (step.id == (selectedStep ?? current?.id)) next ??= t;
        }
      }
      final d = draft;
      if (d != null) {
        final n = '${list.where((e) => e.id != _redrawing).length + 1}';
        for (final t in d.classified) {
          // A tile of another blueprint, or of an own step, stays as it is: the row does not get it.
          if (others.containsKey(t.at) || labels.containsKey(t.at)) continue;
          tiles.removeWhere((e) => e.at == t.at);
          tiles.add(t);
          if (t.spot == PlanSpot.wall) labels[t.at] = n;
        }
      }
      if (_unitId != null) {
        for (final j in cityPlan.jobs()) {
          if (!labels.containsKey(j.site) && !others.containsKey(j.site)) grey.add((j.type, j.site));
        }
      }
    }
    for (final o in orphans) {
      for (final step in o.steps) {
        for (final t in BlueprintRules.open(s, me, step)) {
          grey.add((step.type, t));
        }
      }
    }
    final tags = <Position, String>{
      for (final a in s.units)
        if (a.ownerID == me && a.type == UnitType.architect)
          a.position: tr('blueprint:tag', args: {'n': r.numberOf(a)}),
    };
    return WallPlanView(
        tiles: tiles,
        order: const {},
        labels: labels,
        buildings: buildings,
        cityJobs: grey,
        others: others,
        tags: tags,
        next: next,
        draft: _unitId != null);
  }

  /// The orphaned blueprint with an open tile at [p].
  OrphanBlueprint? orphanAt(GameState s, Position p) => runner()
      .orphansOf(s.currentPlayerId)
      .where((o) => o.steps.any((step) => BlueprintRules.open(s, o.owner, step).contains(p)))
      .firstOrNull;

  void showOrphan(OrphanBlueprint? o) {
    openOrphan = o;
    notifyListeners();
  }

  /// The panel in place of the action panel while a blueprint is drawn.
  Widget? dock() => _unitId == null || unit == null ? null : BlueprintDock(key: ValueKey('blueprintDock-$_unitId'), ui: this);

  /// The orphaned blueprint looked at, or the card that says one needs the player.
  Widget? orphanPanel(GameState s, {required bool nothingSelected}) {
    if (!nothingSelected) return null;
    final open = openOrphan;
    if (open != null) return OrphanPanel(ui: this, state: s, orphan: open);
    final waiting = runner().orphansOf(s.currentPlayerId).where((o) => !o.forNext).firstOrNull;
    return waiting == null ? null : OrphanCard(orphan: waiting, onTap: () => showOrphan(waiting));
  }

  /// The blueprint being carried out, or the button that starts one. [row]: a phone held sideways; [strip]: with the steps.
  Widget? cardFor(GameState s, Unit? unit,
      {required bool stopped, required VoidCallback onResumeAll, bool row = false, bool strip = true}) {
    if (unit == null || !BlueprintCard.offeredFor(s, unit)) return null;
    if (!runner().has(unit.id)) {
      return BlueprintButton(key: ValueKey('blueprintButton-${unit.id}'), onPressed: () => open(unit.id, s));
    }
    return BlueprintCard(
        key: ValueKey('blueprintCard-${unit.id}'),
        state: s,
        unit: unit,
        runner: runner(),
        stopped: stopped,
        onResumeAll: onResumeAll,
        row: row,
        strip: strip,
        onEdit: ([int? step]) => _edit(unit.id, s, step));
  }

  /// The steps of [unit]'s blueprint on their own; a tap opens the mode at one.
  Widget? stepsFor(GameState s, Unit unit) {
    final steps = runner().stepsOf(unit.id);
    if (steps.isEmpty) return null;
    return StepStrip(
        state: s,
        unit: unit,
        steps: steps,
        noWay: runner().noWayOf(unit.id),
        onTap: (id) => _edit(unit.id, s, id));
  }

  void _edit(String unitId, GameState s, int? step) {
    open(unitId, s);
    if (step != null) select(step);
  }

  @override
  void dispose() {
    _dropDraft();
    final id = _unitId;
    if (id != null) {
      _unitId = null;
    }
    view.dispose();
    frame.dispose();
    super.dispose();
  }
}

/// A blueprint's news as short snack bars over the map.
void showBlueprintNotices(BuildContext context, List<BlueprintNotice> notices) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null || notices.isEmpty) return;
  final warn = notices.any((n) => n.warning);
  messenger.showSnackBar(SnackBar(
    backgroundColor: warn ? const Color(0xF22A1512) : HudStyle.panelSolid,
    content: Text(notices.map((n) => n.text).join('\n'),
        style: TextStyle(color: warn ? HudStyle.bad : HudStyle.text, fontWeight: FontWeight.w600)),
    duration: const Duration(seconds: 3),
  ));
}
