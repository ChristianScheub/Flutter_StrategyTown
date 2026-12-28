import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show kSecondaryMouseButton, kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';

import 'combat_3d.dart';
import 'capital_panel.dart';
import 'combat_verdict.dart';
import 'era_chip.dart';
import 'hud_style.dart';
import 'mission_panel.dart';
import 'selection_bar.dart';
import 'hud_nav.dart';
import 'income_view.dart';
import 'low_rate_spinner.dart';
import 'stats_3d.dart';
import 'model_icon.dart';
import '../widgets/free_view.dart';
import '../../services/developer_mode.dart';
import '../../utils/amounts.dart';
import '../input/map_keys.dart';
import 'keys_window.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/player_names.dart';
import '../widgets/mini_map_3d.dart';

/// The game interface shown while the map is drawn in 3D: the map fills the
/// whole screen and everything else floats on top of it in dark, see-through
/// panels, shown only when there is something to show.
///
/// - top: menu, resources, research, turn and player in one slim bar
/// - right: the players and their points (tap for details)
/// - bottom right: end turn and quick jumps
/// - bottom: what can be done with the selection, only while something is
///   selected
///
/// Keys: Enter ends the turn, Escape clears the selection, R opens research,
/// C jumps to the first city, N steps to the next unit that has not acted
/// yet.
///
/// A banner announces every new round and every change of player.
///
/// It only shows what it is given and reports what was tapped; the game
/// screen keeps doing the work.
/// A panel for the bottom of the HUD that keeps its main buttons in view
/// and scrolls the rest itself, instead of being scrolled as a whole.
mixin ScrollsItself on Widget {}

/// A panel with rows of tools of its own: it may take a little more of the screen.
mixin TallPanel on ScrollsItself {}

class GameHud3D extends StatefulWidget {
  final GameState gameState;
  final ResolvedSelection selection;

  /// The map, drawn below everything else.
  final Widget map;

  /// What the More door of the bottom bar opens (the menu of the game screen
  /// and the things that used to be round buttons).
  final MoreMenuData? moreMenu;

  /// What can be done with the selection (the action panel of the game).
  final Widget actions;

  /// [actions] is shown although nothing is selected (a blueprint that needs the player).
  final bool pinned;

  /// The player is choosing a tile on the map: [actions] is the narrow bar that says so (shown with or without a
  /// selection), and the combat preview stays away.
  final bool picking;

  /// A card asks for a decision (an attack, a move, a march): on a phone held sideways the tools of the top right corner
  /// make room for it.
  final bool deciding;

  /// The target whose attack card is open (null inside: closed). The screen holds it, so that a tap on a target on
  /// the map opens the card; without it the HUD keeps its own.
  final ValueNotifier<Position?>? verdictAt;

  final VoidCallback onEndTurn;

  /// The computer players are playing their round: the end turn button shows
  /// that and takes no more taps.
  final bool turnBusy;
  final VoidCallback onJumpToFirstCity;

  /// Shows or hides the reach of all own towers (null: no button), and
  /// whether it is shown.
  final VoidCallback? onDefenseView;

  /// What the looks of the defence view mean (null: none), in a lower corner
  /// above the bar.
  final Widget? legend;
  final bool defenseView;
  final VoidCallback onJumpToSettler;
  final VoidCallback onResearch;
  final VoidCallback onSwitchPlayer;
  final VoidCallback onClearSelection;

  /// Esc, first step: ends a choice the player is in the middle of (false:
  /// there is none).
  final bool Function()? onCancelPick;

  /// Esc, second step: closes what is shown over the map (false: nothing).
  final bool Function()? onCloseOverlay;

  /// Back, before anything Esc does: true when it was taken care of (see [_GameHud3DState._back]).
  final bool Function()? onBack;

  /// Back with nothing left to close: the way out of the game (null: back goes to the app, which leaves the screen).
  final VoidCallback? onLeave;

  /// B, M and A.
  final VoidCallback? onFoundCity;
  final VoidCallback? onWorldMap;
  final VoidCallback? onArmy;

  /// Units on a standing order: Space passes them by.
  final bool Function(String unitId)? hasOrder;

  /// The arrow keys and + / - (see [MapKeys]).
  final void Function(Offset delta)? onPanMap;
  final void Function(double factor)? onZoomMap;

  /// Selects and shows a unit of the current player (used to step through
  /// the units that can still act). Without it the count is only shown.
  final ValueChanged<Unit>? onFocusUnit;

  /// Moves the view to a tile (for the targets of the combat preview).
  final ValueChanged<Position>? onLookAt;

  /// Attacks the target at a place with the selected unit (the Attack button of the verdict).
  final ValueChanged<Position>? onAttack;

  /// The target the verdict is about changed (null: no verdict) so the map can ring it.
  final ValueChanged<Position?>? onTarget;

  /// Opens diplomacy. Without it the top bar shows no diplomacy button.
  final VoidCallback? onDiplomacy;

  /// Opens the statistics. Without it the players panel has no button for it.
  final VoidCallback? onStats;

  /// The computer player plays the player's side: the round banner stays away (its digest tells).
  final bool calm;

  /// Only the map, without any control over it (the flight at the end of a game).
  final bool bare;

  /// A calm strip while rounds run on their own (null: none), at the top.
  final Widget? autoplay;

  /// The goals of a campaign mission (null: no mission).
  final Widget? missionPanel;

  /// A message over the map that stays until it is tapped (the enemy army flees).
  final Widget? notice;

  /// Shows what the selected unit could attack, above the actions (off while
  /// a troop is selected: its panel says what the whole troop would do).
  final bool showCombatOdds;

  /// How many things need the player (the army overview). When given, the
  /// badge on the end turn button shows this instead of the units that have
  /// not moved, and a tap on it calls [onNeeds]; N calls [onNextNeed].
  final int? needs;
  final VoidCallback? onNeeds;
  final VoidCallback? onNextNeed;

  /// Shown under the top bar (e.g. the thing that needs the player).
  final Widget? banner;

  /// The round report: how many entries it has this round (shown on the More door).
  final int? reportCount;

  /// [report] is the open round report; else it is its folded chip, which stands under the top right tools.
  final bool reportOpen;

  /// Opens the mastery tab / the choice of the era gift from the comparison.
  final VoidCallback? onMastery;
  final VoidCallback? onGift;

  /// The chip that shows the control mode (Manual, Selective, Full); null: none.
  final Widget? modeChip;

  /// The first-time hint under the era chip (null: none).
  final Widget? coach;

  /// The short banner of a new era, under the top bar (null: none).
  final Widget? eraBanner;

  /// The round report (B3): right under the players list on a wide screen,
  /// under the resource bar on a phone (null: none).
  final Widget? report;

  /// Where the panel at the bottom and the turn buttons cover the map
  /// (global pixels), written after every layout. The map uses it to keep the
  /// tiles one can tap clear of them.
  final ValueNotifier<List<Rect>>? cover;

  /// Asked by the map where everything of the HUD that stands on it is (top bar, chips, banners, hints, panels).
  final BlockedAreas? blocked;

