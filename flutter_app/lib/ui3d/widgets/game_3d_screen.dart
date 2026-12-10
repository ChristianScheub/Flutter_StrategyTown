// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/settings_service.dart';
import '../../widgets/game_map.dart' show GameMapController;
import '../../widgets/mini_map.dart';
import '../../widgets/new_game_dialog.dart';
import '../../widgets/resource_panel.dart';
import '../../widgets/turn_info_panel.dart';
import '../../widgets/unified_action_panel.dart';
import 'game_map_3d.dart';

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
  final ExploredArea _explored = ExploredArea();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(gameControllerProvider).getAllPlayerIds().isEmpty) _newGame(cancellable: false);
    });
  }

  /// Remembers what the current player has seen (as the normal screen does).
  void _trackExplored(GameState? before, GameState next) {
    if (before == null ||
        next.turn < before.turn ||
        next.currentPlayerId != before.currentPlayerId ||
        next.playerManager.playerIds.length != before.playerManager.playerIds.length) {
      _explored.clear();
    }
    _explored.see(next, next.currentPlayerId);
  }

  Future<void> _newGame({bool cancellable = true}) async {
    final saved = await SettingsService.loadGameSetup();
    if (!mounted) return;
    final setup = await NewGameDialog.show(context, saved, cancellable: cancellable);
    if (setup == null || !mounted) return;
    await SettingsService.saveGameSetup(setup);
    ref.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup);
    final state = ref.read(gameStateProvider);
    final mine = state.units.where((u) => u.ownerID == state.currentPlayerId).firstOrNull;
    _mapController.setZoom?.call(setup.mapSize.initialZoom);
    if (mine != null) _mapController.jumpToPosition?.call(mine.position);
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameStateProvider);
    final selection = ref.watch(resolvedSelectionProvider);
    ref.listen<GameState>(gameStateProvider, _trackExplored);
    if (_explored.count == 0 && gameState.playerManager.playerIds.isNotEmpty) {
      _explored.see(gameState, gameState.currentPlayerId);
    }
    final me = gameState.currentPlayerId;
    final controller = ref.read(gameControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: ResourcePanel(
                    resources: gameState.getPlayerResources(me),
                    playerName: gameState.playerManager.getPlayer(me)?.name,
                    playerId: me,
                    foodIncome: UpkeepRules.foodIncome(gameState, me),
                    foodUpkeep: UpkeepRules.upkeepOf(gameState, me),
                  ),
                ),
                IconButton(
                  tooltip: 'New game',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _newGame,
                ),
              ],
            ),
            Expanded(
              child: Stack(
                children: [
                  GameMap3D(
                    controller: _mapController,
                    map: gameState.map,
                    units: gameState.units.where((u) => u.ownerID == me).toList(),
                    buildings: gameState.buildings.where((b) => b.ownerID == me).toList(),
                    cameraPosition: gameState.cameraPosition,
                    explored: _explored,
                    selectedUnitId: selection.selectedUnitId,
                    selectedBuildingId: selection.selectedBuildingId,
                    selectedTilePosition: selection.selectedTilePosition,
                    validMovePositions: selection.selectedUnit != null
                        ? MovementRules.validMoves(gameState, selection.selectedUnit!)
                        : [],
                    mines: gameState.visibleMines(me).keys.map(GameState.mineKeyPosition).toList(),
                    onTileTap: (p) => ref.read(gameControllerProvider).selectTile(p),
                    onUnitTap: (id) => ref.read(gameControllerProvider).selectUnit(id),
                    onBuildingTap: (id) => ref.read(gameControllerProvider).selectBuilding(id),
                    enemyUnits: gameState.units.where((u) => u.ownerID != me).toList(),
                    enemyBuildings: gameState.buildings.where((b) => b.ownerID != me).toList(),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: TurnInfoPanel(
                      gameState: gameState,
                      turn: gameState.turn,
                      onNextTurn: () async {
                        if (!gameState.isGameOver) ref.read(gameControllerProvider).endTurn();
                      },
                      onJumpToFirstCity: () => ref.read(gameControllerProvider).jumpToFirstCity(),
                      onJumpToEnemyHQ:
                          gameState.buildings.any((b) => b.type == BuildingType.cityCenter && b.ownerID != me)
                              ? () => ref.read(gameControllerProvider).jumpToEnemyHeadquarters()
                              : null,
                    ),
                  ),
                ],
              ),
            ),
            ActionPanel(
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
              onBuildOnWater: controller.buildOnWater,
              onExchange: controller.exchange,
              onStartResearch: controller.startResearch,
              onRepairWall: controller.repairWall,
              onJumpToFirstSettler: controller.jumpToFirstSettler,
            ),
          ],
        ),
      ),
    );
  }
}
