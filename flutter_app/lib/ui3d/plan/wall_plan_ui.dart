import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart' show TileRect;
import '../hud/hud_style.dart';
import '../hud/wall_plan_3d.dart';
import '../widgets/game_map_3d.dart' show MapTileInput;
import '../../l10n/app_texts.dart';
import 'wall_plan.dart';
import 'wall_plan_draft.dart';
import 'wall_plan_runner.dart';

/// What a game screen needs for wall plans: the plan being laid out (if
/// any), what the map shows of plans, how map taps reach the plan, and the
/// panels. The screen owns one of these for as long as it lives.
class WallPlanUi extends ChangeNotifier {
  WallPlanDraft? _draft;

  /// What the map draws: the plan being laid out, else the selected
  /// architect's running plan.
  final ValueNotifier<WallPlanView?> view = ValueNotifier(null);

  /// The tiles the map should bring into view: a new ring, or the plan
  /// being changed.
  final ValueNotifier<TileRect?> frame = ValueNotifier(null);
  (Position, int)? _framed;

  /// Whether the plan being changed was paused before.
  bool _wasPaused = false;

  WallPlanDraft? get draft => _draft;
  bool get planning => _draft != null;

  /// Starts laying out a plan for [unitId]; [tiles] start it with those
  /// tiles (changing a running plan).
  void open(String unitId, GameState state, {List<Position>? tiles, BuildingType type = BuildingType.wall}) {
    _draft?.removeListener(_onDraft);
    final d = WallPlanDraft(unitId: unitId, state: state, type: type);
    if (tiles != null && tiles.isNotEmpty) {
      d.mode = PlanMode.tap;
      d.picked.addAll(tiles);
      d.changing = true;
    }
    d.addListener(_onDraft);
    _draft = d;
    view.value = d.view;
    _framed = null;
    _frame(d, always: true);
    notifyListeners();
  }

  /// Frames a ring when it is new or moves; other plans only when opened.
  void _frame(WallPlanDraft d, {bool always = false}) {
    final c = d.center;
    if (d.mode == PlanMode.ring && c != null) {
      final key = (c, d.radius);
      if (key == _framed) return;
      _framed = key;
      final t = d.tiles;
      if (t.isEmpty) return;
      final xs = t.map((p) => p.x), ys = t.map((p) => p.y);
      frame.value = TileRect(xs.reduce(math.min), ys.reduce(math.min), xs.reduce(math.max), ys.reduce(math.max));
    } else if (always && d.tiles.isNotEmpty) {
      final xs = d.tiles.map((p) => p.x), ys = d.tiles.map((p) => p.y);
      frame.value = TileRect(xs.reduce(math.min), ys.reduce(math.min), xs.reduce(math.max), ys.reduce(math.max));
    }
  }

  /// Leaves the plan being laid out; a plan being changed goes on as it was.
  void cancel(WallPlanRunner runner) {
    final d = _draft;
    if (d == null) return;
    if (d.changing && !_wasPaused) runner.setPaused(d.unitId, false);
    close();
  }

  void close() {
    final d = _draft;
    if (d == null) return;
    d.removeListener(_onDraft);
    d.dispose();
    _draft = null;
    view.value = null;
    notifyListeners();
  }

  void _onDraft() {
    final d = _draft;
    view.value = d?.view;
    if (d != null) _frame(d);
    // The mode decides whether one finger draws or moves the map.
    notifyListeners();
  }

  /// Brings the plans up to date with [state] and the selected unit; called
  /// while the screen builds, so it never notifies its own listeners.
  void sync(GameState state, String? selectedUnitId, WallPlanRunner runner) {
    final d = _draft;
    if (d != null) {
      final unit = GameState.unitById(state.units, d.unitId);
      if (unit == null || selectedUnitId != d.unitId || unit.ownerID != state.currentPlayerId) {
        d.removeListener(_onDraft);
        _draft = null;
      } else {
        d.updateState(state);
        view.value = d.view;
        return;
      }
    }
    final plan = selectedUnitId == null ? null : runner.planOf(selectedUnitId);
    if (plan == null) {
      view.value = null;
      return;
    }
    final unit = GameState.unitById(state.units, plan.unitId);
    final player = unit?.ownerID ?? state.currentPlayerId;
    final left = WallPlanner.remaining(state, player, plan);
    view.value = WallPlanView.of(WallPlanner.classify(state, player, plan.tiles, type: plan.type),
        next: left.isEmpty ? null : left.first);
  }

  /// Map taps and drags while a plan is laid out (null otherwise).
  MapTileInput? get input {
    final d = _draft;
    if (d == null) return null;
    final line = d.mode == PlanMode.line;
    return MapTileInput(
      onTap: d.tapTile,
      onDragStart: line ? d.dragStart : null,
      onDragUpdate: line ? d.dragUpdate : null,
      onDragEnd: line ? d.dragEnd : null,
    );
  }

  /// The panel in place of the action panel while a plan is laid out.
  Widget? sheet(WallPlanRunner runner, {required void Function(String text) onMessage}) {
    final d = _draft;
    if (d == null) return null;
    return WallPlanSheet(
      key: ValueKey('wallPlanSheet-${d.unitId}'),
      draft: d,
      onCancel: () => cancel(runner),
      onStart: (plan) {
        final ok = runner.start(plan);
        close();
        onMessage(!ok
            ? tr('wallPlanMessages:couldNotStart')
            : d.isDam
                ? (d.changing
                    ? tr('wallPlanMessages:damChanged', args: {'total': plan.total})
                    : tr('wallPlanMessages:damStarted'))
                : (d.changing
                    ? tr('wallPlanMessages:wallChanged', args: {'total': plan.total})
                    : tr('wallPlanMessages:wallStarted')));
      },
    );
  }

  /// The card under an architect's header (null for other units).
  Widget? cardFor(GameState state, Unit? unit, WallPlanRunner runner) {
    if (unit == null || !WallPlanCard.offeredFor(state, unit)) return null;
    return WallPlanCard(
      key: ValueKey('wallPlanCard-${unit.id}'),
      gameState: state,
      unit: unit,
      plan: runner.planOf(unit.id),
      hold: runner.holdOf(unit.id),
      onPlan: () => open(unit.id, state),
      onPlanDam: state.researchOf(unit.ownerID).completed.contains('hydraulics')
          ? () => open(unit.id, state, type: BuildingType.dam)
          : null,
      onEdit: () {
        final plan = runner.planOf(unit.id);
        if (plan == null) return;
        _wasPaused = plan.paused;
        runner.setPaused(unit.id, true);
        open(unit.id, state, tiles: WallPlanner.remaining(state, unit.ownerID, plan), type: plan.type);
      },
      onPause: (paused) => runner.setPaused(unit.id, paused),
      onStop: () => runner.stop(unit.id),
    );
  }

  @override
  void dispose() {
    _draft?.removeListener(_onDraft);
    _draft?.dispose();
    view.dispose();
    frame.dispose();
    super.dispose();
  }
}

/// Shows plan news as short snack bars over the 3D map.
void showWallPlanNotices(BuildContext context, List<PlanNotice> notices) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null || notices.isEmpty) return;
  final warn = notices.any((n) => n.warning);
  // Placed like every notice of the 3D map (under the top bar).
  messenger.showSnackBar(SnackBar(
    backgroundColor: warn ? const Color(0xF22A1512) : HudStyle.panelSolid,
    content: Text(notices.map((n) => n.text).join('\n'),
        style: TextStyle(color: warn ? HudStyle.bad : HudStyle.text, fontWeight: FontWeight.w600)),
    duration: const Duration(seconds: 3),
  ));
}