  const GameHud3D({
    super.key,
    required this.gameState,
    required this.selection,
    required this.map,
    this.moreMenu,
    required this.actions,
    this.pinned = false,
    this.picking = false,
    this.deciding = false,
    this.verdictAt,
    required this.onEndTurn,
    this.turnBusy = false,
    this.modeChip,
    required this.onJumpToFirstCity,
    this.onDefenseView,
    this.legend,
    this.defenseView = false,
    required this.onJumpToSettler,
    required this.onResearch,
    required this.onSwitchPlayer,
    required this.onClearSelection,
    this.onCancelPick,
    this.onCloseOverlay,
    this.onBack,
    this.onLeave,
    this.onFoundCity,
    this.onWorldMap,
    this.onArmy,
    this.hasOrder,
    this.onPanMap,
    this.onZoomMap,
    this.onFocusUnit,
    this.onLookAt,
    this.onAttack,
    this.onTarget,
    this.onDiplomacy,
    this.onStats,
    this.missionPanel,
    this.notice,
    this.calm = false,
    this.bare = false,
    this.autoplay,
    this.showCombatOdds = true,
    this.needs,
    this.onNeeds,
    this.onNextNeed,
    this.banner,
    this.report,
    this.eraBanner,
    this.reportCount,
    this.reportOpen = false,
    this.coach,
    this.onMastery,
    this.onGift,
    this.cover,
    this.blocked,
  });

  /// The room for the name in the chip that says whose turn it is.
  static const double _nameWidth = 140;

  /// How much further down than usual everything under the top bar starts: a long name in the chip that says whose turn
  /// it is takes two lines, which at large text are taller than the room the bar has.
  static double topDrop(BuildContext context, GameState state) {
    // A phone held upright shows the chip without the name, if at all.
    if (MediaQuery.sizeOf(context).width < _GameHud3DState._compactWidth) return 0;
    final name = TextPainter(
      text: TextSpan(text: playerNameIn(state, state.currentPlayerId), style: Theme.of(context).textTheme.bodyMedium),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: _nameWidth);
    // The chip with its border, from 4 below the top; what stands under the bar starts at 64.
    final drop = math.max(0.0, name.height + 2 - 56);
    name.dispose();
    return drop;
  }

  /// How far the map keeps its own controls (mini map, zoom) away from the
  /// edges so the panels of the HUD do not cover them.
  static EdgeInsets mapInsetsFor(BuildContext context, GameState state) {
    final top = 60 + topDrop(context, state);
    // (a phone held sideways has its notch at the left or the right edge)
    final safe = MediaQuery.paddingOf(context);
    return HudBar.useRail(context)
        ? EdgeInsets.only(left: HudBar.railWidth + safe.left, right: safe.right, top: top, bottom: 12 + safe.bottom)
        : EdgeInsets.only(left: safe.left, right: safe.right, top: top, bottom: HudBar.height + 12 + safe.bottom);
  }

  @override
  State<GameHud3D> createState() => _GameHud3DState();
}

class _GameHud3DState extends State<GameHud3D> {
  /// The comparison of eras under the era chip is open.
  bool _compareOpen = false;

  ValueNotifier<Position?>? _ownVerdictAt;

  ValueNotifier<Position?> get _verdictAt => widget.verdictAt ?? (_ownVerdictAt ??= ValueNotifier(null));

  void _verdictChanged() {
    if (mounted) setState(() {});
  }

  void _closeVerdict() => _verdictAt.value = null;

  /// The attack just given from the card: who attacked, what and where, and the target's health then.
  ({String unitId, Position at, String targetId, String name, num health})? _ordered;

  /// What it did, said over the bar until something else happens.
  ({String unitId, String text})? _outcome;

  void _attack(Unit attacker, Position at, String name) {
    // (a nuclear launch asks first and says itself what happened)
    if (!attacker.spec.nuclearBlast) {
      final unit = CombatRules.targetAt(_state, attacker, at);
      final building = unit == null ? CombatRules.hostileBuildingAt(_state, attacker.ownerID, at) : null;
      final targetId = unit?.id ?? building?.id;
      if (targetId != null) {
        _ordered = (
          unitId: attacker.id,
          at: at,
          targetId: targetId,
          name: name,
          health: unit?.currentHealth ?? building!.currentHealth
        );
      }
    }
    widget.onAttack?.call(at);
  }

  /// The line of [_ordered], once the game has changed.
  void _tellOutcome() {
    final ordered = _ordered;
    if (ordered == null) return;
    _ordered = null;
    final unit = GameState.unitById(_state.units, ordered.unitId);
    final target = GameState.unitById(_state.units, ordered.targetId);
    final building = _state.buildings.where((b) => b.id == ordered.targetId).firstOrNull;
    final captured = building != null && building.ownerID == _state.currentPlayerId;
    final health = target?.currentHealth ?? building?.currentHealth;
    // Nothing happened to the target: the attack was refused.
    if (unit == null || (!captured && health == ordered.health)) return;
    final max = target?.maxHealth ?? building?.maxHealth ?? 0;
    final text = [
      captured
          ? context.t('combatVerdict:outcomeCaptured', args: {'name': ordered.name})
          : health != null && health > 0
              ? context.t('combatVerdict:outcomeLeft',
                  args: {'name': ordered.name, 'health': shortAmount(health), 'max': shortAmount(max)})
              : context.t('combatVerdict:outcomeGone', args: {'name': ordered.name}),
      if (!unit.canAct) context.t(unit.halfPoint ? 'actionCards:halfActionLeft' : 'combatVerdict:noActions'),
    ].join(' ');
    _outcome = (unitId: unit.id, text: text);
  }

  /// Narrower than this: the phone layout.
  static const double _compactWidth = 720;

  /// The turn buttons and the bottom panel move between the phone layout
  /// (stacked) and the side-by-side one: these keys carry their state
  /// (the end turn pulse, the panel's details) along.
  final _turnKey = GlobalKey(debugLabel: 'turnControls');
  final _bottomKey = GlobalKey(debugLabel: 'bottom');

  /// What else stands on the map, for [GameHud3D.blocked].
  final _overKeys = {
    for (final name in ['top', 'tools', 'race', 'mission', 'report', 'banner', 'autoplay', 'era', 'coach', 'notice'])
      name: GlobalKey(debugLabel: name),
  };

  Widget _over(String name, Widget child) => KeyedSubtree(key: _overKeys[name], child: child);

  /// Which unit "next unit" showed last, to step on from there.
  String? _lastFocused;

  /// What the round banner shows; a new key restarts it.
  String? _bannerKey;

  /// The last attack, shown as a short combat scene, and the timer that takes
  /// it away again. It must not stay: the layer above the map is rebuilt
  /// when a banner comes or goes, and a scene left behind would start over.
  Clash? _clash;
  int _clashCount = 0;
  Timer? _clashTimer;

  /// The route of the map: every window over it is closed back to this one.
  Route<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    // The right button cancels on the map: the browser's own menu must not come up over it.
    if (kIsWeb) BrowserContextMenu.disableContextMenu();
    _verdictAt.addListener(_verdictChanged);
    HudNavHost.instance.attach(this, bar: (context, active) => _bar(active: active, copy: true), closePages: _closePages);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  /// Closes the windows over the map (they keep the bar, a door closes them first).
  void _closePages() {
    final route = _route;
    if (route == null || !route.isActive || !mounted) return;
    Navigator.of(context).popUntil((r) => identical(r, route));
  }

