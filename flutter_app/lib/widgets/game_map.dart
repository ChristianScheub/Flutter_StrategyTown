import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/widgets/explore_marks.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show PlacementGhost, plannedGhosts, plannedOpacity;
import 'package:flutter_city_frontend/ui3d/render/event_marks.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart' show WorldOverviewButton;
import 'package:flutter_city_frontend/widgets/founding_view.dart';
import 'package:flutter_city_frontend/widgets/building_widget.dart';
import 'package:flutter_city_frontend/widgets/mini_map.dart';
import 'package:flutter_city_frontend/widgets/tile_widget.dart';
import 'package:flutter_city_frontend/widgets/travel_route_layer.dart';
import 'package:flutter_city_frontend/widgets/unit_widget.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_travel_service.dart';

// Interface to access GameMap functionality
class GameMapController {
  void Function(Position)? jumpToPosition;

  /// Sets the zoom (1 = tiles at full size, smaller = further away).
  void Function(double)? setZoom;

  /// Where a tile is on the screen (its middle, on the ground), or null when the map cannot say.
  Offset? Function(Position)? screenOf;

  /// Moves the view by a screen distance, as a drag by that distance would.
  void Function(Offset)? panBy;

  /// Multiplies the zoom by a factor, about the middle of the screen.
  void Function(double)? zoomBy;

  /// Closes what the map itself has open over it; false when nothing is.
  bool Function()? closeOverlay;
}

class GameMap extends StatefulWidget {
  final TileMap map;
  final List<Unit> units;
  final List<Building> buildings;
  final Position cameraPosition;
  final String? selectedUnitId;
  final String? selectedBuildingId;
  final Position? selectedTilePosition;
  final List<Position> validMovePositions;

  /// Sea mines the player can see (own ones, and enemy ones next to a boat).
  final List<Position> mines;
  final Function(Position) onTileTap;
  final Function(String) onUnitTap;
  final Function(String) onBuildingTap;
  final GameMapController? controller; // Controller for external access
  final List<Unit>? enemyUnits; // Feindliche Einheiten
  final List<Building>? enemyBuildings; // Feindliche Gebäude

  /// What the player has seen so far (for the mini map); none: no mini map.
  final ExploredArea? explored;

  /// With fog of war: whether the player sees a tile now (others' things
  /// elsewhere are drawn as remembered, faded). Null: no fog of war.
  final bool Function(Position p)? inSight;

  /// Own units with an auto-harvest order (marked on the map).
  final Set<String> autoHarvestUnitIds;

  /// Own units on their way to a destination (marked on the map).
  final Set<String> travellingUnitIds;

  /// Where own travelling units are going (a flag on each tile).
  final List<Position> travelDestinations;

  /// Planned ways of own travelling units (a line with the turn stops).
  final List<TravelRoute> travelRoutes;

  /// Where own exploring units are heading (a flag and a dashed line each).
  final List<ExploreMark> exploreMarks;

  /// While a settler is selected in a game with a city gap: the zones round
  /// the cities and the free sites (null: none).
  final FoundingView? founding;

  /// Opens the world overview (a button under the mini map; null: none).
  final VoidCallback? onOverview;

  /// Whether the borders of the land are shown, and the switch for it (null: no switch).
  final bool territoryOn;
  final VoidCallback? onTerritory;

  /// Ruins, the sword's reach and a plague (random events; null: none).
  final EventMarks? eventMarks;

  const GameMap({
    super.key,
    this.controller,
    required this.map,
    required this.units,
    required this.buildings,
    required this.cameraPosition,
    this.selectedUnitId,
    this.selectedBuildingId,
    this.selectedTilePosition,
    this.validMovePositions = const [], // Standard-Wert ist eine leere Liste
    this.mines = const [],
    required this.onTileTap,
    required this.onUnitTap,
    required this.onBuildingTap,
    this.enemyUnits, // Feindliche Einheiten (optional)
    this.enemyBuildings, // Feindliche Gebäude (optional)
    this.explored,
    this.inSight,
    this.autoHarvestUnitIds = const {},
    this.travellingUnitIds = const {},
    this.travelDestinations = const [],
    this.travelRoutes = const [],
    this.exploreMarks = const [],
    this.founding,
    this.onOverview,
    this.territoryOn = true,
    this.onTerritory,
    this.eventMarks,
  });

