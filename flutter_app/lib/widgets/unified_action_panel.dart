import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'building_level_text.dart';
import 'upgrade_payback_view.dart';
import 'demolish_confirm.dart';
import 'market_panel.dart';
import '../utils/amounts.dart';
import '../l10n/app_texts.dart';
import '../l10n/engine_labels.dart';

class ActionPanel extends StatelessWidget {
  final GameState gameState;
  final ResolvedSelection selection;
  final VoidCallback onFoundCity;
  final Function(BuildingType) onBuildingSelect;
  final Function(UnitType) onUnitSelect;
  final Function(Position) onBuild;
  final Function(UnitType) onTrain;
  final VoidCallback onHarvest;
  final VoidCallback onClearSelection;
  final VoidCallback onBuildFarm;
  final VoidCallback onBuildLumberCamp;
  final VoidCallback onBuildMine;
  final VoidCallback onBuildBarracks;
  final VoidCallback onBuildDefensiveTower;  // New callback
  final VoidCallback onBuildWall;            // New callback
  final VoidCallback onUpgradeBuilding;
  final VoidCallback onRepairWall;
  final void Function(BuildingType type) onBuildSpecial;
  final void Function(String techId) onStartResearch;
  final VoidCallback onLayMine;

  /// An architect tears down the own building it stands on (the screen asks
  /// first); null: no such button.
  final VoidCallback? onDemolish;
  final void Function(BuildingType type, Position target) onBuildOnWater;
  final void Function(String marketId, ResourceType from, ResourceType to, int amount) onExchange;

  /// More for a selected unit, shown after its actions (the auto-harvest
  /// switch); null: nothing more.
  final Widget? Function(Unit unit)? unitExtra;
  final VoidCallback onJumpToFirstSettler;   // New callback for settler navigation

  /// Shown inside the 3D map's panel (its "Details"): that panel has its own
  /// close button, "Found city", "Send to…" and auto-harvest, so they are not
  /// repeated here.
  final bool embedded;