  @override
  void dispose() {
    HudBar.topDrop = 0;
    HudNavHost.instance.detach(this);
    _verdictAt.removeListener(_verdictChanged);
    _ownVerdictAt?.dispose();
    if (kIsWeb) BrowserContextMenu.enableContextMenu();
    _clashTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(GameHud3D old) {
    super.didUpdateWidget(old);
    if (old.verdictAt != widget.verdictAt) {
      (old.verdictAt ?? _ownVerdictAt)?.removeListener(_verdictChanged);
      _verdictAt.addListener(_verdictChanged);
    }
    // Another selection: the card of the one before is closed. (After the build: the screen listens too.)
    if (old.selection.selectedUnitId != widget.selection.selectedUnitId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _closeVerdict();
      });
    }
    // The windows over the map show the bar too: they refresh it (badges, the round).
    if (!identical(old.gameState, widget.gameState) ||
        old.turnBusy != widget.turnBusy ||
        old.needs != widget.needs ||
        old.reportCount != widget.reportCount) {
      HudNavHost.instance.refresh();
    }
    final before = old.gameState;
    if (_state.researchVictory && !identical(before.research, _state.research)) {
      for (final id in _state.activePlayerIds) {
        if (id == _state.currentPlayerId || !ResearchRules.runningFinal(_state, id) || ResearchRules.runningFinal(before, id)) continue;
        final name = playerNameIn(_state, id);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.t('gameHud:startedAgi', args: {'name': name}))));
        });
      }
    }
    if (before.turn != _state.turn || before.currentPlayerId != _state.currentPlayerId) {
      _lastFocused = null;
      // A new round, or a person takes over (hot seat); not every computer
      // player in between.
      if (!widget.calm && (before.turn != _state.turn || _state.isCurrentPlayerHuman)) {
        _bannerKey = '${_state.turn}/${_state.currentPlayerId}';
      }
    }
    if (!identical(before, _state) ||
        old.selection.selectedUnitId != _sel.selectedUnitId ||
        old.showCombatOdds != widget.showCombatOdds) {
      _odds = null;
    }
    if (old.selection.selectedUnitId != _sel.selectedUnitId) {
      _outcome = null;
      _ordered = null;
    }
    if (!identical(before, _state)) {
      _outcome = null;
      _tellOutcome();
      // A card whose target is gone or out of reach, or of the round or player before, is closed for good.
      final another = before.turn != _state.turn || before.currentPlayerId != _state.currentPlayerId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _verdictAt.value != null && (another || !_combatOdds.any((o) => o.at == _verdictAt.value))) {
          _closeVerdict();
        }
      });
    }
    final clash = Clash.between(before, _state, old.selection.selectedUnitId);
    if (clash != null) {
      _clash = clash;
      _clashCount++;
      _clashTimer?.cancel();
      _clashTimer = Timer(ClashBanner.duration, () {
        if (mounted) setState(() => _clash = null);
      });
    }
  }

  /// What attacking would do for the selected unit; worked out once per
  /// state and selection.
  List<CombatOdds>? _odds;

  List<CombatOdds> get _combatOdds {
    final unit = _sel.selectedUnit;
    // (every target the map marks, so that each has its card)
    return _odds ??= unit == null || !widget.showCombatOdds ? const [] : CombatPreview.of(_state, unit, limit: 40);
  }

  /// The target of the open attack card (null: no card).
  CombatOdds? get _openOdds {
    final at = _verdictAt.value;
    if (at == null || widget.picking) return null;
    return _combatOdds.where((o) => o.at == at).firstOrNull;
  }

  /// Own units that have not done anything yet this round, in a stable
  /// order (none while a computer player is at it; units carried on a ship
  /// do not count).
  List<Unit> get _idleUnits {
    if (!_state.isCurrentPlayerHuman) return const [];
    final me = _state.currentPlayerId;
    return [
      for (final u in _state.units)
        if (u.ownerID == me && u.canAct && u.actionsLeft >= u.maxActions && !_state.isEmbarked(u.id)) u
    ];
  }

  void _endTurn() {
    if (!widget.turnBusy) widget.onEndTurn();
  }

  /// One step per press: a pick first, then what is open, then the selection.
  void _escape() {
    if (widget.onCancelPick?.call() ?? false) return;
    if (!_closeShown()) widget.onClearSelection();
  }

  /// Closes what lies over the map (not a selection). False when there is nothing of the kind.
  bool _closeShown() {
    if (_openOdds != null) {
      _closeVerdict();
      return true;
    }
    if (_compareOpen) {
      setState(() => _compareOpen = false);
      return true;
    }
    return widget.onCloseOverlay?.call() ?? false;
  }

  /// Back (Android's gesture or button, the browser's back): one thing at a time, as Esc does, and with nothing left the
  /// way out of the game. [GameHud3D.onBack] comes first: it takes what Esc would carry out rather than cancel.
  void _back() {
    if ((widget.onBack?.call() ?? false) || (widget.onCancelPick?.call() ?? false) || _closeShown()) return;
    if (_hasSelection) return widget.onClearSelection();
    widget.onLeave?.call();
  }

  void _focusNextUnit() {
    final focus = widget.onFocusUnit;
    final idle = [for (final u in _idleUnits) if (!(widget.hasOrder?.call(u.id) ?? false)) u];
    if (focus == null || idle.isEmpty) return;
    final at = idle.indexWhere((u) => u.id == _lastFocused);
    final next = idle[(at + 1) % idle.length];
    _lastFocused = next.id;
    focus(next);
  }

  GameState get _state => widget.gameState;
  ResolvedSelection get _sel => widget.selection;

  bool get _hasSelection =>
      _sel.selectedUnitId != null ||
      _sel.selectedBuildingId != null ||
      _sel.selectedTilePosition != null ||
      _sel.buildingToBuild != null;

  /// Where the right mouse button went down on the HUD or the map.
  Offset? _rightDown;

  /// A right click (not a drag) does what Esc does.
  void _onPointerUp(PointerUpEvent e) {
    final down = _rightDown;
    _rightDown = null;
    if (down != null && (e.position - down).distance <= kTouchSlop) _escape();
  }

  List<Rect> _blockedRects() => mounted
      ? [
          for (final key in [..._overKeys.values, _bottomKey, _turnKey]) ...paintedRects(key.currentContext?.findRenderObject()),
        ]
      : const [];

  /// Tells [GameHud3D.cover] where the bottom panel and the turn buttons are.
  void _reportCover() {
    final cover = widget.cover;
    if (cover == null || !mounted) return;
    final rects = <Rect>[
      for (final key in [_bottomKey, _turnKey])
        if (key.currentContext?.findRenderObject() case final RenderBox box
            when box.attached && box.hasSize && !box.size.isEmpty)
          box.localToGlobal(Offset.zero) & box.size,
    ];
    if (!listEquals(rects, cover.value)) cover.value = rects;
  }

  /// Where the folded report chip ends (0: none): the mission goals and the legend keep clear of it.
  double _chipBottom = 0;

  /// How high the mission goals or the capital's countdown are.
  double _spotHeight = 0;

  void _measureChip() {
    if (!mounted) return;
    final spot = _overKeys['mission']!.currentContext?.findRenderObject();
    final height = spot is RenderBox && spot.attached && spot.hasSize ? spot.size.height : 0.0;
    if (height != _spotHeight) setState(() => _spotHeight = height);
    final box = _overKeys['report']!.currentContext?.findRenderObject();
    final bottom = !widget.reportOpen && box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty
        ? box.localToGlobal(Offset(0, box.size.height)).dy
        : 0.0;
    if (bottom != _chipBottom) setState(() => _chipBottom = bottom);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureChip());
    if (widget.cover != null) WidgetsBinding.instance.addPostFrameCallback((_) => _reportCover());
    widget.blocked?.measure = _blockedRects;
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < _compactWidth;
    // On a phone held sideways the mission goals lie over the panel of the selection; elsewhere, and the capital's
    // countdown everywhere, under it.
    final goalsOnTop = !compact && size.height < 560 && widget.missionPanel is! CapitalPanel;
    final quiet = widget.deciding && size.height < 560 && size.width > size.height;
    final rail = HudBar.useRail(context);
    final drop = GameHud3D.topDrop(context, _state);
    HudBar.topDrop = drop;
    final keys = MapKeys(
      onPan: widget.onPanMap,
      onZoom: widget.onZoomMap,
      child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _endTurn,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _endTurn,
        const SingleActivator(LogicalKeyboardKey.escape): _escape,
        const SingleActivator(LogicalKeyboardKey.keyR): widget.onResearch,
        const SingleActivator(LogicalKeyboardKey.keyC): widget.onJumpToFirstCity,
        if (widget.onDefenseView != null) const SingleActivator(LogicalKeyboardKey.keyT): widget.onDefenseView!,
        const SingleActivator(LogicalKeyboardKey.keyN): widget.onNextNeed ?? _focusNextUnit,
        if (widget.onDiplomacy != null) const SingleActivator(LogicalKeyboardKey.keyD): widget.onDiplomacy!,
        if (widget.onStats != null) const SingleActivator(LogicalKeyboardKey.keyS): widget.onStats!,
        const SingleActivator(LogicalKeyboardKey.space, includeRepeats: false): _focusNextUnit,
        if (widget.onFoundCity != null)
          const SingleActivator(LogicalKeyboardKey.keyB, includeRepeats: false): widget.onFoundCity!,
        if (widget.onWorldMap != null)
          const SingleActivator(LogicalKeyboardKey.keyM, includeRepeats: false): widget.onWorldMap!,
        if (widget.onArmy != null) const SingleActivator(LogicalKeyboardKey.keyA, includeRepeats: false): widget.onArmy!,
        const CharacterActivator('?', includeRepeats: false): () => KeysWindow.show(context),
      },
      child: Focus(
        autofocus: true,
        child: Listener(
          onPointerDown: (e) => _rightDown = e.buttons == kSecondaryMouseButton ? e.position : null,
          onPointerUp: _onPointerUp,
          child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: widget.map),
            if (!widget.bare) ...[
            // A soft dark band keeps the resource row readable over bright ground.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 64 + drop + MediaQuery.paddingOf(context).top,
              child: const IgnorePointer(
                child: DecoratedBox(
                  key: ValueKey('topScrim'),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x990B1420), Color(0x000B1420)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(top: 0, left: 0, right: 0, child: _over('top', _topBar(compact))),
            if (_state.researchVictory && _state.research.values.any((r) => r.completed.contains('agi_1')))
              Positioned(top: 68 + drop + MediaQuery.paddingOf(context).top, left: 10 + MediaQuery.paddingOf(context).left,
                child: _over('race', ResearchRaceBadge(_state))),
            // Mode chip and the defence tool share one row under the top bar, centred on
            // the same line and flush with the right edge.
            Positioned(
              top: 64 + drop + MediaQuery.paddingOf(context).top,
              right: 10,
              child: Row(
                key: _overKeys['tools'],
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!quiet && widget.modeChip != null)
                    SizedBox(height: HudStyle.touch, child: Center(child: widget.modeChip!)),
                  if (!quiet && widget.modeChip != null) const SizedBox(width: 8),
                  if (!quiet && widget.onDefenseView != null) ...[
                    HudToolPill(
                      key: const ValueKey('defenseView'),
                      icon: widget.defenseView ? Icons.shield : Icons.shield_outlined,
                      label: compact ? null : context.t('gameHud:defence'),
                      tooltip: HudStyle.withKey(
                          context, widget.defenseView ? context.t('gameHud:hideTowerReach') : context.t('gameHud:showTowerReach'), 'T'),
                      on: widget.defenseView,
                      onTap: widget.onDefenseView,
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            // The folded chip, under the tools of the top right corner. Before the mission goals: where there is no
            // room under it, the opened goals lie over it.
            if (widget.report != null && !widget.reportOpen)
              Positioned(
                top: 64 + HudStyle.touch + 6 + drop + MediaQuery.paddingOf(context).top,
                right: 10 + MediaQuery.paddingOf(context).right,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: _chipWidth(size, rail: rail)),
                  child: _over('report', widget.report!),
                ),
              ),
            // (under the panel of the selection; on a phone held sideways see below)
            if (!goalsOnTop) ?_missionGoals(context, compact: compact, rail: rail, drop: drop),
            if (widget.report != null && widget.reportOpen)
              compact
                  ? Positioned(
                      top: 146 + drop + MediaQuery.paddingOf(context).top,
                      left: 8 + MediaQuery.paddingOf(context).left,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                            maxWidth: size.width - 16 - MediaQuery.paddingOf(context).horizontal, maxHeight: size.height * 0.5),
                        child: _over('report', widget.report!),
                      ))
                  : Positioned(
                      top: 176 + drop + MediaQuery.paddingOf(context).top,
                      right: 10 + MediaQuery.paddingOf(context).right,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 420, maxHeight: size.height * 0.55 - drop),
                        child: _over('report', widget.report!),
                      )),
            if (widget.banner != null && widget.eraBanner == null)
              Positioned(
                top: 124 + drop + MediaQuery.paddingOf(context).top,
                left: 8,
                right: 8,
                child: Center(child: _over('banner', widget.banner!)),
              ),
            if (widget.autoplay != null)
              Positioned(
                // Above the bar at the bottom: the top rows are full of controls.
                bottom: (rail ? 12 : HudBar.height + 12) + MediaQuery.paddingOf(context).bottom + 8,
                left: rail ? HudBar.railWidth : 0,
                right: 0,
                child: Center(child: _over('autoplay', widget.autoplay!)),
              ),
            if (_bannerKey != null)
              Positioned(
                top: 70 + drop + MediaQuery.paddingOf(context).top,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: _RoundBanner(
                      key: ValueKey(_bannerKey),
                      round: _state.turn,
                      player: playerNameIn(_state, _state.currentPlayerId),
                      human: _state.isCurrentPlayerHuman,
                    ),
                  ),
                ),
              ),
            if (_clash != null)
              Positioned(
                key: ValueKey('clash$_clashCount'),
                top: size.height * 0.26,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(child: ClashBanner(key: ValueKey(_clashCount), clash: _clash!)),
                ),
              ),
            // In the lower corner: left on an upright phone, right held sideways.
            if (widget.legend != null && !widget.picking)
              Positioned(
                left: size.width < size.height ? 8 + MediaQuery.paddingOf(context).left : null,
                right: size.width < size.height ? null : 8 + MediaQuery.paddingOf(context).right,
                bottom: (rail ? 0 : HudBar.height) + 8 + MediaQuery.paddingOf(context).bottom,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: size.width - 16 - MediaQuery.paddingOf(context).horizontal,
                      // (and below the buttons of the top right corner)
                      maxHeight: math.max(
                          HudStyle.touch,
                          math.min(
                              size.height * 0.45,
                              size.height -
                                  math.max(116 + drop + MediaQuery.paddingOf(context).top, _chipBottom + 6) -
                                  ((rail ? 0 : HudBar.height) + 8 + MediaQuery.paddingOf(context).bottom)))),
                  child: _over('legend', widget.legend!),
                ),
              ),
            // The panel of the selection stands above the bar; the bar itself
            // never moves and is never covered.
            Positioned(
              // (the bar of a tile choice takes the whole width, so that it stays one low row)
              left: widget.picking
                  ? 8 + (rail ? HudBar.railWidth : 0) + MediaQuery.paddingOf(context).left
                  // (beside the mission goals, which stand clear of the notch of a phone held sideways)
                  : (compact ? 8 : 120 + (widget.missionPanel != null ? MediaQuery.paddingOf(context).left : 0)),
              right: widget.picking ? 8 + MediaQuery.paddingOf(context).right : (compact ? 8 : 120),
              bottom: (rail ? 0 : HudBar.height) + 8 + MediaQuery.paddingOf(context).bottom,
              // Never taller than the room between the top bar and the bar (a phone held sideways).
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: math.max(
                        0,
                        size.height -
                            (64 + GameHud3D.topDrop(context, _state) + MediaQuery.paddingOf(context).top) -
                            ((rail ? 0 : HudBar.height) + 8 + MediaQuery.paddingOf(context).bottom))),
                child: Align(
                    alignment: Alignment.bottomCenter, child: KeyedSubtree(key: _bottomKey, child: _bottom(size))),
              ),
            ),
            // Over the panel of the selection, so that the opened goals can be read and closed.
            if (goalsOnTop) ?_missionGoals(context, compact: compact, rail: rail, drop: drop),
            if (rail)
              Positioned(left: 0, top: HudBar.railTop(context), bottom: 0, child: _bar())
            else
              Positioned(left: 0, right: 0, bottom: 0, child: _bar()),
            // Notices and panels stand on top of everything, buttons included.
            if (widget.eraBanner != null)
              // Under the round banner (and the army banner, if there is one).
              Positioned(
                top: (widget.banner != null ? 186 : 124) + drop + MediaQuery.paddingOf(context).top,
                left: 8,
                right: 8,
                child: Center(child: _over('era', widget.eraBanner!)),
              ),
            // Between the top bar and the bar at the bottom; only the message itself takes the tap.
            if (widget.notice != null)
              Positioned(
                top: 64 + drop + MediaQuery.paddingOf(context).top,
                bottom: (rail ? 0 : HudBar.height) + 8 + MediaQuery.paddingOf(context).bottom,
                left: 8 + (rail ? HudBar.railWidth : 0) + MediaQuery.paddingOf(context).left,
                right: 8 + MediaQuery.paddingOf(context).right,
                child: Center(child: _over('notice', widget.notice!)),
              ),
            if (widget.coach != null)
              Positioned(
                // Under the banner of the moment, when there is one.
                top: (widget.eraBanner != null ? 196 : 62) + drop + MediaQuery.paddingOf(context).top,
                left: 8,
                right: 8,
                child: Align(alignment: Alignment.topCenter, child: _over('coach', widget.coach!)),
              ),
            if (_compareOpen) ...[
              // A tap beside the popover closes it.
              Positioned.fill(
                child: GestureDetector(
                  key: const ValueKey('eraCompareBarrier'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _compareOpen = false),
                ),
              ),
              Positioned(
                top: 58 + drop + MediaQuery.paddingOf(context).top,
                right: 8,
                left: compact ? 8 : null,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 440, maxHeight: size.height - 70 - drop - MediaQuery.paddingOf(context).top),
                  child: EraComparison(state: _state, onClose: () => setState(() => _compareOpen = false),
                    onMastery: widget.onMastery == null
                        ? null
                        : () {
                            setState(() => _compareOpen = false);
                            widget.onMastery!();
                          },
                    onGift: widget.onGift == null
                        ? null
                        : () {
                            setState(() => _compareOpen = false);
                            widget.onGift!();
                          }),
                ),
              ),
            ],
            ],
          ],
        ),),
      ),
    ));
    return PopScope(
      canPop: widget.onLeave == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: keys,
    );
  }

  // Top bar ------------------------------------------------------------------

  Widget _topBar(bool compact) {
    final me = _state.currentPlayerId;
    final res = _state.getPlayerResources(me);
    final income = UpkeepRules.foodIncome(_state, me);
    final upkeep = UpkeepRules.upkeepOf(_state, me);
    final perRound = ResourceChipFormat.perRound(_state, me);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xE6101620), Color(0x99101620), Color(0x00101620)],
          stops: [0, 0.65, 1],
        ),
      ),
      padding: EdgeInsets.fromLTRB(6, 4 + MediaQuery.paddingOf(context).top, 10, 14),
      child: Row(
        children: [
          Expanded(
            // Held upright the four resources always stay in view: the row
            // shrinks a little before it would scroll.
            child: _fitRow(
              compact: compact,
              child: Row(
                children: [
                  for (final type in ResourceType.values)
                    _ResourceChip(
                      compact: compact,
                      type: type,
                      amount: res.getAmount(type),
                      perRound: perRound[type],
                      onTap: () => showIncomePopover(context,
                          state: _state,
                          playerId: me,
                          type: type,
                          nameOf: (id) => playerNameIn(_state, id),
                          onFull: widget.onStats == null ? null : () => Stats3D.show(context, tab: StatsTab.economy, resource: type)),
                      detail: type == ResourceType.food
                          ? context.t('gameHud:foodDetail', args: {'income': shortAmount(income), 'upkeep': shortAmount(upkeep)})
                          : (perRound[type] ?? 0) > 0
                              ? context.t('gameHud:perRoundDetail', args: {'n': shortAmount(perRound[type]!)})
                              : null,
                    ),
                ],
              ),
            ),
          ),
          EraChip(
            state: _state,
            compact: compact,
            onResearch: widget.onResearch,
            onCompare: () => setState(() => _compareOpen = !_compareOpen),
          ),
          if (!compact || _state.playerManager.humanPlayerCount > 1) const SizedBox(width: 6),
          // On a phone the resources need the room; with one human player
          // the Empire door already shows who plays.
          if (!compact || _state.playerManager.humanPlayerCount > 1) _playerChip(compact),
        ],
      ),
    );
  }

  Widget _fitRow({required bool compact, required Widget child}) => compact
      ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child)
      : SingleChildScrollView(scrollDirection: Axis.horizontal, child: child);

  /// Who plays. A tap switches to the next player in the developer mode only; without it the chip is a plain display.
  Widget _playerChip(bool compact) {
    final me = _state.currentPlayerId;
    final human = _state.isCurrentPlayerHuman;
    final switches = DeveloperMode.instance.value;
    return _chip(
      tooltip: switches && _state.playerManager.playerCount > 1
          ? context.t('gameHud:playingSwitch', args: {'name': playerNameIn(_state, me)})
          : context.t('gameHud:playing', args: {'name': playerNameIn(_state, me)}),
      onTap: switches ? widget.onSwitchPlayer : null,
      plain: !switches,
      leading: human ? Icons.person : Icons.computer,
      child: compact
          ? const SizedBox.shrink()
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: GameHud3D._nameWidth),
              child: Text(playerNameIn(_state, me),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text)),
            ),
    );
  }

  Widget _chip({
    required String tooltip,
    required Widget child,
    IconData? leading,
    VoidCallback? onTap,
    bool highlight = false,
    bool alarm = false,
    bool plain = false,
  }) {
    final chip = Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: HudStyle.touch, minWidth: HudStyle.touch),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: HudStyle.panel,
              borderRadius: BorderRadius.circular(20),
              // [plain]: no rim, so that it does not look like a button (the line keeps its size).
              border: Border.all(
                  color: plain ? Colors.transparent : alarm ? HudStyle.bad : (highlight ? HudStyle.gold : HudStyle.rim),
                  width: alarm ? 2 : (highlight ? 1.5 : 1)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) Icon(leading, size: 18, color: highlight ? HudStyle.gold : HudStyle.text),
                if (leading != null && child is! SizedBox) const SizedBox(width: 6),
                child,
              ],
            ),
          ),
        ),
      ),
    );
    if (!alarm) return chip;
    // A small red dot at the top right, rimmed in the panel colour so it
    // stands out on the gold of the bar.
    return Stack(clipBehavior: Clip.none, children: [
      chip,
      Positioned(
        top: -2,
        right: -2,
        child: IgnorePointer(
          child: Container(
            key: const ValueKey('warDot'),
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: HudStyle.bad,
              shape: BoxShape.circle,
              border: Border.all(color: HudStyle.panelSolid, width: 1.5),
            ),
          ),
        ),
      ),
    ]);
  }

  // Players ------------------------------------------------------------------

  // End turn -----------------------------------------------------------------