  @override
  State<GameMap> createState() => _GameMapState();
}

class _GameMapState extends State<GameMap> {
  // View settings
  static const tileSize = 60.0;
  // Radius ist jetzt dynamisch basierend auf der Bildschirmgröße
  
  // Gesture control
  late Offset _lastPanPosition;
  late Position _mapPosition;
  double _scale = 1.0;

  /// How far the player can zoom out and in.
  static const double minScale = 0.1;
  static const double maxScale = 2.5;

  /// Below this the terrain is painted as one picture instead of one widget
  /// per tile (thousands of tiles are on screen).
  static const double simpleTerrainBelow = 0.3;
  
  /// Why the last tapped tile is no place for a city (shown for a moment).
  String? _foundingNote;
  Timer? _noteTimer;

  /// A tap on a tile: says what is wrong when a settler is selected and the
  /// tile is too close to a city, then passes the tap on.
  void _tileTap(Position p) {
    final text = widget.founding?.messageAt(p);
    _noteTimer?.cancel();
    if (text != null || _foundingNote != null) setState(() => _foundingNote = text);
    if (text != null) {
      _noteTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _foundingNote = null);
      });
    }
    widget.onTileTap(p);
  }

  @override
  void dispose() {
    _noteTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _mapPosition = widget.cameraPosition;
    
    // Register jumpToPosition method with the controller
    if (widget.controller != null) {
      widget.controller!.jumpToPosition = jumpToPosition;
      widget.controller!.setZoom = (z) => setState(() => _scale = z.clamp(minScale, maxScale));
    }
  }
  
  @override
  void didUpdateWidget(GameMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cameraPosition != widget.cameraPosition) {
      _mapPosition = widget.cameraPosition;
    }
    
    // Update controller if it changed
    if (widget.controller != oldWidget.controller && widget.controller != null) {
      widget.controller!.jumpToPosition = jumpToPosition;
      widget.controller!.setZoom = (z) => setState(() => _scale = z.clamp(minScale, maxScale));
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    
    return GestureDetector(
      onScaleStart: (details) {
        _lastPanPosition = details.focalPoint;
      },
      onScaleUpdate: (details) {
        final delta = details.focalPoint - _lastPanPosition;
        _lastPanPosition = details.focalPoint;
        
        setState(() {
          // Handle zooming (sanfteres Verhalten)
          if (details.scale != 1.0) {
            final newScale = (_scale * details.scale).clamp(minScale, maxScale);
            // Verhindern von zu schnellen Zoom-Änderungen
            _scale = newScale;
          }
          
          // Handle panning - in einer unendlichen Karte gibt es keine Grenzen
          final dx = delta.dx / (tileSize * _scale);
          final dy = delta.dy / (tileSize * _scale);
          
          // Bewegung ist flüssiger wenn wir Fließkommazahlen verwenden anstatt zu runden
          _mapPosition = Position(
            x: _mapPosition.x - dx.round(),
            y: _mapPosition.y - dy.round(),
          );
        });
      },
      child: Stack(
        children: [
          // Background
          Container(color: Colors.black),
          
          // Render the visible tiles
          if (_scale < simpleTerrainBelow) _renderSimpleTerrain(screenSize) else ..._renderVisibleTiles(screenSize),
          
          // Sea mines lie on the water below everything else
          ..._renderMines(),
          ..._renderEventMarks(),
          ..._renderFounding(),
          ..._renderTravelRoutes(),
          ..._renderExploreMarks(),
          ..._renderTravelDestinations(),

          // Render buildings first (will appear below units)
          ..._renderBuildings(),
          
          // Render units on top so they're always selectable
          ..._renderUnits(),
          _renderPlanned(),
          
          // Debug-Anzeige für Koordinaten
          Positioned(
            bottom: 10,
            left: 10,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'Position: (${_mapPosition.x}, ${_mapPosition.y})',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          
          // Zoom buttons on the left edge of the map
          Positioned(
            left: 10,
            top: 0,
            bottom: 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _zoomButton(Icons.add, 'Zoom in', 1.25),
                  const SizedBox(height: 8),
                  _zoomButton(Icons.remove, 'Zoom out', 0.8),
                ],
              ),
            ),
          ),

          if (widget.explored != null) _renderMiniMap(screenSize),
          if (widget.explored != null && widget.onOverview != null) _renderOverviewButton(),
          if (_foundingNote != null) FoundingNote(_foundingNote!),

          // Grid overlay for debugging
          // _buildGridOverlay(screenSize),
        ],
      ),
    );
  }
  
  /// Far away: the whole terrain in one picture, tapping still selects a tile.
  Widget _renderSimpleTerrain(Size screenSize) {
    final size = tileSize * _scale;
    final columns = (screenSize.width / size).ceil() + 2;
    final rows = (screenSize.height / size).ceil() + 2;
    widget.map.ensureAreaExists(
        _mapPosition.x - columns ~/ 2 - 1, _mapPosition.y - rows ~/ 2 - 1,
        _mapPosition.x + columns ~/ 2 + 1, _mapPosition.y + rows ~/ 2 + 1);
    return Positioned.fill(
      child: GestureDetector(
        onTapUp: (d) {
          final x = _mapPosition.x + ((d.localPosition.dx - screenSize.width / 2) / size).round();
          final y = _mapPosition.y + ((d.localPosition.dy - screenSize.height / 2) / size).round();
          _tileTap(Position(x: x, y: y));
        },
        child: CustomPaint(
          painter: _TerrainPainter(
            map: widget.map,
            center: _mapPosition,
            tileSize: size,
            screen: screenSize,
            selected: widget.selectedTilePosition,
            moves: widget.validMovePositions,
          ),
        ),
      ),
    );
  }

  Widget _renderMiniMap(Size screen) {
    final size = tileSize * _scale;
    return Positioned(
      left: 8,
      top: 8,
      child: MiniMap(
        map: widget.map,
        explored: widget.explored!,
        myBuildings: widget.buildings,
        myUnits: widget.units,
        enemyBuildings: widget.enemyBuildings ?? const [],
        camera: _mapPosition,
        viewTilesX: screen.width / size,
        viewTilesY: screen.height / size,
        onJump: (p) => setState(() => _mapPosition = p),
      ),
    );
  }

  /// The button that opens the world overview, under the mini map.
  Widget _renderOverviewButton() => Positioned(
        left: 8,
        top: 8 + MiniMap.size + 6,
        child: WorldOverviewButton(onPressed: widget.onOverview!),
      );

  List<Widget> _renderMines() {
    final size = tileSize * _scale;
    final screen = MediaQuery.of(context).size;
    final centerX = screen.width / 2;
    final centerY = screen.height / 2;
    return [
      for (final p in widget.mines)
        Positioned(
          left: centerX + (p.x - _mapPosition.x) * size - size / 2,
          top: centerY + (p.y - _mapPosition.y) * size - size / 2,
          width: size,
          height: size,
          child: IgnorePointer(
            child: Center(child: Text('💥', style: TextStyle(fontSize: size * 0.45))),
          ),
        ),
    ];
  }

  /// Random events: a plague's region, the sword's reach and the ruins.
  List<Widget> _renderEventMarks() {
    final e = widget.eventMarks;
    if (e == null) return const [];
    final size = tileSize * _scale;
    final screen = MediaQuery.of(context).size;
    final cx = screen.width / 2, cy = screen.height / 2;
    Widget tile(Position p, Color fill, {Color? border, Widget? child, String? key}) => Positioned(
          key: key == null ? null : ValueKey(key),
          left: cx + (p.x - _mapPosition.x) * size - size / 2,
          top: cy + (p.y - _mapPosition.y) * size - size / 2,
          width: size,
          height: size,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(color: fill, border: border == null ? null : Border.all(color: border, width: 2)),
              child: child,
            ),
          ),
        );
    return [
      for (final p in e.mud) tile(p, const Color(0xFF7A5230).withValues(alpha: 0.5)),
      for (final p in e.seabed) tile(p, const Color(0xFFD9C48E).withValues(alpha: 0.55)),
      for (final p in e.zone) tile(p, const Color(0xFF4FA3E0).withValues(alpha: 0.24), border: const Color(0xFF8FD0FF)),
      for (final p in e.flooded) tile(p, Colors.transparent, border: const Color(0x889AD8FF)),
      for (final r in e.rings)
        tile(r.at, const Color(0xFFFF7A59).withValues(alpha: r.rounds <= 1 ? 0.5 : 0.36),
            border: const Color(0xFFFFB199),
            key: 'ring-${r.at.x}-${r.at.y}',
            child: r.centre
                ? Center(child: Text('${r.rounds}', style: TextStyle(color: const Color(0xFFFFE3D9), fontSize: size * 0.5, fontWeight: FontWeight.w900)))
                : null),
      for (final p in e.plague) tile(p, const Color(0xFFB07CF0).withValues(alpha: 0.38)),
      for (final p in e.sick) tile(p, Colors.transparent, border: const Color(0xFFD9B3F5)),
      for (final p in e.aura) tile(p, const Color(0xFF7EC8F0).withValues(alpha: 0.34)),
      if (e.bearer != null) tile(e.bearer!, Colors.transparent, border: const Color(0xFFBFE8FF)),
      for (final r in e.ruins)
        tile(r.at, const Color(0x66141A24),
            border: r.sword ? const Color(0xFF7EC8F0) : const Color(0xFFE3C27E),
            key: 'ruin-${r.at.x}-${r.at.y}',
            child: Center(
                child: Icon(r.sword ? Icons.auto_fix_high : Icons.search,
                    size: size * 0.55, color: r.sword ? const Color(0xFF7EC8F0) : const Color(0xFFE3C27E)))),
    ];
  }

  /// The zones round the cities and the free sites of a selected settler.
  List<Widget> _renderFounding() {
    final v = widget.founding;
    if (v == null) return const [];
    final screen = MediaQuery.of(context).size;
    return [FoundingLayer.build(v, _mapPosition, Offset(screen.width / 2, screen.height / 2), tileSize * _scale, screen)];
  }

  /// The buildings the architects have planned, see-through on their tiles.
  Widget _renderPlanned() => ValueListenableBuilder<List<PlacementGhost>>(
        valueListenable: plannedGhosts,
        builder: (context, ghosts, _) {
          if (ghosts.isEmpty) return const SizedBox.shrink();
          final screen = MediaQuery.of(context).size;
          final size = tileSize * _scale;
          return Stack(children: [
            for (final g in ghosts)
              Positioned(
                key: ValueKey('planned-${g.at.x}-${g.at.y}'),
                left: screen.width / 2 + (g.at.x - _mapPosition.x) * size - size / 2,
                top: screen.height / 2 + (g.at.y - _mapPosition.y) * size - size / 2,
                child: IgnorePointer(
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE3C27E), width: 2.5),
                      color: const Color(0x33E3C27E),
                    ),
                    child: Opacity(
                      opacity: plannedOpacity + 0.2,
                      child: BuildingWidget(
                          building: Building.create(g.type, g.at, ownerID: ''), isSelected: false, size: size, isEnemy: false),
                    ),
                  ),
                ),
              ),
          ]);
        },
      );

  /// The goals of the exploring units in [GameMap.exploreMarks].
  List<Widget> _renderExploreMarks() {
    if (widget.exploreMarks.isEmpty) return const [];
    final screen = MediaQuery.of(context).size;
    return ExploreMarkLayer.build(widget.exploreMarks, _mapPosition,
        Offset(screen.width / 2, screen.height / 2), tileSize * _scale, screen);
  }

  /// The planned way of each travelling unit in [GameMap.travelRoutes].
  List<Widget> _renderTravelRoutes() {
    if (widget.travelRoutes.isEmpty) return const [];
    final screen = MediaQuery.of(context).size;
    final center = Offset(screen.width / 2, screen.height / 2);
    return [
      for (final route in widget.travelRoutes)
        if (widget.units.where((u) => u.id == route.unitId).firstOrNull case final unit?)
          ...TravelRouteLayer.build(route, unit.position, _mapPosition, center, tileSize * _scale, screen),
    ];
  }

  /// A flag on every tile an own unit is walking to.
  List<Widget> _renderTravelDestinations() {
    if (widget.travelDestinations.isEmpty) return const [];
    final size = tileSize * _scale;
    final screen = MediaQuery.of(context).size;
    final centerX = screen.width / 2;
    final centerY = screen.height / 2;
    return [
      for (final p in widget.travelDestinations.toSet())
        Positioned(
          key: ValueKey('travel-flag-${p.x}-${p.y}'),
          left: centerX + (p.x - _mapPosition.x) * size - size / 2,
          top: centerY + (p.y - _mapPosition.y) * size - size / 2,
          width: size,
          height: size,
          child: IgnorePointer(
            child: Center(child: Text('🚩', style: TextStyle(fontSize: size * 0.45))),
          ),
        ),
    ];
  }

  Widget _zoomButton(IconData icon, String tooltip, double factor) {
    return Material(
      color: Colors.black.withOpacity(0.65),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, color: Colors.white),
        onPressed: () => setState(() => _scale = (_scale * factor).clamp(minScale, maxScale)),
      ),
    );
  }

  // Check if multiple selectable objects exist at a position
  List<Map<String, dynamic>> _getSelectableObjectsAt(Position position) {
    final objects = <Map<String, dynamic>>[];
    
    // Check for buildings
    for (final building in widget.buildings) {
      if (building.position == position) {
        objects.add({
          'type': 'building',
          'id': building.id,
          'name': building.name,
          'object': building,
        });
      }
    }
    
    // Check for units
    for (final unit in widget.units) {
      if (unit.position == position) {
        objects.add({
          'type': 'unit',
          'id': unit.id,
          'name': unit.name,
          'object': unit,
        });
      }
    }
    
    return objects;
  }
  
  // Show selection dialog when multiple objects are at the same position
  void _showSelectionDialog(BuildContext context, Position position) {
    final objects = _getSelectableObjectsAt(position);
    
    if (objects.isEmpty) {
      // If no objects, just select the tile
      _tileTap(position);
      return;
    }
    
    if (objects.length == 1) {
      // If only one object, select it directly
      final object = objects.first;
      if (object['type'] == 'building') {
        widget.onBuildingTap(object['id']);
      } else if (object['type'] == 'unit') {
        widget.onUnitTap(object['id']);
      }
      return;
    }
    
    // Multiple objects - show selection dialog
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Auswahl'),
        content: SizedBox(
          width: double.minPositive,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: objects.length,
            itemBuilder: (context, index) {
              final object = objects[index];
              final icon = object['type'] == 'building' 
                  ? Icons.home_work 
                  : Icons.person;
                  
              return ListTile(
                leading: Icon(icon),
                title: Text(object['name']),
                subtitle: Text(object['type'] == 'building' ? 'Gebäude' : 'Einheit'),
                onTap: () {
                  Navigator.of(context).pop();
                  if (object['type'] == 'building') {
                    widget.onBuildingTap(object['id']);
                  } else if (object['type'] == 'unit') {
                    widget.onUnitTap(object['id']);
                  }
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              // Just select the tile instead
              _tileTap(position);
            }, 
            child: const Text('Kachel auswählen'),
          ),
        ],
      ),
    );
  }

  List<Widget> _renderVisibleTiles(Size screenSize) {
    final centerX = screenSize.width / 2;
    final centerY = screenSize.height / 2;
    final effectiveTileSize = tileSize * _scale;
    
    final visibleTiles = <Widget>[];
    
    // Determine visible area based on screen size and tile size
    final horizontalTiles = (screenSize.width / effectiveTileSize).ceil() + 2;
    final verticalTiles = (screenSize.height / effectiveTileSize).ceil() + 2;
    
    final minX = _mapPosition.x - horizontalTiles ~/ 2;
    final maxX = _mapPosition.x + horizontalTiles ~/ 2;
    final minY = _mapPosition.y - verticalTiles ~/ 2;
    final maxY = _mapPosition.y + verticalTiles ~/ 2;
    
    // Stellen Sie sicher, dass der sichtbare Bereich und ein Puffer um ihn herum existiert
    widget.map.ensureAreaExists(minX - 5, minY - 5, maxX + 5, maxY + 5);
    
    for (int y = minY; y <= maxY; y++) {
      for (int x = minX; x <= maxX; x++) {
        final position = Position(x: x, y: y);
        final tile = widget.map.getTile(position);
        
        // Calculate screen position
        final screenX = centerX + (x - _mapPosition.x) * effectiveTileSize;
        final screenY = centerY + (y - _mapPosition.y) * effectiveTileSize;
        
        // Check if this tile is selected
        final isSelected = widget.selectedTilePosition == position;
        
        // Prüfen, ob diese Position ein gültiges Bewegungsziel ist
        final isValidMoveTarget = widget.validMovePositions.contains(position);
        
        visibleTiles.add(
          Positioned(
            left: screenX - effectiveTileSize / 2,
            top: screenY - effectiveTileSize / 2,
            child: GestureDetector(
              onTap: () {
                // Check if there are multiple objects at this position
                final objectsAtPosition = _getSelectableObjectsAt(position);
                if (objectsAtPosition.length > 1) {
                  _showSelectionDialog(context, position);
                } else {
                  _tileTap(position);
                }
              },
              child: TileWidget(
                tile: tile.copyWith(isSelected: isSelected),
                size: effectiveTileSize,
                isValidMoveTarget: isValidMoveTarget,  // Die neue Eigenschaft übergeben
              ),
            ),
          ),
        );
      }
    }
    
    return visibleTiles;
  }
  
  List<Widget> _renderUnits() {
    final screenSize = MediaQuery.of(context).size;
    final centerX = screenSize.width / 2;
    final centerY = screenSize.height / 2;
    final effectiveTileSize = tileSize * _scale;
    
    final visibleUnits = <Widget>[];
    
    // Aircraft are drawn last and a little aside, so they never hide the
    // ground unit or ship beneath them.
    final ordered = [...widget.units]..sort((a, b) => (a.isAir ? 1 : 0).compareTo(b.isAir ? 1 : 0));
    for (final unit in ordered) {
      // Calculate screen position
      final screenX = centerX + 
          (unit.position.x - _mapPosition.x) * effectiveTileSize;
      final screenY = centerY + 
          (unit.position.y - _mapPosition.y) * effectiveTileSize;
      
      // Check if this unit is selected
      final isSelected = widget.selectedUnitId == unit.id;
      
      visibleUnits.add(
        Positioned(
          left: screenX - effectiveTileSize / 2 + (unit.isAir ? effectiveTileSize * 0.2 : 0),
          top: screenY - effectiveTileSize / 2 - (unit.isAir ? effectiveTileSize * 0.2 : 0),
          child: GestureDetector(
            onTap: () {
              // A selected land unit next to my boat boards it instead of
              // selecting the boat.
              if (widget.selectedUnitId != null &&
                  widget.selectedUnitId != unit.id &&
                  widget.validMovePositions.contains(unit.position)) {
                _tileTap(unit.position);
                return;
              }
              // Always check for multiple objects at this position first
              final objectsAtPosition = _getSelectableObjectsAt(unit.position);
              if (objectsAtPosition.length > 1) {
                _showSelectionDialog(context, unit.position);
              } else {
                widget.onUnitTap(unit.id);
              }
            },
            child: UnitWidget(
              unit: isSelected 
                  ? unit.copyWith(isSelected: true) 
                  : unit,
              size: effectiveTileSize,
              isEnemy: false,
              autoHarvest: widget.autoHarvestUnitIds.contains(unit.id),
              travelling: widget.travellingUnitIds.contains(unit.id),
            ),
          ),
        ),
      );
    }
    
    // Rendere feindliche Einheiten
    if (widget.enemyUnits != null) {
      for (final enemyUnit in widget.enemyUnits!) {
        // Calculate screen position
        final screenX = centerX + 
            (enemyUnit.position.x - _mapPosition.x) * effectiveTileSize;
        final screenY = centerY + 
            (enemyUnit.position.y - _mapPosition.y) * effectiveTileSize;
        
        visibleUnits.add(
          Positioned(
            left: screenX - effectiveTileSize / 2 + (enemyUnit.isAir ? effectiveTileSize * 0.2 : 0),
            top: screenY - effectiveTileSize / 2 - (enemyUnit.isAir ? effectiveTileSize * 0.2 : 0),
            child: GestureDetector(
              onTap: () {
                // Klick auf eine feindliche Einheit wählt die Kachel aus
                _tileTap(enemyUnit.position);
              },
              child: Stack(
                children: [
                  UnitWidget(
                    unit: enemyUnit,
                    size: effectiveTileSize,
                    isEnemy: true, // Markiere als Feind
                  ),
                  // Add attack indicator if player has selected a unit that can attack this enemy
                  if (widget.selectedUnitId != null && 
                      widget.units.any((u) => u.id == widget.selectedUnitId &&
                          u is CombatCapable &&
                          (u as CombatCapable).canAttackAt(enemyUnit.position)))
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.red, width: 2),
                          borderRadius: BorderRadius.circular(effectiveTileSize * 0.5),
                          color: Colors.red.withOpacity(0.3),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.gps_fixed,  // Using a crosshair icon
                            color: Colors.white,
                            size: effectiveTileSize * 0.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }
    }
    
    return visibleUnits;
  }
  
  List<Widget> _renderBuildings() {
    final screenSize = MediaQuery.of(context).size;
    final centerX = screenSize.width / 2;
    final centerY = screenSize.height / 2;
    final effectiveTileSize = tileSize * _scale;
    
    final visibleBuildings = <Widget>[];
    
    // Rendere Spielergebäude
    for (final building in widget.buildings) {
      // Calculate screen position
      final screenX = centerX + 
          (building.position.x - _mapPosition.x) * effectiveTileSize;
      final screenY = centerY + 
          (building.position.y - _mapPosition.y) * effectiveTileSize;
      
      // Check if this building is selected
      final isSelected = widget.selectedBuildingId == building.id;
      
      visibleBuildings.add(
        Positioned(
          left: screenX - effectiveTileSize / 2,
          top: screenY - effectiveTileSize / 2,
          child: GestureDetector(
            onTap: () {
              // A selected unit that can walk here moves onto the building
              // (own walls and buildings are passable) instead of selecting it.
              if (widget.selectedUnitId != null &&
                  widget.validMovePositions.contains(building.position)) {
                _tileTap(building.position);
                return;
              }
              print('Building tapped: ${building.id} at position (${building.position.x}, ${building.position.y})');
              // Check if there are multiple objects at this position
              final objectsAtPosition = _getSelectableObjectsAt(building.position);
              print('Objects at position: ${objectsAtPosition.length}');
              for (final obj in objectsAtPosition) {
                print('  - ${obj['type']}: ${obj['name']} (ID: ${obj['id']})');
              }
              // Always handle collision detection the same way for consistency
              if (objectsAtPosition.length > 1) {
                print('Showing selection dialog for multiple objects');
                _showSelectionDialog(context, building.position);
              } else {
                print('Calling onBuildingTap with building ID: ${building.id}');
                widget.onBuildingTap(building.id);
              }
            },
            child: BuildingWidget(
              building: building,
              isSelected: isSelected,
              size: effectiveTileSize,
              isEnemy: false,
            ),
          ),
        ),
      );
    }
    
    // Rendere feindliche Gebäude
    if (widget.enemyBuildings != null) {
      for (final enemyBuilding in widget.enemyBuildings!) {
        // Calculate screen position
        final screenX = centerX + 
            (enemyBuilding.position.x - _mapPosition.x) * effectiveTileSize;
        final screenY = centerY + 
            (enemyBuilding.position.y - _mapPosition.y) * effectiveTileSize;
        
        visibleBuildings.add(
          Positioned(
            left: screenX - effectiveTileSize / 2,
            top: screenY - effectiveTileSize / 2,
            child: GestureDetector(
              onTap: () {
                // Klick auf ein feindliches Gebäude wählt die Kachel aus
                _tileTap(enemyBuilding.position);
              },
              child: Stack(
                children: [
                  BuildingWidget(
                    building: enemyBuilding,
                    isSelected: false,
                    size: effectiveTileSize,
                    isEnemy: true, // Markiere als Feind
                  ),
                  // Add attack indicator if player has selected a unit that can attack this enemy
                  if (widget.selectedUnitId != null && 
                      widget.units.any((u) => u.id == widget.selectedUnitId &&
                          u is CombatCapable &&
                          (u as CombatCapable).canAttackAt(enemyBuilding.position)))
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.red, width: 2),
                          borderRadius: BorderRadius.circular(effectiveTileSize * 0.15),
                          color: Colors.red.withOpacity(0.3),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.gps_fixed,
                            color: Colors.white,
                            size: effectiveTileSize * 0.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }
    }
    
    return visibleBuildings;
  }
  
  // Diese Methode kann verwendet werden, um zu einer bestimmten Position zu springen
  void jumpToPosition(Position position) {
    setState(() {
      _mapPosition = position;
    });
  }
  
  // Debugging helper method - uncomment in the build method to see grid overlay
  /*Widget _buildGridOverlay(Size screenSize) {
    return CustomPaint(
      size: screenSize,
      painter: GridPainter(
        cameraPosition: _mapPosition,
        tileSize: tileSize * _scale,
        screenCenter: Offset(screenSize.width / 2, screenSize.height / 2),
      ),
    );
  }*/
}

class GridPainter extends CustomPainter {
  final Position cameraPosition;
  final double tileSize;
  final Offset screenCenter;
  
  GridPainter({
    required this.cameraPosition,
    required this.tileSize,
    required this.screenCenter,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    
    // Determine how many grid lines to draw based on screen size
    final horizontalLines = (size.height / tileSize).ceil() + 2;
    final verticalLines = (size.width / tileSize).ceil() + 2;
    
    // Draw horizontal lines
    for (int i = -horizontalLines ~/ 2; i <= horizontalLines ~/ 2; i++) {
      final y = screenCenter.dy + i * tileSize;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    
    // Draw vertical lines
    for (int i = -verticalLines ~/ 2; i <= verticalLines ~/ 2; i++) {
      final x = screenCenter.dx + i * tileSize;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}

/// The terrain of the visible tiles as coloured squares.
class _TerrainPainter extends CustomPainter {
  final TileMap map;
  final Position center;
  final double tileSize;
  final Position? selected;
  final List<Position> moves;

  /// The screen size: tile [center] is drawn in its middle, where the units,
  /// the tiles of the closer zoom and taps place it too (not in the middle
  /// of the map area, which is smaller).
  final Size screen;

  _TerrainPainter({
    required this.map,
    required this.center,
    required this.tileSize,
    required this.screen,
    required this.selected,
    required this.moves,
  });

  static const _colors = {
    TileType.grass: Color(0xFF81C784),
    TileType.forest: Color(0xFF2E7D32),
    TileType.water: Color(0xFF42A5F5),
    TileType.mountain: Color(0xFF757575),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final columns = (screen.width / tileSize).ceil() + 2;
    final rows = (screen.height / tileSize).ceil() + 2;
    for (var dy = -rows ~/ 2; dy <= rows ~/ 2; dy++) {
      for (var dx = -columns ~/ 2; dx <= columns ~/ 2; dx++) {
        final p = Position(x: center.x + dx, y: center.y + dy);
        paint.color = _colors[map.getTile(p).type] ?? Colors.black;
        final rect = Rect.fromLTWH(
          screen.width / 2 + dx * tileSize - tileSize / 2,
          screen.height / 2 + dy * tileSize - tileSize / 2,
          tileSize + 0.5,
          tileSize + 0.5,
        );
        canvas.drawRect(rect, paint);
      }
    }
    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final p in moves) {
      mark.color = Colors.greenAccent;
      canvas.drawRect(_rectOf(p, size), mark);
    }
    if (selected != null) {
      mark.color = Colors.yellow;
      canvas.drawRect(_rectOf(selected!, size), mark);
    }
  }

  Rect _rectOf(Position p, Size size) => Rect.fromLTWH(
        screen.width / 2 + (p.x - center.x) * tileSize - tileSize / 2,
        screen.height / 2 + (p.y - center.y) * tileSize - tileSize / 2,
        tileSize,
        tileSize,
      );

  @override
  bool shouldRepaint(covariant _TerrainPainter old) => true;
}