  const ActionPanel({
    super.key,
    required this.gameState,
    required this.selection,
    required this.onFoundCity,
    required this.onBuildingSelect,
    required this.onUnitSelect,
    required this.onBuild,
    required this.onTrain,
    required this.onHarvest,
    required this.onClearSelection,
    required this.onBuildFarm,
    required this.onBuildLumberCamp,
    required this.onBuildMine,
    required this.onBuildBarracks,
    required this.onBuildDefensiveTower,  // New callback
    required this.onBuildWall,            // New callback  
    required this.onUpgradeBuilding,
    required this.onRepairWall,
    required this.onBuildSpecial,
    required this.onStartResearch,
    required this.onLayMine,
    required this.onBuildOnWater,
    required this.onExchange,
    required this.onJumpToFirstSettler,   // New callback for settler navigation
    this.unitExtra,
    this.onDemolish,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _getActionPanelTitle(context),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (!embedded &&
                  (selection.selectedUnitId != null ||
                      selection.selectedBuildingId != null ||
                      selection.selectedTilePosition != null))
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: onClearSelection,
                ),
            ],
          ),
          const SizedBox(height: 8),
          _buildActionContent(context),
        ],
      ),
    );
  }

  String _getActionPanelTitle(BuildContext context) {
    if (selection.selectedUnitId != null) {
      final unit = selection.selectedUnit!;
      return context.t('unifiedActionPanel:selectedUnit', args: {'name': unit.displayName, 'left': unit.actionsLeft, 'max': unit.maxActions});
    } else if (selection.selectedBuildingId != null) {
      final building = selection.selectedBuilding!;
      return context.t('unifiedActionPanel:selectedBuilding', args: {'name': building.displayName, 'level': building.level});
    } else if (selection.selectedTilePosition != null) {
      final tile = selection.selectedTile!;
      return context.t('unifiedActionPanel:selectedTile', args: {'x': tile.position.x, 'y': tile.position.y});
    } else if (selection.buildingToBuild != null) {
      return context.t('unifiedActionPanel:building', args: {'name': BuildingSpecs.of(selection.buildingToBuild!).name});
    } else {
      return context.t('unifiedActionPanel:actions');
    }
  }

  Widget _buildActionContent(BuildContext context) {
    if (selection.selectedUnitId != null) {
      return _buildUnitActions(context);
    } else if (selection.selectedBuildingId != null) {
      return _buildBuildingActions(context);
    } else if (selection.selectedTilePosition != null) {
      return _buildTileActions(context);
    } else if (selection.buildingToBuild != null) {
      return _buildBuildingPlacementInfo(context);
    } else {
      return _buildGeneralActions(context);
    }
  }

  Widget _buildUnitActions(BuildContext context) {
    final unit = selection.selectedUnit!;
    final actions = <Widget>[];

    // What the unit eats every round
    final upkeep = (unit.spec.upkeep *
            ResearchRules.upkeepFactor(gameState, unit.ownerID))
        .toStringAsFixed(unit.spec.upkeep == 0 ? 0 : 1);
    actions.add(Text(context.t('unifiedActionPanel:upkeep', args: {'upkeep': upkeep}),
        style: TextStyle(fontSize: 12, color: Colors.grey.shade700)));

    // Display combat stats if the unit is a combat unit
    if (unit.isCombatUnit) {
      actions.add(
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('unifiedActionPanel:combatStats'), style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold
                )),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.favorite, color: Colors.red, size: 16),
                    const SizedBox(width: 4),
                    Text(context.t('unifiedActionPanel:hpValue', args: {'current': unit.currentHealth, 'max': unit.maxHealth})),
                    const SizedBox(width: 12),
                    Icon(Icons.local_fire_department, color: Colors.orange, size: 16),
                    const SizedBox(width: 4),
                    Text(context.t('unifiedActionPanel:atkValue', args: {'value': unit.attackValue})),
                    const SizedBox(width: 12),
                    Icon(Icons.shield, color: Colors.blue, size: 16),
                    const SizedBox(width: 4),
                    Text(context.t('unifiedActionPanel:defValue', args: {'value': unit.defenseValue})),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Aircraft: how far it may stray from its airfield
    if (unit.isAir && unit.spec.fuel > 0) {
      final base = AirRules.nearestBase(gameState, unit);
      final away = AirRules.distanceToAirfield(gameState, unit);
      final ok = AirRules.inFuelRange(gameState, unit);
      // Upgraded airfields reach farther: what is left of the range.
      final slack = AirRules.fuelSlack(gameState, unit) ?? 0;
      actions.add(Card(
        color: ok ? null : Colors.red.shade50,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            base != null
                ? context.t('unifiedActionPanel:fuelAirbase', args: {'base': airBaseText(base), 'range': unit.spec.fuel, 'slack': slack})
                : away == null
                ? context.t('unifiedActionPanel:fuelNoAirfield')
                : context.t('unifiedActionPanel:fuelRange', args: {'range': unit.spec.fuel, 'away': away}) +
                    (ok ? context.t('unifiedActionPanel:fuelMore', count: slack) : context.t('unifiedActionPanel:fuelOut')),
            style: TextStyle(fontSize: 12, color: ok ? null : Colors.red.shade900),
          ),
        ),
      ));
    }

    // A boat or plane that carries land units
    final capacity = NavalRules.capacity(unit.type);
    if (capacity > 0) {
      final onBoard = NavalRules.cargoOf(gameState, unit.id);
      if (unit.spec.runway) {
        actions.add(Text(NavalRules.runwayMissing(gameState, unit)
            ? context.t('unifiedActionPanel:needsAirfield')
            : context.t('unifiedActionPanel:runwayNeeded')));
      }
      actions.add(Card(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('unifiedActionPanel:cargo', args: {'have': onBoard.length, 'max': capacity}),
                  style: Theme.of(context).textTheme.titleSmall),
              Text(
                onBoard.isEmpty
                    ? context.t('unifiedActionPanel:boardHint')
                    : context.t('unifiedActionPanel:unloadHint', args: {'units': onBoard.map((u) => _getUnitName(u.type)).join(', ')}),
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ));
    }
    // Architect on an own building: tear it down.
    final demolish = onDemolish;
    final target = demolish == null
        ? null
        : BuildRules.buildingToDemolish(gameState, gameState.currentPlayerId, unit.id);
    if (!embedded && demolish != null && target != null) {
      final why = DemolishConfirm.blocked(BuildRules.demolish(gameState, gameState.currentPlayerId, unit.id).error);
      actions.add(Tooltip(
        message: why ?? context.t('unifiedActionPanel:demolishTip'),
        child: ElevatedButton.icon(
          key: const ValueKey('demolish'),
          onPressed: why == null ? demolish : null,
          style: ElevatedButton.styleFrom(foregroundColor: Colors.red.shade800),
          icon: const Icon(Icons.delete_forever),
          label: Text(why == null ? DemolishConfirm.label(target) : '${DemolishConfirm.label(target)}\n($why)',
              textAlign: TextAlign.center),
        ),
      ));
    }
    // Minelayer: mines and sea barriers. Architect: dams.
    if (!embedded && unit.type == UnitType.minelayer) {
      actions.add(ElevatedButton.icon(
        onPressed: unit.canAct ? onLayMine : null,
        icon: const Text('💥'),
        label: Text(
            context.t('unifiedActionPanel:layMine', args: {'cost': EngineeringRules.mineCost.entries.map((e) => '${shortCost(e.value)} ${_getResourceEmoji(e.key)}').join(' ')}),
            textAlign: TextAlign.center),
      ));
    }
    final waterBuild = switch (unit.type) {
      UnitType.minelayer => BuildingType.wall,
      UnitType.architect => BuildingType.dam,
      _ => null,
    };
    // Under the 3D cards ([embedded]) buildings are built from the cards only.
    if (!embedded &&
        waterBuild != null &&
        gameState.researchOf(unit.ownerID).completed.contains(
            waterBuild == BuildingType.wall ? 'harbour_defences' : 'hydraulics')) {
      const dirs = {'⬆': (0, -1), '⬇': (0, 1), '⬅': (-1, 0), '➡': (1, 0)};
      final cost = ResearchRules.buildCost(gameState, unit.ownerID, waterBuild)
          .entries
          .map((e) => '${shortCost(e.value)} ${_getResourceEmoji(e.key)}')
          .join(' ');
      for (final d in dirs.entries) {
        final target = Position(x: unit.position.x + d.value.$1, y: unit.position.y + d.value.$2);
        final free = gameState.map.getTile(target).type == TileType.water &&
            !gameState.buildings.any((b) => b.position == target) &&
            !gameState.units.any((u) => u.position == target);
        if (!free) continue;
        actions.add(ElevatedButton(
          onPressed: unit.actionsLeft >= EngineeringRules.waterActionCost(waterBuild)
              ? () => onBuildOnWater(waterBuild, target)
              : null,
          child: Text(
              waterBuild == BuildingType.dam
              ? context.t('unifiedActionPanel:damBuild', args: {'dir': d.key, 'cost': cost})
              : context.t('unifiedActionPanel:seaBarrierBuild', args: {'dir': d.key, 'cost': cost}),
              textAlign: TextAlign.center),
        ));
      }
    }
    if (gameState.isEmbarked(unit.id)) {
      actions.add(Text(context.t('unifiedActionPanel:onBoardBoat')));
    }

    // Settler action - found city
    if (unit is SettlerCapable && !embedded) {
      final settlerUnit = unit as SettlerCapable;
      if (settlerUnit.canFoundCity()) {
        actions.add(
          ElevatedButton.icon(
            onPressed: onFoundCity,
            icon: const Text('🏛️'),
            label: Text(context.t('unifiedActionPanel:foundCity')),
          ),
        );
      }
    }
    
    // Farmer action - build farm on grass
    if (!embedded && unit is BuilderUnit && unit.type == UnitType.farmer) {
      final builderUnit = unit as BuilderUnit;
      // Check if the tile under the unit is suitable for a farm
      final farmTile = gameState.map.getTile(unit.position);
      if (builderUnit.canBuild(BuildingType.farm, farmTile)) {
        final farmCost = baseBuildingCosts[BuildingType.farm] ?? {};
        final hasEnoughResources = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(farmCost);
        
        // Build cost display in a consistent format
        final costText = farmCost.entries.map((e) => 
          '${shortCost(e.value)} ${_getResourceEmoji(e.key)}'
        ).join(' ');
        
        actions.add(
          ElevatedButton.icon(
            onPressed: hasEnoughResources ? onBuildFarm : null,
            icon: const Text('🌾'),
            label: Text(context.t('unifiedActionPanel:buildFarm', args: {'cost': costText}), textAlign: TextAlign.center),
          ),
        );
      }
    }
    
    // Lumberjack action - build lumber camp in forests
    if (!embedded && unit is BuilderUnit && unit.type == UnitType.lumberjack) {
      final builderUnit = unit as BuilderUnit;
      // Check if the tile under the unit is suitable for a lumber camp
      final lumberTile = gameState.map.getTile(unit.position);
      if (builderUnit.canBuild(BuildingType.lumberCamp, lumberTile)) {
        final lumberCampCost = baseBuildingCosts[BuildingType.lumberCamp] ?? {};
        final hasEnoughResources = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(lumberCampCost);
        
        // Build cost display in a consistent format
        final costText = lumberCampCost.entries.map((e) => 
          '${shortCost(e.value)} ${_getResourceEmoji(e.key)}'
        ).join(' ');
        
        actions.add(
          ElevatedButton.icon(
            onPressed: hasEnoughResources ? onBuildLumberCamp : null,
            icon: const Text('🪓'),
            label: Text(context.t('unifiedActionPanel:buildLumberCamp', args: {'cost': costText}), textAlign: TextAlign.center),
          ),
        );
      }
    }
    
    // Miner action - build mine on stone/iron resources
    if (!embedded && unit is BuilderUnit && unit.type == UnitType.miner) {
      final builderUnit = unit as BuilderUnit;
      // Check if the tile under the unit is suitable for a mine
      final mineTile = gameState.map.getTile(unit.position);
      if (builderUnit.canBuild(BuildingType.mine, mineTile)) {
        final mineCost = baseBuildingCosts[BuildingType.mine] ?? {};
        final hasEnoughResources = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(mineCost);
        
        // Build cost display in a consistent format
        final costText = mineCost.entries.map((e) => 
          '${shortCost(e.value)} ${_getResourceEmoji(e.key)}'
        ).join(' ');
        
        actions.add(
          ElevatedButton.icon(
            onPressed: hasEnoughResources ? onBuildMine : null,
            icon: const Text('⛏️'),
            label: Text(context.t('unifiedActionPanel:buildMine', args: {'cost': costText}), textAlign: TextAlign.center),
          ),
        );
      }
    }
    
    // Commander action - build barracks
    if (!embedded && unit is BuilderUnit && unit.type == UnitType.commander) {
      final builderUnit = unit as BuilderUnit;
      // Check if the tile under the unit is suitable for barracks
      final tile = gameState.map.getTile(unit.position);
      if (builderUnit.canBuild(BuildingType.barracks, tile)) {
        final barracksCost = baseBuildingCosts[BuildingType.barracks] ?? {};
        final hasEnoughResources = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(barracksCost);
        
        // Build cost display in a consistent format
        final costText = barracksCost.entries.map((e) => 
          '${shortCost(e.value)} ${_getResourceEmoji(e.key)}'
        ).join(' ');
        
        actions.add(
          ElevatedButton.icon(
            onPressed: hasEnoughResources ? onBuildBarracks : null,
            icon: const Text('🏰'),
            label: Text(context.t('unifiedActionPanel:buildBarracks', args: {'cost': costText}), textAlign: TextAlign.center),
          ),
        );
      }
    }

    // Architect action - build defensive structures
    if (!embedded && unit is BuilderUnit && unit.type == UnitType.architect) {
      final builderUnit = unit as BuilderUnit;
      final tile = gameState.map.getTile(unit.position);

      // Defensive Tower
      if (builderUnit.canBuild(BuildingType.defensiveTower, tile)) {
        final towerCost = baseBuildingCosts[BuildingType.defensiveTower] ?? {};
        final hasEnoughResources = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(towerCost);
        
        final costText = towerCost.entries.map((e) => 
          '${shortCost(e.value)} ${_getResourceEmoji(e.key)}'
        ).join(' ');
        
        actions.add(
          ElevatedButton.icon(
            onPressed: hasEnoughResources ? onBuildDefensiveTower : null,
            icon: const Text('🗼'),
            label: Text(context.t('unifiedActionPanel:buildTower', args: {'cost': costText}), textAlign: TextAlign.center),
          ),
        );
      }

      // Wall
      if (builderUnit.canBuild(BuildingType.wall, tile)) {
        final wallCost = ResearchRules.buildCost(gameState, gameState.currentPlayerId, BuildingType.wall);
        final hasEnoughResources = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(wallCost);
        
        final costText = wallCost.entries.map((e) => 
          '${shortCost(e.value)} ${_getResourceEmoji(e.key)}'
        ).join(' ');
        
        actions.add(
          ElevatedButton.icon(
            onPressed: hasEnoughResources ? onBuildWall : null,
            icon: const Text('🧱'),
            label: Text(context.t('unifiedActionPanel:buildWall', args: {'cost': costText}), textAlign: TextAlign.center),
          ),
        );
      }

      // Library (one per player) and university
      final hasLibrary = ResearchRules.hasLibrary(gameState, gameState.currentPlayerId);
      for (final type in const [
        BuildingType.library,
        BuildingType.university,
        BuildingType.sawmill,
        BuildingType.mill,
        BuildingType.masonsLodge,
        BuildingType.market,
        BuildingType.fortress,
        BuildingType.harbour,
        BuildingType.airfield,
        BuildingType.flakTower,
      ]) {
        if (!builderUnit.canBuild(type, tile)) continue;
        if (type == BuildingType.harbour && !BuildRules.touchesWater(gameState, unit.position)) continue;
        if (type == BuildingType.library && hasLibrary) continue;
        if (!ResearchRules.canBuild(gameState, gameState.currentPlayerId, type)) continue;
        final cost = baseBuildingCosts[type] ?? {};
        final enough = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(cost);
        final costText = cost.entries.map((e) => '${shortCost(e.value)} ${_getResourceEmoji(e.key)}').join(' ');
        actions.add(
          ElevatedButton.icon(
            onPressed: enough ? () => onBuildSpecial(type) : null,
            icon: Text(_getBuildingEmoji(type)),
            label: Text(context.t('unifiedActionPanel:buildNamed', args: {'name': _getBuildingName(type), 'cost': costText}), textAlign: TextAlign.center),
          ),
        );
      }
    }

    // Resource harvesting (only available for HarvesterUnit)
    final tile = gameState.map.getTile(unit.position);
    if (!embedded &&
        tile.resourceType != null &&
        tile.resourceAmount > 0 && 
        unit.canAct &&
        unit is HarvesterUnit) {
      final harvesterUnit = unit as HarvesterUnit;
      final resourceType = tile.resourceType!;
      
      // Check if the unit can harvest this resource type
      if (harvesterUnit.canHarvest(resourceType, tile)) {
        final resourceEmoji = _getResourceEmoji(resourceType);
        final harvestAmount = harvesterUnit.getHarvestAmount(resourceType);
        
        actions.add(
          ElevatedButton.icon(
            onPressed: onHarvest,
            icon: const Text('🧰'),
            label: Text(context.t('unifiedActionPanel:harvest', args: {'resource': _getResourceName(resourceType), 'emoji': resourceEmoji, 'amount': harvestAmount})),
          ),
        );
      }
    }

    final extra = embedded ? null : unitExtra?.call(unit);
    if (extra != null) actions.add(extra);

    if (actions.isEmpty) {
      actions.add(
        Text(context.t('unifiedActionPanel:noUnitActions')),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: actions,
    );
  }

  Widget _buildBuildingActions(BuildContext context) {
    final building = selection.selectedBuilding!;

    if (building is Wall) {
      return _buildWallActions(context, building);
    }
    if (building.type == BuildingType.library) {
      return _buildLibraryInfo(context, building);
    }
    if (building.type == BuildingType.university) {
      return _buildUniversityPanel(context, building);
    }
    if (building.type == BuildingType.market) {
      return MarketPanel(
          key: ValueKey(building.id), state: gameState, market: building, onExchange: onExchange);
    }

    if (building.type == BuildingType.cityCenter) {
      final cityCenter = building as CityCenter;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Building level and upgrade option
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.t('unifiedActionPanel:cityCenterLevel', args: {'level': building.level}),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              _buildUpgradeButton(context, building),
            ],
          ),
          const SizedBox(height: 12),
          _buildBuildingProductionInfo(context, building),
          if (!embedded) ...[
            const SizedBox(height: 12),
            Text(
              context.t('unifiedActionPanel:trainCivilian'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                UnitType.settler,
                UnitType.farmer,
                UnitType.lumberjack,
                UnitType.miner,
                UnitType.commander,
                UnitType.architect,
                if (ResearchRules.canTrain(gameState, cityCenter.ownerID, UnitType.mercenary))
                  UnitType.mercenary,
              ].map((unitType) {
                // Get the cost for this unit type
                final costs = cityCenter.getTrainingCost(unitType);
                final unitCost = costs[ResourceType.food] ?? cityCenter.getUnitCost(unitType);
                final costLabel = costs.entries
                    .map((e) => '${shortCost(e.value)} ${_getResourceEmoji(e.key)}')
                    .join(' ');
                final hasEnoughFood =
                    gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(costs.isEmpty ? {ResourceType.food: unitCost} : costs);
              
                return ElevatedButton.icon(
                  onPressed: hasEnoughFood ? () => onTrain(unitType) : null,
                  icon: Text(_getUnitEmoji(unitType)),
                  label: Text(
                    context.t('unifiedActionPanel:unitLabel', args: {'name': _getUnitName(unitType), 'cost': costLabel.isEmpty ? '$unitCost 🌾' : costLabel}),
                    textAlign: TextAlign.center,
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      );
    } else if (building.type == BuildingType.barracks ||
        building.type == BuildingType.fortress ||
        building.type == BuildingType.harbour ||
        building.type == BuildingType.airfield) {
      final barracks = building as UnitTrainer;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Building level and upgrade option
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.t('unifiedActionPanel:buildingNameLevel', args: {'name': _getBuildingName(building.type), 'level': building.level}),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              _buildUpgradeButton(context, building),
            ],
          ),
          if (!embedded) ...[
            const SizedBox(height: 12),
            Text(
              context.t('unifiedActionPanel:trainMilitary'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: barracks.trainableUnits
                  .where((t) => ResearchRules.canTrain(gameState, building.ownerID, t) &&
                      !UnitUpgradeRules.replacedIn(gameState, building.ownerID, barracks, t))
                  .map((unitType) {
                // Get costs
                final costs = ResearchRules.trainingCost(
                    gameState, building.ownerID, barracks, unitType);
                final costLabel = costs.entries
                    .where((e) => e.value > 0)
                    .map((e) => '${shortCost(e.value)} ${_getResourceEmoji(e.key)}')
                    .join(', ');

                // Check if player has enough resources
                final playerResources = gameState.getPlayerResources(gameState.currentPlayerId);
                final hasResources = playerResources.hasEnoughMultiple(costs);
              
                return ElevatedButton.icon(
                  onPressed: hasResources ? () => onTrain(unitType) : null,
                  icon: Text(_getUnitEmoji(unitType)),
                  label: Text(
                    context.t('unifiedActionPanel:unitLabel', args: {'name': _getUnitName(unitType), 'cost': costLabel}),
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      );
    } else {
      // Für andere Gebäude nur den Level und die Produktionsdaten anzeigen
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.t('unifiedActionPanel:buildingLevel', args: {'level': building.level}),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              _buildUpgradeButton(context, building),
            ],
          ),
          const SizedBox(height: 12),
          _buildBuildingProductionInfo(context, building),
        ],
      );
    }
  }

  Widget _buildTileActions(BuildContext context) {
    final tile = selection.selectedTile!;
    final position = selection.selectedTilePosition!;
    
    // Check if there's an enemy unit at this position
    final enemyUnit = _getEnemyUnitAt(position);
    if (enemyUnit != null) {
      // Show enemy unit details along with owner information
      final owner = gameState.playerManager.getPlayer(enemyUnit.ownerID)?.name ?? context.t('unifiedActionPanel:unknownOwner');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildEnemyUnitDetails(context, enemyUnit),
          Text(
            context.t('unifiedActionPanel:owner', args: {'owner': owner}),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      );
    }
    
    if (tile.resourceType != null && tile.resourceAmount > 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t('unifiedActionPanel:resource', args: {'resource': _getResourceName(tile.resourceType!)}),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(
            context.t('unifiedActionPanel:amount', args: {'amount': tile.resourceAmount}),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            context.t('unifiedActionPanel:selectUnitHarvest'),
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ],
      );
    } else if (tile.canBuildOn) {
      // Zeige nur eine Informationsmeldung an, keine Gebäudeoptionen
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            context.t('unifiedActionPanel:buildableTerrain'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Text(
            context.t('unifiedActionPanel:moveSpecialist'),
            textAlign: TextAlign.center,
          ),
        ],
      );
    } else {
      return Text(
        context.t('unifiedActionPanel:terrain', args: {'type': tile.type.toString().split('.').last}),
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }
  }

  Widget _buildBuildingPlacementInfo(BuildContext context) {
    final buildingType = selection.buildingToBuild!;
    final costs = baseBuildingCosts[buildingType] ?? {};
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t('unifiedActionPanel:selectTileToBuild', args: {'name': _getBuildingName(buildingType)}),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          context.t('unifiedActionPanel:cost'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: costs.entries.map((entry) {
            final hasResource = gameState.getPlayerResources(gameState.currentPlayerId).hasEnough(entry.key, entry.value);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: hasResource
                      ? Colors.green.withValues(alpha: 0.2)
                      : Colors.red.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: hasResource
                      ? Colors.green.withValues(alpha: 0.6)
                      : Colors.red.withValues(alpha: 0.6),
                ),
              ),
              child: Text(
                '${_getResourceEmoji(entry.key)} ${shortCost(entry.value)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        if (selection.selectedTilePosition != null)
          ElevatedButton.icon(
            onPressed: selection.selectedTile!.canBuildOnFor(buildingType)
                ? () => onBuild(selection.selectedTilePosition!)
                : null,
            icon: Text(_getBuildingEmoji(buildingType)),
            label: Text(context.t('unifiedActionPanel:buildHere')),
          ),
      ],
    );
  }

  Widget _buildGeneralActions(BuildContext context) {
    final currentPlayerId = gameState.currentPlayerId;
    final hasNoCities = !_playerHasCities(currentPlayerId);
    final hasSettlers = _playerHasSettlers(currentPlayerId);
    
    // Show "Jump to Settler" button if player has settlers but no cities
    if (hasNoCities && hasSettlers) {
      return Column(
        children: [
          ElevatedButton.icon(
            onPressed: onJumpToFirstSettler,
            icon: const Text('🧭'),
            label: Text(context.t('unifiedActionPanel:jumpToSettler')),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              minimumSize: const Size(double.infinity, 48),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('unifiedActionPanel:noCities'),
            textAlign: TextAlign.center,
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ],
      );
    }
    
    // Default message when nothing is selected
    return Text(
      context.t('unifiedActionPanel:selectToAct'),
      textAlign: TextAlign.center,
    );
  }

  bool _playerHasCities(String playerId) {
    return gameState.buildings.any(
      (building) => building.type == BuildingType.cityCenter && building.ownerID == playerId
    );
  }

  bool _playerHasSettlers(String playerId) {
    return gameState.units.any(
      (unit) => unit.ownerID == playerId && unit is SettlerCapable
    );
  }

  /// The library: stores all knowledge. Lose it and the research is gone.
  Widget _buildLibraryInfo(BuildContext context, Building library) {
    final r = gameState.researchOf(library.ownerID);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t('unifiedActionPanel:knowledge', args: {'n': r.completed.length}),
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(
          context.t('unifiedActionPanel:libraryKeeps'),
          style: TextStyle(fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  /// The university: shows what it is researching and what can be started.
  Widget _buildUniversityPanel(BuildContext context, Building university) {
    final owner = university.ownerID;
    final isOwner = owner == gameState.currentPlayerId;
    final hasLibrary = ResearchRules.hasLibrary(gameState, owner);
    final running = gameState.researchOf(owner).active[university.id];
    final techs = ResearchRules.available(gameState, owner);
    final name = (String id) => TechTree.standard.byId(id)?.name ?? id;

    final children = <Widget>[
      Text(context.t('unifiedActionPanel:university'), style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
    ];
    if (!hasLibrary) {
      children.add(Text(context.t('unifiedActionPanel:noLibrary')));
    } else if (running != null) {
      children.add(Text(context.t('unifiedActionPanel:researching', args: {'name': name(running.techId), 'turns': running.turnsLeft})));
    } else if (techs.isEmpty) {
      children.add(Text(context.t('unifiedActionPanel:idleEmpty'),
          style: TextStyle(fontStyle: FontStyle.italic)));
    } else if (isOwner) {
      children.add(Text(context.t('unifiedActionPanel:idleChoose')));
      children.add(Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in techs)
            ElevatedButton(
              onPressed: gameState
                      .getPlayerResources(gameState.currentPlayerId)
                      .hasEnoughMultiple(t.cost)
                  ? () => onStartResearch(t.id)
                  : null,
              child: Text(context.t('unifiedActionPanel:techRounds', args: {'name': t.name, 'turns': t.turns})),
            ),
        ],
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  /// Health of a wall and, for the owner, a button to repair it.
  Widget _buildWallActions(BuildContext context, Wall wall) {
    final health = context.t('unifiedActionPanel:health', args: {'current': shortAmount(wall.currentHealth), 'max': shortAmount(wall.maxHealth)});
    final isOwner = wall.ownerID == gameState.currentPlayerId;
    if (!isOwner) return Text(health, style: Theme.of(context).textTheme.titleSmall);

    final cost = wall.getRepairCost();
    final hasEnough =
        gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(cost);
    final costText = cost.entries
        .where((e) => e.value > 0)
        .map((e) => '${shortCost(e.value)} ${_getResourceEmoji(e.key)}')
        .join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Buttons sit next to the text, not at the far right where the floating
        // player button would cover them.
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              wall.needsRepair ? health : context.t('unifiedActionPanel:healthUndamaged', args: {'health': health}),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            _buildUpgradeButton(context, wall),
            if (!embedded && wall.needsRepair)
              ElevatedButton.icon(
                onPressed: hasEnough ? onRepairWall : null,
                icon: const Text('🔧'),
                label: Text(context.t('unifiedActionPanel:repairWall', args: {'cost': costText}),
                    style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
              ),
          ],
        ),
      ],
    );
  }

  // Erstellt einen Upgrade-Button mit den notwendigen Kosteninformationen
  Widget _buildUpgradeButton(BuildContext context, Building building) {
    // Under the 3D cards the upgrade (or "Max level") is one of the cards.
    if (embedded) return const SizedBox.shrink();
    // At its highest level: no button, what it gives instead.
    final max = BuildingLevelText.maxLevel(building);
    if (max != null) {
      final now = BuildingLevelText.now(building);
      return Chip(
        key: const ValueKey('max-level'),
        avatar: const Icon(Icons.verified, size: 18),
        label: Text(now == null ? max : '$max\n$now', style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
      );
    }
    final effect = BuildingLevelText.next(building);
    // Upgrade-Kosten berechnen
    final upgradeCost =
        ResearchRules.upgradeCost(gameState, gameState.currentPlayerId, building);
    
    // Prüfen, ob genügend Ressourcen vorhanden sind
    final hasEnoughResources = gameState.getPlayerResources(gameState.currentPlayerId).hasEnoughMultiple(upgradeCost);
    
    // Zeige Upgrade-Kosten als Text
    final costText = upgradeCost.entries.map((e) => 
      '${shortCost(e.value)} ${_getResourceEmoji(e.key)}'
    ).join(' ');
    
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasEnoughResources 
              ? Theme.of(context).colorScheme.primary.withOpacity(0.5)
              : Theme.of(context).colorScheme.error.withOpacity(0.3),
          width: 2,
        ),
      ),
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: hasEnoughResources
              ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
              : Theme.of(context).colorScheme.error.withOpacity(0.1),
        ),
        onPressed: hasEnoughResources ? onUpgradeBuilding : null,
        icon: const Text('⬆️'),
        label: Text(
          context.t('unifiedActionPanel:upgradeTo', args: {'level': building.level + 1, 'cost': costText, 'effect': effect == null ? '' : '\n$effect'}),
          style: const TextStyle(fontSize: 12),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
  
  // Zeigt Produktionsinformationen für verschiedene Gebäudetypen an
  Widget _buildBuildingProductionInfo(BuildContext context, Building building) {
    // Je nach Gebäudetyp unterschiedliche Informationen anzeigen
    if (building is CityCenter) {
      final cityCenter = building;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t('unifiedActionPanel:nextUpgradeTraining'),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      );
    } else if (building is Farm) {
      final nextFoodProduction = (building.upgrade() as Farm).foodPerTurn;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('unifiedActionPanel:production'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:foodLabel', args: {'emoji': _getResourceEmoji(ResourceType.food)})),
              Text(context.t('unifiedActionPanel:perTurn', args: {'amount': shortAmount(building.foodPerTurn)}), 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          const Divider(height: 16),
          Text(
            context.t('unifiedActionPanel:nextUpgradeAmount', args: {'percent': EconomyRules.yieldPercentOfUpgrade(building.level), 'amount': shortAmount(nextFoodProduction)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          UpgradePaybackLine(state: gameState, building: building),
        ],
      );
    } else if (building is Mine) {
      final next = building.upgrade();
      final nextStoneProduction = next.stonePerTurn;
      final nextIronProduction = next.ironPerTurn;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('unifiedActionPanel:production'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:stoneLabel', args: {'emoji': _getResourceEmoji(ResourceType.stone)})),
              Text(context.t('unifiedActionPanel:perTurn', args: {'amount': shortAmount(building.stonePerTurn)}), 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:ironLabel', args: {'emoji': _getResourceEmoji(ResourceType.iron)})),
              Text(context.t('unifiedActionPanel:perTurn', args: {'amount': shortAmount(building.ironPerTurn)}), 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          const Divider(height: 16),
          Text(
            context.t('unifiedActionPanel:nextUpgradeProduction', args: {'percent': EconomyRules.yieldPercentOfUpgrade(building.level)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          Text(
            context.t('unifiedActionPanel:nextStone', args: {'amount': shortAmount(nextStoneProduction)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          Text(
            context.t('unifiedActionPanel:nextIron', args: {'amount': shortAmount(nextIronProduction)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          UpgradePaybackLine(state: gameState, building: building),
        ],
      );
    } else if (building is LumberCamp) {
      final nextWoodProduction = (building.upgrade() as LumberCamp).woodPerTurn;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('unifiedActionPanel:production'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:woodLabel', args: {'emoji': _getResourceEmoji(ResourceType.wood)})),
              Text(context.t('unifiedActionPanel:perTurn', args: {'amount': shortAmount(building.woodPerTurn)}), 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          const Divider(height: 16),
          Text(
            context.t('unifiedActionPanel:nextUpgradeAmount', args: {'percent': EconomyRules.yieldPercentOfUpgrade(building.level), 'amount': shortAmount(nextWoodProduction)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          UpgradePaybackLine(state: gameState, building: building),
        ],
      );
    } else if (building is Warehouse) {
      final warehouse = building;
      final baseStorage = warehouse.baseStorage;
      final nextStorageValue = (baseStorage * 1.4).round();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('unifiedActionPanel:capacity'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          Text(context.t('unifiedActionPanel:storageCapacity', args: {'amount': shortAmount(baseStorage)}), 
            style: const TextStyle(fontWeight: FontWeight.w500)),
          const Divider(height: 16),
          Text(
            context.t('unifiedActionPanel:nextUpgradeCapacity', args: {'amount': shortAmount(nextStorageValue)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      );
    } else if (building is DefensiveTower) {
      final defensiveTower = building;
      final nextAttackValue = (defensiveTower.attackValue * 1.2).round();
      final nextHealth = (building.maxHealth * 1.3).round();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('unifiedActionPanel:combatStatsColon'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:attackLabel')),
              Text(shortAmount(defensiveTower.attackValue), 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:healthLabel')),
              Text('${shortAmount(building.currentHealth)}/${shortAmount(building.maxHealth)}', 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:rangeLabel')),
              Text('${defensiveTower.attackRange}', 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          const Divider(height: 16),
          Text(
            context.t('unifiedActionPanel:nextUpgrade'),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          Text(
            context.t('unifiedActionPanel:nextAttack', args: {'value': nextAttackValue}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          Text(
            context.t('unifiedActionPanel:nextHealth', args: {'value': shortAmount(nextHealth)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      );
    } else if (building is Wall) {
      final nextHealth = (building.maxHealth * 1.4).round();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('unifiedActionPanel:defenseStats'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          Row(
            children: [
              Text(context.t('unifiedActionPanel:healthLabel')),
              Text('${shortAmount(building.currentHealth)}/${shortAmount(building.maxHealth)}', 
                style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          const Divider(height: 16),
          Text(
            context.t('unifiedActionPanel:nextUpgradeHealth', args: {'value': shortAmount(nextHealth)}),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      );
    } else if (const [
      BuildingType.sawmill,
      BuildingType.mill,
      BuildingType.masonsLodge,
    ].contains(building.type)) {
      return _buildBonusBuildingInfo(context, building);
    } else {
      return Text(context.t('unifiedActionPanel:noProduction'));
    }
  }

  /// What a mill, sawmill or mason's lodge adds: +15% to all farms, lumber
  /// camps or mines (+5% more at each of levels 2 and 3), for up to three
  /// buildings of its kind.
  Widget _buildBonusBuildingInfo(BuildContext context, Building building) {
    final (kind, what, target) = switch (building.type) {
      BuildingType.mill => (YieldKind.food, context.t('unifiedActionPanel:wordFood'), context.t('unifiedActionPanel:wordFarms')),
      BuildingType.sawmill => (YieldKind.wood, context.t('unifiedActionPanel:wordWood'), context.t('unifiedActionPanel:wordLumberCamps')),
      _ => (YieldKind.minerals, context.t('unifiedActionPanel:wordStoneIron'), context.t('unifiedActionPanel:wordMines')),
    };
    final owner = building.ownerID;
    final count = gameState.buildings
        .where((b) => b.ownerID == owner && b.type == building.type)
        .length;
    final active = count > 3 ? 3 : count;
    final total = ResearchRules.yieldMultiplier(gameState, owner, kind);
    final name = _getBuildingName(building.type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t('unifiedActionPanel:bonusFrom', args: {'percent': 15 + 5 * (building.effectiveLevel - 1), 'what': what, 'target': target}),
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(context.t('unifiedActionPanel:bonusLevels')),
        Text(context.t('unifiedActionPanel:bonusCount', args: {'name': name, 'n': count, 'active': active})),
        Text(context.t('unifiedActionPanel:bonusTotal', args: {'target': target, 'percent': ((total - 1) * 100).round()})),
      ],
    );
  }

  String _getResourceName(ResourceType type) {
    switch (type) {
      case ResourceType.wood:
        return 'Wood';
      case ResourceType.stone:
        return 'Stone';
      case ResourceType.iron:
        return 'Iron';
      case ResourceType.food:
        return 'Food';
    }
  }

  String _getResourceEmoji(ResourceType type) {
    return Resource.resourceIcons[type] ?? '';
  }

  String _getUnitName(UnitType type) => UnitSpecs.of(type).name;

  String _getUnitEmoji(UnitType type) => UnitSpecs.of(type).panelEmoji ?? UnitSpecs.of(type).emoji;

  String _getBuildingName(BuildingType type) => BuildingSpecs.of(type).name;

  String _getBuildingEmoji(BuildingType type) => BuildingSpecs.of(type).emoji;

  // Get enemy unit at position
  Unit? _getEnemyUnitAt(Position position) {
    final matches = gameState.units
        .where((u) => u.position == position && u.ownerID != gameState.currentPlayerId);
    return matches.isEmpty ? null : matches.first;
  }
  
  // Build enemy unit details when a tile with enemy unit is selected
  Widget _buildEnemyUnitDetails(BuildContext context, Unit enemyUnit) {
    final isCombat = enemyUnit is CombatCapable;
    
    return Card(
      color: Colors.red.shade100,
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with enemy indicator
            Row(
              children: [
                const Icon(Icons.warning, color: Colors.red),
                const SizedBox(width: 8),
                Text(
                  context.t('unifiedActionPanel:enemyUnit', args: {'type': enemyUnit.type.toString().split('.').last.toUpperCase()}),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const Divider(),
            
            // Unit emoji and basic stats
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade200,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    enemyUnit.emoji,
                    style: const TextStyle(fontSize: 32),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Health
                      Row(
                        children: [
                          const Icon(Icons.favorite, color: Colors.red, size: 16),
                          const SizedBox(width: 4),
                          Text(context.t('unifiedActionPanel:enemyHealth', args: {'current': enemyUnit.currentHealth, 'max': enemyUnit.maxHealth})),
                        ],
                      ),
                      const SizedBox(height: 4),
                      
                      // Combat stats if applicable
                      if (isCombat) ...[
                        Row(
                          children: [
                            const Icon(Icons.shield, color: Colors.blue, size: 16),
                            const SizedBox(width: 4),
                            Text(context.t('unifiedActionPanel:enemyAttack', args: {'value': (enemyUnit as CombatCapable).attackValue})),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.security, color: Colors.green, size: 16),
                            const SizedBox(width: 4),
                            Text(context.t('unifiedActionPanel:enemyDefense', args: {'value': (enemyUnit as CombatCapable).defenseValue})),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            
            // Abilities section
            const SizedBox(height: 12),
            Text(
              context.t('unifiedActionPanel:unitAbilities'),
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 8,
              children: [
                if (enemyUnit is CombatCapable)
                  _buildAbilityChip(Icons.shield, context.t('unifiedActionPanel:abilityCombat'), Colors.red),
                if (enemyUnit is BuilderUnit)
                  _buildAbilityChip(Icons.build, context.t('unifiedActionPanel:abilityBuilder'), Colors.amber),
                if (enemyUnit is HarvesterUnit)
                  _buildAbilityChip(Icons.eco, context.t('unifiedActionPanel:abilityHarvester'), Colors.green),
                if (enemyUnit is SettlerCapable)
                  _buildAbilityChip(Icons.home, context.t('unifiedActionPanel:abilitySettler'), Colors.blue),
              ],
            ),
            
            const SizedBox(height: 12),
            Text(
              context.t('unifiedActionPanel:strategyTip'),
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildAbilityChip(IconData icon, String label, Color color) {
    return Chip(
      avatar: Icon(icon, size: 16, color: Colors.white),
      label: Text(label),
      backgroundColor: color,
      labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
    );
  }
}