/// A door of the bar: it closes the windows over the map first; the door of
  /// the window that is open only closes it.
  VoidCallback? _door(HudDoor door, VoidCallback? action, HudDoor? active) {
    if (action == null) return null;
    return () {
      // More on one of its pages: its door leads to the start of the window.
      if (door == HudDoor.more && active == door && MoreWindow.backToStart()) return;
      _closePages();
      if (active != door) action();
    };
  }

  Widget _bar({HudDoor? active, bool copy = false}) {
    final idle = _idleUnits;
    final onNeeds = widget.onNeeds;
    void endTurn() {
      _closePages();
      _endTurn();
    }

    final end = widget.needs != null
        ? _EndTurnButton(
            size: 62,
            turn: _state.turn,
            onPressed: endTurn,
            busy: widget.turnBusy,
            idle: _state.isCurrentPlayerHuman && !_state.isGameOver ? widget.needs! : 0,
            onIdle: onNeeds == null
                ? null
                : () {
                    _closePages();
                    onNeeds();
                  },
            needs: true,
            over: _state.isGameOver,
          )
        : _EndTurnButton(
            size: 62,
            turn: _state.turn,
            onPressed: endTurn,
            busy: widget.turnBusy,
            idle: _state.isGameOver ? 0 : idle.length,
            onIdle: widget.onFocusUnit == null
                ? null
                : () {
                    _closePages();
                    _focusNextUnit();
                  },
            over: _state.isGameOver,
          );
    return HudBar(
      // Only the bar on the map marks the cover rectangle (a window's copy would share the key).
      coverKey: copy ? null : _turnKey,
      state: _state,
      active: active,
      onEmpire: _door(HudDoor.empire, widget.onStats, active),
      onResearch: _door(HudDoor.research, widget.onResearch, active)!,
      onDiplomacy: _door(HudDoor.diplomacy, widget.onDiplomacy, active),
      moreBadge: widget.reportCount,
      endTurn: end,
      onMore: widget.moreMenu == null
          ? null
          : _door(
              HudDoor.more,
              () => MoreWindow.show(context, data: widget.moreMenu!, onEras: () => setState(() => _compareOpen = true)),
              active),
    );
  }

  // Mission ------------------------------------------------------------------

  /// The goals of the mission are open (see [GoalsOpened]).
  bool _goalsOpen = false;

  /// The mission's act panel or open goals stand beside the mini map (there is no room below it in a low window).
  bool _goalsBeside(Size size) {
    final scenario = _state.scenario;
    if (scenario?.objectives == null || size.width <= size.height || size.height >= 560) return false;
    return ObjectiveLibrary.of(scenario!.id).battle != null || _goalsOpen;
  }

  double _goalsLeft(Size size, {required bool rail}) =>
      (rail ? HudBar.railWidth : 0.0) +
      MediaQuery.paddingOf(context).left +
      (_goalsBeside(size) ? (size.width < MiniMap3D.largeFrom ? 134.0 : 200.0) : 60);

  /// The room of the folded report chip: right of the mini map, and beside goals that stand next to it only what
  /// they leave.
  double _chipWidth(Size size, {required bool rail}) {
    final safe = MediaQuery.paddingOf(context);
    final miniMap = size.width < MiniMap3D.largeFrom ? 126.0 : 192.0;
    final all = math.min(420.0, size.width - miniMap - 8 - 10 - safe.horizontal - (rail ? HudBar.railWidth : 0));
    if (widget.missionPanel == null || !_goalsBeside(size)) return all;
    final goalsRight = _goalsLeft(size, rail: rail) + 290;
    return math.max(120.0, math.min(all, size.width - goalsRight - 8 - 10 - safe.right));
  }

  /// The mission goals (or the capital's countdown) beside the world-map button on the left, under the mini map; they
  /// move in with it where a notch is. In a low window the open goals stand beside the mini map, where there is room.
  /// The height of the goals is bounded (a quarter of the screen held upright, not
  /// quite half held sideways) and ends above the bar; the countdown of captured capitals is left alone.
  Widget? _missionGoals(BuildContext context, {required bool compact, required bool rail, required double drop}) {
    if (widget.missionPanel == null) return null;
    final panel = NotificationListener<GoalsOpened>(
      onNotification: (n) {
        setState(() => _goalsOpen = n.open);
        return true;
      },
      // (folded and opened by itself, the countdown does not rebuild the HUD)
      child: NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _measureChip());
          return true;
        },
        child: _over('mission', SizeChangedLayoutNotifier(child: widget.missionPanel!)),
      ),
    );
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final mission = _state.scenario?.objectives != null;
    final sideways = size.width > size.height;
    final bar = rail ? 0.0 : HudBar.height;
    // As high as the mini map and its button are: it grows at its own width, not where the screen stops being narrow.
    final under = drop + safe.top + (size.width < MiniMap3D.largeFrom ? 146 : 190);
    // Below the mini map there is no room in a low window: the act panel and open goals stand beside it.
    final beside = _goalsBeside(size);
    const key = ValueKey('missionSpot');
    var top = beside ? drop + safe.top + 64 : under;
    final left = _goalsLeft(size, rail: rail);
    // On a phone the goals (or the countdown) start under the report chip. Where room is short they stay where they
    // are and lie over it: opened mission goals would lose height, a countdown would end behind the bar.
    if (compact && !beside && _chipBottom > 0) {
      final below = math.max(under, _chipBottom + 6);
      final open = mission && (_goalsOpen || ObjectiveLibrary.of(_state.scenario!.id).battle != null);
      final crowded = (_hasSelection || widget.pinned) && size.height < 700;
      final fits = size.height - below - bar - safe.bottom - 8 >= size.height * (sideways ? 0.45 : 0.25);
      if (open ? !crowded && fits : below + _spotHeight <= size.height - bar - safe.bottom) top = below;
    }
    if (!mission) return Positioned(key: key, top: top, left: left, child: panel);
    final room = size.height - top - bar - safe.bottom - 8;
    return Positioned(
      key: key,
      top: top,
      left: left,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(0.0, math.min(beside ? 290.0 : 420.0, size.width - left - safe.right - 8)),
          maxHeight: math.max(48.0, math.min(size.height * (sideways ? 0.45 : 0.25), room)),
        ),
        child: panel,
      ),
    );
  }

  // Bottom -------------------------------------------------------------------

  Widget _bottom(Size size) {
    final Widget child;
    if (widget.picking) {
      // No wider than it needs on a big screen, and never more than half of a low one.
      child = ConstrainedBox(
          key: const ValueKey('picking'),
          constraints: BoxConstraints(maxWidth: 760, maxHeight: size.height * 0.45),
          child: widget.actions);
    } else if (_hasSelection || widget.pinned) {
      final unit = _sel.selectedUnit;
      final odds = _combatOdds;
      final shown = _openOdds;
      final open = shown != null;
      final low = size.height < 560;
      // What stands between the top bar and the bar of the game.
      final room = math.max(
          0.0,
          size.height -
              (64 + GameHud3D.topDrop(context, _state) + MediaQuery.paddingOf(context).top) -
              ((HudBar.useRail(context) ? 0 : HudBar.height) + 8 + MediaQuery.paddingOf(context).bottom));
      final bar = switch (widget.actions) { final TakesVerdict p => p.takesVerdict, _ => false };
      Widget? chip(bool narrow) {
        if (odds.isEmpty) return null;
        final v = CombatVerdict.of(_state, unit!, shown ?? odds.first);
        return BarChip(
          key: const ValueKey('verdictChip'),
          icon: v.icon,
          label: odds.length > 1 ? context.t('combatVerdict:targets', count: odds.length) : v.headline,
          color: v.color,
          narrow: narrow,
          open: open,
          onTap: () => _verdictAt.value = open ? null : odds.first.at,
        );
      }

      final panel = ConstrainedBox(
        key: const ValueKey('actions'),
        // A panel that keeps its buttons in view may take more: the map shows what it lays out above it.
        constraints: BoxConstraints(
            maxWidth: 760,
            maxHeight: low
                ? room
                : bar
                    ? size.height * 0.6
                    : widget.actions is ScrollsItself
                        ? size.height * (widget.actions is TallPanel ? 0.53 : 0.46)
                        : size.height * 0.5),
        child: HudVerdict(
          chip: bar && odds.isNotEmpty ? (narrow) => chip(narrow)! : null,
          open: open,
          close: _closeVerdict,
          child: widget.actions is ScrollsItself ? widget.actions : SingleChildScrollView(child: widget.actions),
        ),
      );
      child = Column(
        key: const ValueKey('selection'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (open)
            Flexible(
              child: Align(
                // Sideways it stands left of the unit in the middle of the map.
                alignment: low ? Alignment.bottomLeft : Alignment.bottomCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: low ? 260 : 760),
                  child: CombatVerdictCard(
                      key: ValueKey('verdict-${unit!.id}'),
                      state: _state,
                      attacker: unit,
                      odds: odds,
                      target: shown.at,
                      onTargetChosen: (p) => _verdictAt.value = p,
                      onClose: _closeVerdict,
                      onLookAt: widget.onLookAt,
                      onAttack: widget.onAttack == null
                          ? null
                          : (at) => _attack(unit, at, odds.firstWhere((o) => o.at == at).nameIn(context)),
                      onTarget: widget.onTarget),
                ),
              ),
            ),
          if (open) const SizedBox(height: 4),
          if (!open && _outcome != null && _outcome!.unitId == unit?.id)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: HudPanel(
                key: const ValueKey('attackOutcome'),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                color: HudStyle.panelSolid,
                child: Row(children: [
                  const Icon(Icons.check, size: 18, color: HudStyle.gold),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_outcome!.text, style: const TextStyle(color: HudStyle.text, fontSize: 13))),
                ]),
              ),
            ),
          // A panel without a bar of its own has the chip over it.
          if (!bar && !open && odds.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: chip(false)),
          // (with its card open a panel with a bar is that bar alone)
          // (sideways there is no height for a panel without a bar beside the card: it waits behind it)
          if (open && bar) panel else if (!(open && low)) Flexible(child: panel),
        ],
      );
    } else if (_needsFirstCity) {
      child = HudPanel(
        key: const ValueKey('hint'),
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(context.t('gameHud:foundFirstCity'), style: const TextStyle(color: HudStyle.text)),
            ),
            const SizedBox(width: 10),
            // The one thing to do now: a filled gold button.
            FilledButton.icon(
              onPressed: widget.onJumpToSettler,
              style: FilledButton.styleFrom(
                backgroundColor: HudStyle.gold,
                foregroundColor: const Color(0xFF1A1408),
                minimumSize: const Size(0, HudStyle.touch),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.explore, size: 18),
              label: Text(context.t('gameHud:findSettler'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    } else {
      child = const SizedBox.shrink(key: ValueKey('none'));
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      switchInCurve: Curves.easeOut,
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(a), child: c),
      ),
      child: child,
    );
  }

  bool get _needsFirstCity {
    final me = _state.currentPlayerId;
    final hasCity = _state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
    return !hasCity && _state.units.any((u) => u.ownerID == me && u is SettlerCapable);
  }
}

