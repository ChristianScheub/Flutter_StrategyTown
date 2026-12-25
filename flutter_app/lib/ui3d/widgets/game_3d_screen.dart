// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import '../render/building_eras.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../providers/scenario_providers.dart';
import '../../widgets/map_controller.dart';
import '../../widgets/explored_area.dart';
import '../../screens/start/game_setup_screen.dart';
import '../../widgets/unified_action_panel.dart';
import '../hud/action_panel_3d.dart';
import '../hud/combat_3d.dart' show CombatPreview;
import '../hud/diplomacy_3d.dart';
import '../hud/game_hud_3d.dart';
import '../hud/nuclear_launch_dialog.dart';
import '../hud/hud_nav.dart' show MoreMenuData;
import '../hud/game_over_3d.dart';
import '../hud/hud_style.dart';
import '../hud/stats_3d.dart';
import '../hud/world_overview.dart';
import '../hud/tech_tree_3d.dart';
import '../render/scene_painter.dart' show OwnerColors, PlacementGhost;
import '../../services/blueprint/blueprint_runner.dart';
import '../blueprint/blueprint_ui.dart';
import 'game_map_3d.dart';
import '../../widgets/demolish_confirm.dart';
import '../../widgets/ai_level_label.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../hud/allies.dart';
import '../hud/game_end_view.dart' show endViewer;

/// A lean game screen around the 3D map, started by `main_3d.dart` to try
/// the map without touching the real game screen. It reads the game through
/// the same providers and sends commands through the same controller calls
/// as the normal screen; menus beyond "new game" are left to the normal one.
class Game3DScreen extends ConsumerStatefulWidget {
  const Game3DScreen({super.key});

  @override
  ConsumerState<Game3DScreen> createState() => _Game3DScreenState();
}

class _Game3DScreenState extends ConsumerState<Game3DScreen> {
  final GameMapController _mapController = GameMapController();
  late final StateController<MapJumpTarget?> _jumpTarget;

  /// The building a pressed or hovered build button would put down.
  final ValueNotifier<PlacementGhost?> _ghost = ValueNotifier(null);
  final ExploredArea _explored = ExploredArea();

  /// The blueprint mode and what the map shows of blueprints.
  late final BlueprintUi _blueprint = BlueprintUi(runner: () => ref.read(blueprintProvider));

  /// Below the dark theme, for dialogs.
  BuildContext? _hudContext;

