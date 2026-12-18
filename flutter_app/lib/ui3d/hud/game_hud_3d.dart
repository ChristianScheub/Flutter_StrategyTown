import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';

import '../render/scene_painter.dart' show OwnerColors;
import 'combat_3d.dart';
import 'combat_verdict.dart';
import 'era_chip.dart';
import 'era_view.dart';
import 'hud_style.dart';
import 'income_view.dart';
import 'stats_3d.dart';
import 'model_icon.dart';
import '../../utils/amounts.dart';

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

class GameHud3D extends StatefulWidget {
  final GameState gameState;
  final ResolvedSelection selection;

  /// The map, drawn below everything else.
  final Widget map;

  /// The options menu button (keeps the menu of the game screen).
  final Widget menu;

  /// What can be done with the selection (the action panel of the game).
  final Widget actions;

  final VoidCallback onEndTurn;

  /// The computer players are playing their round: the end turn button shows
  /// that and takes no more taps.
  final bool turnBusy;
  final VoidCallback onJumpToFirstCity;

  /// Shows or hides the reach of all own towers (null: no button), and
  /// whether it is shown.
  final VoidCallback? onDefenseView;
  final bool defenseView;
  final VoidCallback? onJumpToEnemyHQ;
  final VoidCallback onJumpToSettler;
  final VoidCallback onResearch;
  final VoidCallback onSwitchPlayer;
  final VoidCallback onClearSelection;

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

  /// The button of the first steps (a list of goals for a new player), above the round buttons.
  final Widget? firstSteps;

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

  /// The round report: how many entries it has this round and how to open it
  /// (null: there is none). Shown as a chip in the top bar and, held upright,
  /// as a button in the column at the right.
  final int? reportCount;
  final VoidCallback? onReport;

  /// Brings the first hint back (the "?" of the comparison).
  final VoidCallback? onEraHelp;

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

  const GameHud3D({
    super.key,
    required this.gameState,
    required this.selection,
    required this.map,
    required this.menu,
    required this.actions,
    required this.onEndTurn,
    this.turnBusy = false,
    this.modeChip,
    required this.onJumpToFirstCity,
    this.onDefenseView,
    this.defenseView = false,
    required this.onJumpToSettler,
    required this.onResearch,
    required this.onSwitchPlayer,
    required this.onClearSelection,
    this.onJumpToEnemyHQ,
    this.onFocusUnit,
    this.onLookAt,
    this.onAttack,
    this.onTarget,
    this.onDiplomacy,
    this.onStats,
    this.firstSteps,
    this.showCombatOdds = true,
    this.needs,
    this.onNeeds,
    this.onNextNeed,
    this.banner,
    this.report,
    this.eraBanner,
    this.reportCount,
    this.onReport,
    this.coach,
    this.onMastery,
    this.onGift,
    this.onEraHelp,
    this.cover,
  });

  /// How far the map keeps its own controls (mini map, zoom) away from the
  /// edges so the panels of the HUD do not cover them.
  static const EdgeInsets mapInsets = EdgeInsets.only(top: 60, bottom: 8);

  @override
  State<GameHud3D> createState() => _GameHud3DState();
}

class _GameHud3DState extends State<GameHud3D> {
  /// What the player sees now (with fog of war), once per game state.
  Vision? _sightOfState;
  GameState? _sightState;
  Vision _sight() {
    if (!identical(_sightState, _state)) {
      _sightOfState = Vision.of(_state, _state.currentPlayerId);
      _sightState = _state;
    }
    return _sightOfState!;
  }

  bool _scoresOpen = false;

  /// The comparison of eras under the era chip is open.
  bool _compareOpen = false;

  /// Narrower than this: the phone layout.
  static const double _compactWidth = 720;

  /// The turn buttons and the bottom panel move between the phone layout
  /// (stacked) and the side-by-side one: these keys carry their state
  /// (the end turn pulse, the panel's details) along.
  final _turnKey = GlobalKey(debugLabel: 'turnControls');
  final _bottomKey = GlobalKey(debugLabel: 'bottom');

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