/// A resource in the top bar: icon, amount and (for food) the change per round.
class _ResourceChip extends StatelessWidget {
  final ResourceType type;
  final int amount;
  final int? perRound;
  final String? detail;
  final bool compact;

  /// A tap opens the income statement of the resource.
  final VoidCallback? onTap;

  const _ResourceChip({
    required this.type,
    required this.amount,
    required this.compact,
    this.perRound,
    this.detail,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = type.nameIn(context);
    final delta = perRound;
    final deltaText = delta != null && delta != 0 ? (delta > 0 ? '+${shortAmount(delta)}' : '\u2212${shortAmount(-delta)}') : null;
    final deltaColor = (delta ?? 0) > 0 ? HudStyle.good : HudStyle.bad;
    final value = Text(
      shortAmount(amount),
      style: const TextStyle(
        color: HudStyle.text,
        fontWeight: FontWeight.w600,
        fontSize: 14,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
    final Widget body = compact
        // On a phone held upright the four resources keep their room by
        // standing in two lines: amount, and below it the change per round.
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [ResourceIcon(type, size: 16), const SizedBox(width: 3), value]),
              Text(deltaText ?? ' ',
                  key: deltaText == null ? null : ValueKey('perRound-${type.name}'),
                  style: TextStyle(color: deltaColor, fontSize: 12, fontWeight: FontWeight.w700, height: 1.1)),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ResourceIcon(type, size: 18),
              const SizedBox(width: 4),
              value,
              // What it changes by each round, on every screen (hidden at 0).
              if (deltaText != null) ...[
                const SizedBox(width: 3),
                Text(deltaText,
                    key: ValueKey('perRound-${type.name}'),
                    style: TextStyle(color: deltaColor, fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ],
          );
    return Tooltip(
      message: '$name: $amount${detail == null ? '' : ' ($detail)'}',
      child: InkWell(
        key: ValueKey('resource-${type.name}'),
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        // A tap target of at least the touch size, the chip itself stays small.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch, minWidth: HudStyle.touch),
          child: Center(
            widthFactor: 1,
            child: Padding(padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6), child: body),
          ),
        ),
      ),
    );
  }
}

/// The large round button that ends the turn. A small badge counts the
/// units that have not done anything yet this round (tap it to go to the
/// next one); once there are none left, the ring glows a few times to say
/// the round is done.
class _EndTurnButton extends StatefulWidget {
  final int turn;
  final VoidCallback onPressed;
  final int idle;
  final VoidCallback? onIdle;