  @override
  void dispose() {
    final holder = _jumpTarget, mine = _mapController;
    Future.microtask(() {
      if (holder.mounted && identical(holder.state, mine)) holder.state = null;
    });
    _ghost.dispose();
    _blueprint.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _blueprint.addListener(_onBlueprint);
    _jumpTarget = ref.read(mapJumpTargetProvider.notifier);
    ref.read(blueprintProvider).onNotices = (notices) {
      if (mounted) showBlueprintNotices(_hudContext ?? context, notices);
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpTarget.state = _mapController;
      if (ref.read(gameControllerProvider).getAllPlayerIds().isEmpty) _newGame(cancellable: false);
    });
  }

  void _onBlueprint() {
    if (mounted) setState(() {});
  }

  /// Remembers what the current player has seen (as the normal screen does): another player starts the picture again.
  void _trackExplored(GameState? before, GameState next) {
    if (before != null && next.currentPlayerId != before.currentPlayerId) _explored.clear();
    _seeNow(next);
  }

  /// A game that enters (a start, a load) starts the picture again.
  void _onNewGame(GameState game) {
    _explored.clear();
    _blueprint.discard();
    ref.read(blueprintProvider).enterGame(ref.read(gameGenerationProvider), null);
    _seeNow(game);
  }

  void _seeNow(GameState game) {
    _explored.see(game, game.currentPlayerId);
    _explored.showWorld(game);
  }

  Future<void> _newGame({bool cancellable = true}) async {
    final hud = _hudContext;
    final choice = await GameSetupScreen.ask(hud != null && hud.mounted ? hud : context, Scenario.free, cancellable: cancellable);
    if (choice == null || !mounted) return;
    final setup = choice.setup;
    if (!ref.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup, drawn: choice.drawn, endless: choice.endless, leaderName: leaderNameOf)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(choice.drawn == null ? 'start:scenarioNotStarted' : 'editor:notStarted'))));
      if (!cancellable) return _newGame(cancellable: false);
      return;
    }
    final state = ref.read(gameStateProvider);
    final mine = state.units.where((u) => u.ownerID == state.currentPlayerId).firstOrNull;
    _mapController.setZoom?.call(1.0); // the close view, not the zoom of the game before
    if (mine != null) _mapController.jumpToPosition?.call(mine.position);
  }

  void _message(String text) {
    final hud = _hudContext;
    showBlueprintNotices(hud != null && hud.mounted ? hud : context, [BlueprintNotice('', text)]);
  }

  void _showGameOver(GameState state) {
    final hud = _hudContext;
    final end = GameOverText.of(state);
    GameOver3D.show(hud != null && hud.mounted ? hud : context,
        victory: end.victory, title: end.title, text: end.text, onNewGame: _newGame);
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameStateProvider);
    final selection = ref.watch(resolvedSelectionProvider);
    final factions = ref.watch(factionViewProvider);
    OwnerColors.assigned = Allies.colours(gameState, endViewer(gameState), factions?.playerColours ?? const {});
    ref.listen<int>(gameGenerationProvider, (_, _) => _onNewGame(ref.read(gameStateProvider)));
    ref.listen<GameState>(gameStateProvider, (before, next) {
      _trackExplored(before, next);
      ref.read(blueprintProvider).observe(before, next);
      if (next.isGameOver && !(before?.isGameOver ?? false)) _showGameOver(next);
    });
    if (_explored.count == 0 && gameState.playerManager.playerIds.isNotEmpty) {
      _explored.see(gameState, gameState.currentPlayerId);
      _explored.showWorld(gameState);
    }
    final me = gameState.currentPlayerId;
    final concealed = StealthRules.concealedFrom(gameState, Vision.sideOf(gameState, me));
    final controller = ref.read(gameControllerProvider);
    // The selected architect tears down its building once it is confirmed.
    void demolish() => DemolishConfirm.run(context, gameState, selection.selectedUnit?.id, controller.demolish);
    ref.watch(blueprintProvider);
    _blueprint
      ..onMessage = _message
      ..sync(gameState, selection.selectedUnitId);
    final planSheet = _blueprint.dock();

    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF0B1016),
        body: Builder(builder: (hudContext) {
          _hudContext = hudContext;
          return GameHud3D(
            gameState: gameState,
            selection: selection,
            map: GameMap3D(
              eras: BuildingEras.current = BuildingEras.of(gameState),
              controller: _mapController,
              map: gameState.map,
              units: gameState.units.where((u) => u.ownerID == me).toList(),
              buildings: gameState.buildings.where((b) => b.ownerID == me).toList(),
              cameraPosition: gameState.cameraPosition,
              explored: _explored,
              onOverview: () => WorldOverview.show(_hudContext ?? context, gameState, gameState, _explored,
                  factions: factions),
              factions: factions,
              selectedUnitId: selection.selectedUnitId,
              selectedBuildingId: selection.selectedBuildingId,
              selectedTilePosition: selection.selectedTilePosition,
              validMovePositions:
                  selection.selectedUnit != null ? MovementRules.validMoves(gameState, selection.selectedUnit!) : [],
              mines: gameState.visibleMines(me).keys.map(GameState.mineKeyPosition).toList(),
              onTileTap: (p) async {
                final unit = selection.selectedUnit;
                if (unit == null || !unit.spec.nuclearBlast ||
                    !CombatRules.canAttack(gameState, unit, p)) {
                  controller.selectTile(p);
                  return;
                }
                final confirmed = await NuclearLaunchDialog.show(
                    hudContext, p);
                if (!mounted || !confirmed) return;
                final now = ref.read(gameStateProvider);
                if (now.currentPlayerId == unit.ownerID && now.turn == gameState.turn) {
                  controller.attackTarget(unit.id, p);
                }
              },
              onUnitTap: (id) => ref.read(gameControllerProvider).selectUnit(id),
              onBuildingTap: (id) => ref.read(gameControllerProvider).selectBuilding(id),
              enemyUnits: [
                // A unit that the player's side has not found is not drawn (6.2.2 rule 7).
                for (final u in gameState.units)
                  if (u.ownerID != me && !concealed.contains(u.id)) u,
              ],
              enemyBuildings: gameState.buildings.where((b) => b.ownerID != me).toList(),
              controlsInsets: GameHud3D.mapInsetsFor(context, gameState),
              showPosition: false,
              ghost: _ghost,
              wallPlan: _blueprint.view,
              planInput: _blueprint.input,
              frame: _blueprint.frame,
              attackTargets:
                  selection.selectedUnit == null ? const {} : CombatPreview.targets(gameState, selection.selectedUnit!),
            ),

            moreMenu: MoreMenuData(
              onAction: (key) {
                if (key == 'new_game') _newGame();
              },
              limited: true,
              canLeaveToMenu: false,
              defenseView: false,
              onDefenseView: null,
              onWorldMap: () {},
              onJumpToFirstCity: controller.jumpToFirstCity,
              onJumpToSettler: controller.jumpToFirstSettler,
              onJumpToEnemyHQ: null,
              onReport: null,
              reportCount: null,
              onNeeds: null,
              needs: 0,
            ),
            actions: planSheet ??
                ActionPanel3D(
                  gameState: gameState,
                  selection: selection,
                  details: ActionPanel(
                    gameState: gameState,
                    selection: selection,
                    onFoundCity: controller.foundCity,
                    onBuildingSelect: controller.selectBuildingToBuild,
                    onUnitSelect: controller.selectUnitToTrain,
                    onBuild: controller.buildBuildingAtPosition,
                    onTrain: controller.trainUnitGeneric,
                    onHarvest: controller.harvestResource,
                    onClearSelection: controller.clearSelection,
                    onBuildFarm: controller.buildFarm,
                    onBuildLumberCamp: controller.buildLumberCamp,
                    onBuildMine: controller.buildMine,
                    onBuildBarracks: controller.buildBarracks,
                    onBuildDefensiveTower: controller.buildDefensiveTower,
                    onBuildWall: controller.buildWall,
                    onUpgradeBuilding: controller.upgradeBuilding,
                    onBuildSpecial: controller.buildSelected,
                    onLayMine: controller.layMine,
                    onDemolish: demolish,
                    onBuildOnWater: controller.buildOnWater,
                    onExchange: controller.exchange,
                    onStartResearch: controller.startResearch,
                    onRepairWall: controller.repairWall,
                    onJumpToFirstSettler: controller.jumpToFirstSettler,
                  ),
                  onFoundCity: () => controller.foundCity(),
                  onHarvest: () => controller.harvestResource(),
                  onBuild: (type) => controller.buildSelected(type),
                  onTrain: (type) => controller.trainUnitGeneric(type),
                  onUpgrade: () => controller.upgradeBuilding(),
                  onUpgradeUnit: (id) => controller.dispatch(UpgradeUnit(gameState.currentPlayerId, id)),
                  onRepairWall: () => controller.repairWall(),
                  onLayMine: () => controller.layMine(),
                  onDemolish: demolish,
                  aiLevelOf: (id) => AiLevelLabel.of(ref, gameState, id),
                  onClose: controller.clearSelection,
                  preview: _ghost,
                  extra: _blueprint.cardFor(gameState, selection.selectedUnit, stopped: false, onResumeAll: () {}),
                ),
            turnBusy: ref.watch(turnRunningProvider),
            onEndTurn: () {
              if (gameState.isGameOver) {
                _showGameOver(gameState);
              } else {
                controller.endTurnAsync();
              }
            },
            onJumpToFirstCity: controller.jumpToFirstCity,
            onJumpToSettler: controller.jumpToFirstSettler,
            onResearch: () => TechTree3D.show(hudContext),
            onDiplomacy: () => Diplomacy3D.show(hudContext),
            onStats: () => Stats3D.show(hudContext),
            onSwitchPlayer: controller.switchToNextPlayer,
            onClearSelection: controller.clearSelection,
            onFocusUnit: (unit) {
              controller.selectUnit(unit.id);
              _mapController.jumpToPosition?.call(unit.position);
            },
            onLookAt: (p) => _mapController.jumpToPosition?.call(p),
          );
        }),
      ),
    );
  }
}