  @override
  void dispose() {
    _clashTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(GameHud3D old) {
    super.didUpdateWidget(old);
    final before = old.gameState;
    if (before.turn != _state.turn || before.currentPlayerId != _state.currentPlayerId) {
      _lastFocused = null;
      // A new round, or a person takes over (hot seat); not every computer
      // player in between.
      if (before.turn != _state.turn || _state.isCurrentPlayerHuman) {
        _bannerKey = '${_state.turn}/${_state.currentPlayerId}';
      }
    }
    if (!identical(before, _state) ||
        old.selection.selectedUnitId != _sel.selectedUnitId ||
        old.showCombatOdds != widget.showCombatOdds) {
      _odds = null;
    }
    // A new selection opens a panel: on a phone the players list closes for it.
    if (_scoresOpen &&
        (old.selection.selectedUnitId != _sel.selectedUnitId ||
            old.selection.selectedBuildingId != _sel.selectedBuildingId ||
            old.selection.selectedTilePosition != _sel.selectedTilePosition) &&
        _hasSelection &&
        MediaQuery.sizeOf(context).width < _compactWidth) {
      _scoresOpen = false;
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
    return _odds ??= unit == null || !widget.showCombatOdds ? const [] : CombatPreview.of(_state, unit);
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

  void _focusNextUnit() {
    final focus = widget.onFocusUnit;
    final idle = _idleUnits;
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

  @override
  Widget build(BuildContext context) {
    if (widget.cover != null) WidgetsBinding.instance.addPostFrameCallback((_) => _reportCover());
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < _compactWidth;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _endTurn,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _endTurn,
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClearSelection,
        const SingleActivator(LogicalKeyboardKey.keyR): widget.onResearch,
        const SingleActivator(LogicalKeyboardKey.keyC): widget.onJumpToFirstCity,
        if (widget.onDefenseView != null) const SingleActivator(LogicalKeyboardKey.keyT): widget.onDefenseView!,
        const SingleActivator(LogicalKeyboardKey.keyN): widget.onNextNeed ?? _focusNextUnit,
        if (widget.onDiplomacy != null) const SingleActivator(LogicalKeyboardKey.keyD): widget.onDiplomacy!,
        if (widget.onStats != null) const SingleActivator(LogicalKeyboardKey.keyS): widget.onStats!,
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // On a phone the open players list goes back to its small pill
            // as soon as the map is touched: the map needs the room.
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: compact && _scoresOpen ? (_) => setState(() => _scoresOpen = false) : null,
                child: widget.map,
              ),
            ),
            // A soft dark band keeps the resource row readable over bright ground.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 64 + MediaQuery.paddingOf(context).top,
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
            Positioned(top: 0, left: 0, right: 0, child: _topBar(compact)),
            // Mode chip and score pill share one row under the top bar, both
            // centred on the same line and flush with the right edge.
            Positioned(
              top: 64 + MediaQuery.paddingOf(context).top,
              right: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.modeChip != null)
                    SizedBox(height: HudStyle.touch, child: Center(child: widget.modeChip!)),
                  if (widget.modeChip != null) const SizedBox(width: 8),
                  _scores(compact),
                ],
              ),
            ),
            if (widget.report != null)
              compact
                  ? Positioned(
                      top: 146 + MediaQuery.paddingOf(context).top,
                      left: 8,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: size.width - 16, maxHeight: size.height * 0.5),
                        child: widget.report!,
                      ))
                  : Positioned(
                      top: 176 + MediaQuery.paddingOf(context).top,
                      right: 10,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 420, maxHeight: size.height * 0.55),
                        child: widget.report!,
                      )),
            if (widget.banner != null && widget.eraBanner == null)
              Positioned(
                top: 124 + MediaQuery.paddingOf(context).top,
                left: 8,
                right: 8,
                child: Center(child: widget.banner!),
              ),
            if (_bannerKey != null)
              Positioned(
                top: 70 + MediaQuery.paddingOf(context).top,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: _RoundBanner(
                      key: ValueKey(_bannerKey),
                      round: _state.turn,
                      player: _state.playerManager.getPlayer(_state.currentPlayerId)?.name ?? _state.currentPlayerId,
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
            // Only when the window is tall enough (not a phone held sideways).
            if (compact && _hasSelection && size.height >= 560)
              // On a phone an open panel gets the full width; the turn
              // buttons step up and stand on top of it.
              Positioned(
                left: 8,
                right: 8,
                bottom: 10 + MediaQuery.paddingOf(context).bottom,
                child: Column(
                  key: const ValueKey('stackedBottom'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // While an attack is looked at, the buttons make room: End turn
                    // and the column must not stand on the card.
                    if (_combatOdds.isEmpty) ...[
                      Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: KeyedSubtree(key: _turnKey, child: _turnControls())),
                      const SizedBox(height: 8),
                    ],
                    Align(
                        alignment: Alignment.bottomCenter,
                        child: KeyedSubtree(key: _bottomKey, child: _bottom(Size(size.width, size.height * 0.75)))),
                  ],
                ),
              )
            else ...[
              Positioned(
                  right: 14,
                  bottom: 14 + MediaQuery.paddingOf(context).bottom,
                  child: KeyedSubtree(key: _turnKey, child: _turnControls())),
              Positioned(
                left: compact ? 8 : 120,
                right: compact ? 96 : 120,
                bottom: 10 + MediaQuery.paddingOf(context).bottom,
                child: Align(
                    alignment: Alignment.bottomCenter, child: KeyedSubtree(key: _bottomKey, child: _bottom(size))),
              ),
            ],
            // Notices and panels stand on top of everything, buttons included.
            if (widget.eraBanner != null)
              // Under the round banner (and the army banner, if there is one).
              Positioned(
                top: (widget.banner != null ? 186 : 124) + MediaQuery.paddingOf(context).top,
                left: 8,
                right: 8,
                child: Center(child: widget.eraBanner!),
              ),
            if (widget.coach != null)
              Positioned(
                // Under the banner of the moment, when there is one.
                top: (widget.eraBanner != null ? 196 : 62) + MediaQuery.paddingOf(context).top,
                left: 8,
                right: 8,
                child: Align(alignment: Alignment.topCenter, child: widget.coach!),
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
                top: 58 + MediaQuery.paddingOf(context).top,
                right: 8,
                left: compact ? 8 : null,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 440, maxHeight: size.height - 70 - MediaQuery.paddingOf(context).top),
                  child: EraComparison(state: _state, onClose: () => setState(() => _compareOpen = false), onHelp: widget.onEraHelp,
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
        ),
      ),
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
          SizedBox(width: HudStyle.touch, height: HudStyle.touch, child: widget.menu),
          const SizedBox(width: 4),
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
                          nameOf: (id) => _state.playerManager.getPlayer(id)?.name ?? id,
                          onFull: widget.onStats == null ? null : () => Stats3D.show(context, tab: StatsTab.economy, resource: type)),
                      detail: type == ResourceType.food
                          ? '+${shortAmount(income)} income, −${shortAmount(upkeep)} upkeep per round'
                          : (perRound[type] ?? 0) > 0
                              ? '+${shortAmount(perRound[type]!)} per round from your buildings'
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
          // On a phone the diplomacy button stands in the column of buttons
          // at the right (the top bar needs the room for the resources).
          if (widget.onDiplomacy != null && !compact) ...[
            _diplomacyChip(),
            const SizedBox(width: 6),
          ],
          if (widget.onReport != null && !compact) ...[
            _chip(
              tooltip: 'Round report',
              onTap: widget.onReport,
              leading: Icons.history,
              child: Text('Report${widget.reportCount == null ? '' : ' ${widget.reportCount}'}',
                  key: const ValueKey('reportChip'), style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 6),
          ],
          // On a phone the resources need the room; with one human player
          // the players panel already shows who plays.
          if (!compact || _state.playerManager.humanPlayerCount > 1) _playerChip(compact),
        ],
      ),
    );
  }

  Widget _fitRow({required bool compact, required Widget child}) => compact
      ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child)
      : SingleChildScrollView(scrollDirection: Axis.horizontal, child: child);

  Widget _diplomacyChip() {
    final me = _state.currentPlayerId;
    final offers = _state.diplomacy.proposals.where((p) => p.to == me).length;
    // Whom I am at war with: shown on the button itself (red rim and dot),
    // so a war is not forgotten once the diplomacy window is closed.
    final enemies = [
      for (final p in _state.playerManager.activePlayers)
        if (p.id != me && !_state.isEliminated(p.id) && DiplomacyRules.atWar(_state, me, p.id)) p.name,
    ];
    final war = enemies.isEmpty ? '' : ' · at war with ${enemies.join(', ')}';
    return _chip(
      tooltip: offers > 0
          ? '${HudStyle.withKey(context, 'Diplomacy', 'D')} · $offers new offers$war'
          : '${HudStyle.withKey(context, 'Diplomacy', 'D')}$war',
      onTap: widget.onDiplomacy,
      leading: Icons.handshake,
      highlight: offers > 0,
      alarm: enemies.isNotEmpty,
      child: offers > 0
          ? Text('$offers', style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800))
          : const SizedBox.shrink(),
    );
  }

  /// Diplomacy as a round button in the column at the right (phone held upright),
  /// with the number of offers waiting and a red dot while at war.
  Widget _diplomacyButton() {
    final me = _state.currentPlayerId;
    final offers = _state.diplomacy.proposals.where((p) => p.to == me).length;
    final enemies = [
      for (final p in _state.playerManager.activePlayers)
        if (p.id != me && !_state.isEliminated(p.id) && DiplomacyRules.atWar(_state, me, p.id)) p.name,
    ];
    final war = enemies.isEmpty ? '' : ' · at war with ${enemies.join(', ')}';
    final tip = offers > 0 ? 'Diplomacy · $offers new offers$war' : 'Diplomacy$war';
    return Stack(clipBehavior: Clip.none, children: [
      HudButton(
        key: const ValueKey('diplomacyButton'),
        icon: Icons.handshake,
        tooltip: tip,
        color: offers > 0 ? HudStyle.gold : null,
        onPressed: widget.onDiplomacy,
      ),
      if (offers > 0 || enemies.isNotEmpty)
        Positioned(
          top: -3,
          right: -3,
          child: IgnorePointer(
            child: Container(
              key: const ValueKey('diplomacyBadge'),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: offers > 0 ? HudStyle.gold : HudStyle.bad,
                shape: offers > 0 ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: offers > 0 ? BorderRadius.circular(9) : null,
                border: Border.all(color: HudStyle.panelSolid, width: 1.5),
              ),
              child: offers > 0
                  ? Text('$offers', style: const TextStyle(color: Color(0xFF241A08), fontSize: 11, fontWeight: FontWeight.w800))
                  : const SizedBox(width: 6, height: 6),
            ),
          ),
        ),
    ]);
  }

  /// [button] with a small count (or a dot) on its rim.
  Widget _badged(Widget button, int? count, {bool dot = false}) {
    if ((count == null || count == 0) && !dot) return button;
    return Stack(clipBehavior: Clip.none, children: [
      button,
      Positioned(
        top: -3,
        right: -3,
        child: IgnorePointer(
          child: Container(
            constraints: BoxConstraints(minWidth: dot ? 12 : 18, minHeight: dot ? 12 : 18),
            padding: EdgeInsets.symmetric(horizontal: dot ? 0 : 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: HudStyle.gold,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: HudStyle.panelSolid, width: 1.5),
            ),
            child: dot
                ? null
                : Text('$count', style: const TextStyle(color: Color(0xFF241A08), fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    ]);
  }

  Widget _playerChip(bool compact) {
    final me = _state.currentPlayerId;
    final player = _state.playerManager.getPlayer(me);
    final human = _state.isCurrentPlayerHuman;
    return _chip(
      tooltip: 'Playing: ${player?.name ?? me}${_state.playerManager.playerCount > 1 ? ' (tap to switch)' : ''}',
      onTap: widget.onSwitchPlayer,
      leading: human ? Icons.person : Icons.computer,
      child: compact
          ? const SizedBox.shrink()
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(player?.name ?? me,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text)),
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
              border: Border.all(
                  color: alarm ? HudStyle.bad : (highlight ? HudStyle.gold : HudStyle.rim),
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

  Widget _scores(bool compact) {
    final me = _state.currentPlayerId;
    final ranking = ScoreService.getPlayerRanking(_state);
    final others = {
      for (final u in _state.units)
        if (u.ownerID != me) u.ownerID,
      for (final b in _state.buildings)
        if (b.ownerID != me) b.ownerID,
    };
    final colors = OwnerColors.of(others);
    if (compact && !_scoresOpen) {
      // On a phone the list stays a small pill until it is opened: the map
      // needs the room more than the scores.
      final rank = ResourceChipFormat.rank(ranking, me, short: true);
      return Semantics(
        button: true,
        label: 'Players',
        child: GestureDetector(
          key: const ValueKey('playersPill'),
          onTap: () => setState(() => _scoresOpen = true),
          child: Container(
            height: HudStyle.touch,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: HudStyle.box(radius: 22),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.emoji_events, size: 16, color: HudStyle.gold),
              const SizedBox(width: 6),
              Text(rank ?? '${ranking.length}',
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(width: 2),
              const Icon(Icons.expand_more, size: 16, color: HudStyle.muted),
            ]),
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: () => setState(() => _scoresOpen = !_scoresOpen),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.topRight,
        child: Container(
          width: _scoresOpen ? 270 : (compact ? 150 : 190),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: HudStyle.box(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.emoji_events, size: 14, color: HudStyle.gold),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text('Players · score · era',
                        style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                  Icon(_scoresOpen ? Icons.expand_less : Icons.expand_more, size: 16, color: HudStyle.muted),
                ],
              ),
              const SizedBox(height: 4),
              for (final entry in ranking)
                _playerRow(entry.key, entry.value, colors.of(entry.key, own: entry.key == me)),
              if (_scoresOpen)
                for (final line in _othersRelations())
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(line,
                        key: ValueKey('others-$line'),
                        style: const TextStyle(color: HudStyle.muted, fontSize: 11),
                        overflow: TextOverflow.ellipsis),
                  ),
              if (_scoresOpen) ...[
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('compareEras'),
                    onPressed: () => setState(() {
                      _compareOpen = true;
                      _scoresOpen = false;
                    }),
                    icon: const Icon(Icons.account_balance, size: 18, color: HudStyle.gold),
                    label: const Text('Compare eras'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HudStyle.text,
                      side: const BorderSide(color: HudStyle.rim),
                      minimumSize: const Size(0, HudStyle.touch),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
              if (_scoresOpen && widget.onStats != null) ...[
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('fullStatistics'),
                    onPressed: widget.onStats,
                    icon: const Icon(Icons.leaderboard_outlined, size: 18, color: HudStyle.gold),
                    label: Text(HudStyle.withKey(context, 'Full statistics', 'S')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HudStyle.text,
                      side: const BorderSide(color: HudStyle.rim),
                      minimumSize: const Size(0, HudStyle.touch),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// How [id] stands to me, as a small symbol before the score: crossed
  /// swords for war, a handshake for a pact, a shield for an alliance;
  /// nothing for plain peace. Shown in the players list, which is always on
  /// screen, so a war or a pact is never only in the diplomacy window.
  Widget? _relationIcon(String id) {
    final status = _state.diplomacy.status(_state.currentPlayerId, id);
    final (IconData icon, Color color, String label) = switch (status) {
      DiplomaticStatus.war => (Icons.sports_kabaddi, HudStyle.bad, 'At war'),
      DiplomaticStatus.pact => (Icons.handshake_outlined, const Color(0xFF3FA7A0), 'Pact'),
      DiplomaticStatus.alliance => (Icons.shield, HudStyle.good, 'Alliance'),
      DiplomaticStatus.peace => (Icons.circle, Colors.transparent, 'Peace'),
    };
    if (status == DiplomaticStatus.peace) return null;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        label: label,
        child: Tooltip(
          message: label,
          child: Icon(icon, key: ValueKey('relation-$id-${status.name}'), size: 13, color: color),
        ),
      ),
    );
  }

  /// The relations among the others that are not plain peace, for the open
  /// players list: "Computer – Computer 2: pact".
  List<String> _othersRelations() {
    final me = _state.currentPlayerId;
    final others = [for (final id in _state.activePlayerIds) if (id != me) id];
    String name(String id) => _state.playerManager.getPlayer(id)?.name ?? id;
    return [
      for (var i = 0; i < others.length; i++)
        for (var j = i + 1; j < others.length; j++)
          if (_state.diplomacy.status(others[i], others[j]) case final st when st != DiplomaticStatus.peace)
            '${name(others[i])} – ${name(others[j])}: ${st.label.toLowerCase()}',
    ];
  }

  Widget _playerRow(String id, int points, Color color) {
    final me = _state.currentPlayerId;
    final name = '${_state.playerManager.getPlayer(id)?.name ?? id}${id == me ? ' (you)' : ''}';
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: HudStyle.text,
                fontSize: 12,
                fontWeight: id == me ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          if (id != me && _relationIcon(id) != null) _relationIcon(id)!,
          // The era of the player and of the rivals one may see.
          if (EraView.markOf(_state, me, id) case final mark?)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                  label: 'Era $mark',
                  child: EraBadge(mark, key: ValueKey('eraMark-$id'), size: 20, filled: id == me)),
            ),
          Text(shortAmount(points),
              style: const TextStyle(color: HudStyle.text, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()])),
        ],
      ),
    );
    if (!_scoresOpen) return row;
    // With fog of war the others' units are counted as far as they are seen;
    // their cities and buildings (the economy) stay known.
    final hidden = _state.fogOfWar && !Vision.sideOf(_state, me).contains(id);
    final seen = hidden ? _sight().sees : null;
    final units = _state.units.where((u) => u.ownerID == id && (seen == null || seen(u.position))).length;
    final buildings = _state.buildings.where((b) => b.ownerID == id);
    final cities = buildings.where((b) => b.type == BuildingType.cityCenter).length;
    final army = _state.units.where((u) => u.ownerID == id && u.isCombatUnit).length;
    // Whether someone else has no settler left is not known in the fog.
    final left = hidden ? null : _state.roundsToTakeCity(id);
    final eliminated = cities == 0 && !_state.units.any((u) => u.ownerID == id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(left: 15, bottom: 4),
          child: Text(
            eliminated
                ? 'Eliminated'
                : hidden
                    ? '$cities ${cities == 1 ? 'city' : 'cities'} · ${buildings.length} ${buildings.length == 1 ? 'building' : 'buildings'}\n$units ${units == 1 ? 'unit' : 'units'} seen'
                    : '$cities ${cities == 1 ? 'city' : 'cities'} · $units ${units == 1 ? 'unit' : 'units'} ($army fighters) · ${buildings.length} ${buildings.length == 1 ? 'building' : 'buildings'}'
                    '${left != null ? '\nNo city, no settler: $left rounds left' : ''}',
            style: TextStyle(color: left != null || eliminated ? HudStyle.bad : HudStyle.muted, fontSize: 11),
          ),
        ),
      ],
    );
  }

  // End turn -----------------------------------------------------------------

  Widget _turnControls() {
    final me = _state.currentPlayerId;
    final hasCity = _state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
    final idle = _idleUnits;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (widget.firstSteps != null) ...[
          widget.firstSteps!,
          const SizedBox(height: 8),
        ],
        if (MediaQuery.sizeOf(context).width < _compactWidth) ...[
          if (widget.onReport != null) ...[
            _badged(
              HudButton(
                  key: const ValueKey('reportButton'),
                  icon: Icons.history,
                  tooltip: 'Round report',
                  onPressed: widget.onReport),
              widget.reportCount,
            ),
            const SizedBox(height: 8),
          ],
          if (widget.onDiplomacy != null) ...[
            _diplomacyButton(),
            const SizedBox(height: 8),
          ],
          _badged(
            HudButton(
                key: const ValueKey('researchColumnButton'),
                icon: Icons.science,
                tooltip: 'Research',
                color: _state.researchOf(_state.currentPlayerId).active.isEmpty ? HudStyle.gold : null,
                onPressed: widget.onResearch),
            null,
            dot: _state.researchOf(_state.currentPlayerId).active.isEmpty,
          ),
          const SizedBox(height: 8),
        ],
        if (widget.onJumpToEnemyHQ != null) ...[
          HudButton(
              icon: Icons.my_location,
              tooltip: 'Opponent capital',
              onPressed: widget.onJumpToEnemyHQ,
              color: HudStyle.bad),
          const SizedBox(height: 8),
        ],
        if (widget.onDefenseView != null) ...[
          HudButton(
              key: const ValueKey('defenseView'),
              icon: widget.defenseView ? Icons.shield : Icons.shield_outlined,
              tooltip: widget.defenseView ? 'Hide tower reach (T)' : 'Show the reach of your towers (T)',
              color: widget.defenseView ? HudStyle.gold : null,
              onPressed: widget.onDefenseView),
          const SizedBox(height: 8),
        ],
        HudButton(
            icon: Icons.location_city,
            tooltip: 'My first city (C)',
            onPressed: hasCity ? widget.onJumpToFirstCity : null),
        const SizedBox(height: 12),
        if (widget.needs case final needs?)
          _EndTurnButton(
            turn: _state.turn,
            onPressed: _endTurn,
            busy: widget.turnBusy,
            idle: _state.isCurrentPlayerHuman && !_state.isGameOver ? needs : 0,
            onIdle: widget.onNeeds,
            needs: true,
            over: _state.isGameOver,
          )
        else
          _EndTurnButton(
            turn: _state.turn,
            onPressed: _endTurn,
            busy: widget.turnBusy,
            idle: _state.isGameOver ? 0 : idle.length,
            onIdle: widget.onFocusUnit == null ? null : _focusNextUnit,
            over: _state.isGameOver,
          ),
      ],
    );
  }

  // Bottom -------------------------------------------------------------------

  Widget _bottom(Size size) {
    final Widget child;
    if (_hasSelection) {
      final unit = _sel.selectedUnit;
      final odds = _combatOdds;
      final actions = ConstrainedBox(
        key: const ValueKey('actions'),
        // A panel that keeps its buttons in view may take a little more: the
        // map shows what it lays out above it.
        constraints: BoxConstraints(
            maxWidth: 760,
            // While a verdict is shown on a phone held sideways the unit's panel is short
            // (it scrolls) so that the map stays in view above both.
            maxHeight: odds.isNotEmpty && MediaQuery.sizeOf(context).height < 560
                ? MediaQuery.sizeOf(context).height * 0.27
                : widget.actions is ScrollsItself
                    ? MediaQuery.sizeOf(context).height * 0.46
                    : size.height * 0.5),
        child: widget.actions is ScrollsItself ? widget.actions : SingleChildScrollView(child: widget.actions),
      );
      child = odds.isEmpty
          ? actions
          : Column(
              key: const ValueKey('combat'),
              mainAxisSize: MainAxisSize.min,
              children: [
                CombatVerdictCard(state: _state, attacker: unit!, odds: odds, onLookAt: widget.onLookAt, onAttack: widget.onAttack, onTarget: widget.onTarget),
                const SizedBox(height: 8),
                actions,
              ],
            );
    } else if (_needsFirstCity) {
      child = HudPanel(
        key: const ValueKey('hint'),
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Flexible(
              child: Text('Found your first city with your settler.', style: TextStyle(color: HudStyle.text)),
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
              label: const Text('Find settler', style: TextStyle(fontWeight: FontWeight.w700)),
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
    final name = type.name[0].toUpperCase() + type.name.substring(1);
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

  const _EndTurnButton(
      {required this.turn,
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
  /// Three slow pulses; it stops by itself so nothing keeps animating.
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void initState() {
    super.initState();
    if (widget.idle == 0) _pulse.forward();
  }

  @override
  void didUpdateWidget(_EndTurnButton old) {
    super.didUpdateWidget(old);
    if (widget.idle == 0 && (old.idle > 0 || old.turn != widget.turn)) {
      _pulse.forward(from: 0);
    } else if (widget.idle > 0) {
      _pulse.reset();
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
    final button = Tooltip(
      message: over ? 'Results of the game' : 'End round ${widget.turn} (Enter)',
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
                  width: 82,
                  height: 82,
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
              child: widget.busy
                  ? const Column(
                      key: ValueKey('turnBusy'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 3, color: HudStyle.gold)),
                        SizedBox(height: 4),
                        Text('PLAYING…',
                            style: TextStyle(
                                color: HudStyle.text, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
                      ],
                    )
                  : over
                  ? const Column(
                      key: ValueKey('resultsButton'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.emoji_events, color: Color(0xFF241A08), size: 28),
                        Text('RESULTS',
                            style: TextStyle(
                                color: Color(0xFF241A08), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.skip_next_rounded, color: HudStyle.gold, size: 28),
                        const Text('END TURN',
                            style: TextStyle(
                                color: HudStyle.text, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                        Text('Round ${widget.turn}',
                            style: const TextStyle(
                                color: Color(0xFFB8C0CC), fontSize: 10.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
    // The badge sits on the rim, inside the area that takes taps.
    if (widget.idle == 0) return Padding(padding: const EdgeInsets.only(left: 8, top: 8), child: button);
    return Stack(children: [
      Padding(padding: const EdgeInsets.only(left: 8, top: 8), child: button),
      Positioned(
        left: 0,
        top: 0,
        child: Tooltip(
          message: widget.needs
              ? '${widget.idle} ${widget.idle == 1 ? 'thing needs' : 'things need'} you (tap: army overview, N: next)'
              : '${widget.idle} ${widget.idle == 1 ? 'unit has' : 'units have'} not moved yet'
                  '${widget.onIdle != null ? ' (tap or N: next)' : ''}',
          child: GestureDetector(
            key: Key(widget.needs ? 'needsYou' : 'idleUnits'),
            onTap: widget.onIdle,
            behavior: HitTestBehavior.opaque,
            // A finger-sized area: the small badge and a margin toward the button.
            child: Padding(
              padding: const EdgeInsets.only(right: 10, bottom: 10),
              child: Container(
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF2A3546),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: HudStyle.gold, width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 6)],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(widget.needs ? Icons.priority_high : Icons.directions_walk, size: 13, color: HudStyle.gold),
                  Text('${widget.idle}',
                      style: const TextStyle(color: HudStyle.text, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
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
          Text('ROUND ${widget.round}',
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
    // running trade deals are part of it (see [IncomeRules]).
    return IncomeRules.netPerRound(state, playerId);
  }

  /// The rank chip: "#1 of 3", or "#1 · tied" when others have as many
  /// points (a tie shares the better place). Null when [me] is not ranked.
  static String? rank(List<MapEntry<String, int>> ranking, String me, {bool short = false}) {
    final mine = ranking.where((e) => e.key == me).firstOrNull;
    if (mine == null) return null;
    final place = 1 + ranking.where((e) => e.value > mine.value).length;
    final tied = ranking.any((e) => e.key != me && e.value == mine.value);
    if (tied) return short ? '#$place · tied' : '#$place of ${ranking.length} · tied';
    return '#$place of ${ranking.length}';
  }
}