  /// [idle] counts what needs the player (the army overview), not units.
  final bool needs;

  /// The game has ended: the button no longer ends a round but shows the
  /// results again (gold, trophy, "RESULTS"; no badge).
  final bool over;

  /// The round is being played: a spinner instead of the label, no taps.
  final bool busy;

  /// The diameter (the contents scale with it).
  final double size;

  const _EndTurnButton(
      {required this.turn,
      this.size = 82,
      this.busy = false,
      required this.onPressed,
      required this.idle,
      this.onIdle,
      this.needs = false,
      this.over = false});

  @override
  State<_EndTurnButton> createState() => _EndTurnButtonState();
}

class _EndTurnButtonState extends State<_EndTurnButton> with SingleTickerProviderStateMixin {
  /// Three slow pulses; it stops by itself so nothing keeps animating. Never while the computers play: every frame of it
  /// draws the whole screen anew on the thread they think on.
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void initState() {
    super.initState();
    if (widget.idle == 0 && !widget.busy) _pulse.forward();
  }

  @override
  void didUpdateWidget(_EndTurnButton old) {
    super.didUpdateWidget(old);
    if (widget.busy || widget.idle > 0) {
      _pulse.reset();
    } else if (old.busy || old.idle > 0 || old.turn != widget.turn) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The shadow and glow sit outside the Material: drawn as ink inside it
    // they were cut off at its square bounds.
    final over = widget.over;
    final k = widget.size / 82;
    final button = HudTooltip(
      message: over
          ? context.t('gameHud:resultsOfGame')
          : HudStyle.withKey(context, context.t('gameHud:endRound', args: {'turn': widget.turn}), 'Enter'),
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          // 0 → 1 → 0 three times.
          final glow = _pulse.isAnimating ? (0.5 - 0.5 * math.cos(_pulse.value * 6 * math.pi)) : 0.0;
          return DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                const BoxShadow(color: Color(0x88000000), blurRadius: 14, offset: Offset(0, 4)),
                BoxShadow(
                  color: HudStyle.gold.withValues(alpha: 0.2 + 0.55 * glow),
                  blurRadius: 18 + 16 * glow,
                  spreadRadius: 6 * glow,
                ),
              ],
            ),
            child: child,
          );
        },
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.busy
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    widget.onPressed();
                  },
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, child) {
                return Ink(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: over
                        ? null
                        : const RadialGradient(
                            colors: [Color(0xFF3A4A62), Color(0xFF1A2230)],
                            center: Alignment(-0.3, -0.4),
                          ),
                    color: over ? HudStyle.gold : null,
                    border: Border.all(color: over ? const Color(0xFFF3DDA8) : HudStyle.gold, width: 2.5),
                  ),
                  child: child,
                );
              },
              // The circle does not grow with the text size of the device, so its words do not either: they would
              // run over the rim. The tooltip and the labels next to the button do grow.
              child: Center(
                  child: FittedBox(
                fit: BoxFit.scaleDown,
                child: widget.busy
                  ? Column(
                      key: const ValueKey('turnBusy'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                            width: 24 * k,
                            height: 24 * k,
                            child: LowRateSpinner(color: HudStyle.gold)),
                        SizedBox(height: 4),
                        Text(context.t('gameHud:playingBusy'),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                                color: HudStyle.text, fontSize: 10.5 * k, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
                      ],
                    )
                  : over
                  ? Column(
                      key: const ValueKey('resultsButton'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.emoji_events, color: const Color(0xFF241A08), size: 28 * k),
                        Text(context.t('gameHud:results'),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                                color: const Color(0xFF241A08), fontSize: 12 * k, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.skip_next_rounded, color: HudStyle.gold, size: 28 * k),
                        Text(context.t('gameHud:endTurn'),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                                color: HudStyle.text, fontSize: 11 * k, fontWeight: FontWeight.w800, letterSpacing: 0.6 * k)),
                        Text(context.t('gameHud:roundTurn', args: {'turn': widget.turn}),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                                color: const Color(0xFFB8C0CC), fontSize: 10.5 * k, fontWeight: FontWeight.w600)),
                      ],
                    ),
              )),
            ),
          ),
        ),
      ),
    );
    // The badge sits on the rim, up and left of the button. Its area that takes taps ends at the rim: the whole circle
    // ends the turn.
    final placed = Padding(padding: const EdgeInsets.only(left: _left, top: _top, right: 8), child: button);
    if (widget.idle == 0) return placed;
    final radius = widget.size / 2;
    final touch = HudStyle.isTouch(context) ? 'touch' : null;
    return Stack(children: [
      placed,
      Positioned(
        left: 0,
        top: 0,
        child: _OutsideCircle(
          center: Offset(_left + radius, _top + radius),
          radius: radius,
          child: HudTooltip(
            message: widget.needs
                ? context.t('gameHud:needsYou', count: widget.idle, context: touch)
                : widget.onIdle != null
                    ? context.t('gameHud:unitsNotMovedTap', count: widget.idle, context: touch)
                    : context.t('gameHud:unitsNotMoved', count: widget.idle),
            child: GestureDetector(
              key: Key(widget.needs ? 'needsYou' : 'idleUnits'),
              onTap: widget.onIdle,
              behavior: HitTestBehavior.opaque,
              // A finger-sized area: the small badge and what is free of the button next to it.
              child: SizedBox(
                width: HudStyle.touch,
                height: HudStyle.touch,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30, maxHeight: 30),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A3546),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: HudStyle.gold, width: 1.5),
                      boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 6)],
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(widget.needs ? Icons.priority_high : Icons.directions_walk, size: 13, color: HudStyle.gold),
                      Text('${widget.idle}',
                          style: const TextStyle(color: HudStyle.text, fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  /// How far the button stands from the corner the badge sits in: more to the side than down, the bar is only so high.
  static const double _left = 18;
  static const double _top = 10;
}

/// Lets taps and the mouse through to what lies below wherever they fall inside the circle of [radius] around
/// [center] (in the child's own coordinates).
class _OutsideCircle extends SingleChildRenderObjectWidget {
  final Offset center;
  final double radius;

  const _OutsideCircle({required this.center, required this.radius, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOutsideCircle(center, radius);

  @override
  void updateRenderObject(BuildContext context, _RenderOutsideCircle renderObject) => renderObject
    ..center = center
    ..radius = radius;
}

class _RenderOutsideCircle extends RenderProxyBox {
  Offset center;
  double radius;

  _RenderOutsideCircle(this.center, this.radius);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      (position - center).distance > radius && super.hitTest(result, position: position);
}

/// "Round 12 · Anna" sliding in under the top bar when a round or the
/// player changes, then fading away by itself.
class _RoundBanner extends StatefulWidget {
  final int round;
  final String player;
  final bool human;

  const _RoundBanner({super.key, required this.round, required this.player, required this.human});

  @override
  State<_RoundBanner> createState() => _RoundBannerState();
}

class _RoundBannerState extends State<_RoundBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value * 2.2; // seconds
        final come = Curves.easeOutCubic.transform((t / 0.35).clamp(0.0, 1.0));
        final go = Curves.easeInCubic.transform(((t - 1.7) / 0.5).clamp(0.0, 1.0));
        final opacity = (come * (1 - go)).clamp(0.0, 1.0);
        if (opacity <= 0.001 || _c.isCompleted) return const SizedBox.shrink();
        return Opacity(
          opacity: opacity,
          child: Transform.translate(offset: Offset(0, -18 * (1 - come) - 10 * go), child: child),
        );
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(26, 8, 26, 9),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0x00131A24), Color(0xE6131A24), Color(0xE6131A24), Color(0x00131A24)],
            stops: [0, 0.18, 0.82, 1],
          ),
          border: Border.symmetric(horizontal: BorderSide(color: HudStyle.gold.withValues(alpha: 0.55))),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(context.t('gameHud:roundBanner', args: {'round': widget.round}),
              style:
                  const TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 3)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(widget.human ? Icons.person : Icons.computer, size: 13, color: HudStyle.muted),
            const SizedBox(width: 5),
            Flexible(
              child: Text(widget.player,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text, fontSize: 13)),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// How the top bar writes amounts.
abstract final class ResourceChipFormat {
  /// How much of each resource [playerId] gains (or, food, loses) at the end
  /// of a round: what the farms, camps and mines bring in, food less what
  /// the units eat. Types without change are left out.
  static Map<ResourceType, int> perRound(GameState state, String playerId) {
    // Counted into an empty store, so a full one still shows what comes in;
    // running trade deals are part of it (see [IncomeRules]). Kept per state
    // and player: the bar is built many times for one, and every resource is
    // a pass over all buildings.
    return (_perRound[state] ??= {})[playerId] ??= Map.unmodifiable(IncomeRules.netPerRound(state, playerId));
  }

  static final Expando<Map<String, Map<ResourceType, int>>> _perRound = Expando();

  /// The rank chip: "#1 of 3", or "#1 · tied" when others have as many
  /// points (a tie shares the better place). Null when [me] is not ranked.
  static String? rank(List<MapEntry<String, int>> ranking, String me, {bool short = false}) {
    final mine = ranking.where((e) => e.key == me).firstOrNull;
    if (mine == null) return null;
    final place = 1 + ranking.where((e) => e.value > mine.value).length;
    final tied = ranking.any((e) => e.key != me && e.value == mine.value);
    if (tied) {
      return short
          ? tr('gameHudRank:tiedShort', args: {'place': place})
          : tr('gameHudRank:tied', args: {'place': place, 'total': ranking.length});
    }
    return tr('gameHudRank:place', args: {'place': place, 'total': ranking.length});
  }
}
