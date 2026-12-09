import 'dart:math' as math;

import 'package:flutter/gestures.dart';
// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:game_core/game_core.dart';

import '../../widgets/game_map.dart' show GameMap, GameMapController;
import '../../widgets/mini_map.dart';
import '../camera/iso_camera.dart';
import '../input/picking.dart';
import '../render/terrain_field.dart';
import '../render/terrain_layer_painter.dart';
import '../render/terrain_renderer.dart';

/// The map drawn as a tilted 3D landscape. A drop-in replacement of
/// [GameMap]: the same parameters, the same callbacks, the same controller.
///
/// It only reads what it is given and reports taps through the callbacks; it
/// never changes the game. If drawing fails it shows [fallback] (usually the
/// 2D map) instead and calls [onFallback] once.
class GameMap3D extends StatefulWidget {
  final TileMap map;
  final List<Unit> units;
  final List<Building> buildings;
  final Position cameraPosition;
  final String? selectedUnitId;
  final String? selectedBuildingId;
  final Position? selectedTilePosition;
  final List<Position> validMovePositions;
  final List<Position> mines;
  final Function(Position) onTileTap;
  final Function(String) onUnitTap;
  final Function(String) onBuildingTap;
  final GameMapController? controller;
  final List<Unit>? enemyUnits;
  final List<Building>? enemyBuildings;
  final ExploredArea? explored;

  /// Shown instead of the 3D map if it fails.
  final Widget? fallback;

  /// Called once when the 3D map gave up and shows [fallback].
  final void Function(Object error)? onFallback;

  const GameMap3D({
    super.key,
    this.controller,
    required this.map,
    required this.units,
    required this.buildings,
    required this.cameraPosition,
    this.selectedUnitId,
    this.selectedBuildingId,
    this.selectedTilePosition,
    this.validMovePositions = const [],
    this.mines = const [],
    required this.onTileTap,
    required this.onUnitTap,
    required this.onBuildingTap,
    this.enemyUnits,
    this.enemyBuildings,
    this.explored,
    this.fallback,
    this.onFallback,
  });

  /// The 3D map with everything [map] was given; [map] itself is the
  /// fallback.
  factory GameMap3D.fromGameMap(GameMap map, {Key? key, void Function(Object error)? onFallback}) => GameMap3D(
        key: key,
        controller: map.controller,
        map: map.map,
        units: map.units,
        buildings: map.buildings,
        cameraPosition: map.cameraPosition,
        selectedUnitId: map.selectedUnitId,
        selectedBuildingId: map.selectedBuildingId,
        selectedTilePosition: map.selectedTilePosition,
        validMovePositions: map.validMovePositions,
        mines: map.mines,
        onTileTap: map.onTileTap,
        onUnitTap: map.onUnitTap,
        onBuildingTap: map.onBuildingTap,
        enemyUnits: map.enemyUnits,
        enemyBuildings: map.enemyBuildings,
        explored: map.explored,
        fallback: map,
        onFallback: onFallback,
      );

  @override
  State<GameMap3D> createState() => GameMap3DState();
}

class GameMap3DState extends State<GameMap3D> with TickerProviderStateMixin {
  late IsoCamera _camera;
  final TerrainRenderer _terrain = TerrainRenderer();
  final RepaintTick _tick = RepaintTick();

  /// Flight of the camera to a new place.
  late final AnimationController _flight;
  (double, double) _flightFrom = (0, 0);
  (double, double) _flightTo = (0, 0);

  Offset _lastFocal = Offset.zero;
  double _lastScale = 1;
  Object? _failure;

  /// The camera (for tests and the screen around the map).
  IsoCamera get camera => _camera;

  @override
  void initState() {
    super.initState();
    _camera = IsoCamera.atTile(widget.cameraPosition.x, widget.cameraPosition.y, zoom: IsoCamera.fromFlatZoom);
    _flight = AnimationController(vsync: this, duration: const Duration(milliseconds: 450))
      ..addListener(_onFlight);
    _attach(widget.controller);
  }

  @override
  void didUpdateWidget(GameMap3D old) {
    super.didUpdateWidget(old);
    if (old.cameraPosition != widget.cameraPosition) flyTo(widget.cameraPosition);
    if (old.controller != widget.controller) _attach(widget.controller);
    if (old.map.seed != widget.map.seed) _terrain.clear();
  }

  void _attach(GameMapController? c) {
    if (c == null) return;
    c.jumpToPosition = flyTo;
    c.setZoom = (z) => setState(() => _camera.zoom = (z * IsoCamera.fromFlatZoom).clamp(IsoCamera.minZoom, IsoCamera.maxZoom));
  }

  @override
  void dispose() {
    _flight.dispose();
    _terrain.dispose();
    _tick.dispose();
    super.dispose();
  }

  /// Moves the view smoothly so that tile [p] is in the middle.
  void flyTo(Position p) {
    if (!mounted) return;
    _flightFrom = (_camera.centerX, _camera.centerY);
    _flightTo = (p.x + 0.5, p.y + 0.5);
    final far = (_flightTo.$1 - _flightFrom.$1).abs() + (_flightTo.$2 - _flightFrom.$2).abs() > 80;
    if (far || !TickerMode.valuesOf(context).enabled) {
      setState(() {
        _camera.centerX = _flightTo.$1;
        _camera.centerY = _flightTo.$2;
      });
      return;
    }
    _flight.forward(from: 0);
  }

  void _onFlight() {
    final t = Curves.easeInOutCubic.transform(_flight.value);
    setState(() {
      _camera.centerX = _flightFrom.$1 + (_flightTo.$1 - _flightFrom.$1) * t;
      _camera.centerY = _flightFrom.$2 + (_flightTo.$2 - _flightFrom.$2) * t;
    });
  }

  void _fail(Object error, StackTrace stack) {
    if (_failure != null) return;
    _failure = error;
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: '3D map'));
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {});
      widget.onFallback?.call(error);
    });
  }

  Tile _tileAt(int x, int y) => widget.map.getTileAt(x, y);

  int get _seenVersion {
    final e = widget.explored;
    if (e == null) return 0;
    return Object.hash(e.count, e.minX, e.maxX, e.minY, e.maxY);
  }

  // Input ----------------------------------------------------------------------

  void _onScaleStart(ScaleStartDetails d) {
    _flight.stop();
    _lastFocal = d.localFocalPoint;
    _lastScale = 1;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    setState(() {
      if (d.scale != _lastScale) {
        _camera.zoomAt(d.localFocalPoint, d.scale / _lastScale);
        _lastScale = d.scale;
      }
      _camera.panBy(d.localFocalPoint - _lastFocal);
      _lastFocal = d.localFocalPoint;
    });
  }

  void _onPointerSignal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(e, (event) {
        final s = event as PointerScrollEvent;
        setState(() => _camera.zoomAt(s.localPosition, math.exp(-s.scrollDelta.dy / 400)));
      });
    }
  }

  void _onTapUp(TapUpDetails d) {
    try {
      final base = _camera.screenToBase(d.localPosition);
      final tile = TilePicker.pick(base, TerrainField(_tileAt));
      widget.onTileTap(tile);
    } catch (e, s) {
      _fail(e, s);
    }
  }

  void _zoomBy(double factor) {
    setState(() => _camera.zoomAt(_camera.screenCenter, factor));
  }

  // Building -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_failure != null) {
      return widget.fallback ??
          const ColoredBox(
            color: Colors.black,
            child: Center(child: Text('The 3D map could not be drawn.', style: TextStyle(color: Colors.white))),
          );
    }
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      _camera.viewport = size;
      final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
      final explored = widget.explored;
      return Listener(
        onPointerSignal: _onPointerSignal,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: _onScaleStart,
          onScaleUpdate: _onScaleUpdate,
          onTapUp: _onTapUp,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: TerrainLayerPainter(
                      renderer: _terrain,
                      camera: _camera.copy(),
                      devicePixelRatio: dpr,
                      tileAt: _tileAt,
                      seen: explored == null ? null : (x, y) => explored.contains(Position(x: x, y: y)),
                      mapVersion: widget.map,
                      seenVersion: _seenVersion,
                      tick: _tick,
                      onError: _fail,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 10,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Position: (${_camera.centerTile.$1}, ${_camera.centerTile.$2})',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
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
              if (explored != null) _miniMap(explored),
            ],
          ),
        ),
      );
    });
  }

  Widget _miniMap(ExploredArea explored) {
    final (across, down) = _camera.viewTiles;
    final (cx, cy) = _camera.centerTile;
    return Positioned(
      left: 8,
      top: 8,
      child: MiniMap(
        map: widget.map,
        explored: explored,
        myBuildings: widget.buildings,
        myUnits: widget.units,
        enemyBuildings: widget.enemyBuildings ?? const [],
        camera: Position(x: cx, y: cy),
        viewTilesX: across,
        viewTilesY: down,
        onJump: flyTo,
      ),
    );
  }

  Widget _zoomButton(IconData icon, String tooltip, double factor) {
    return Material(
      color: Colors.black.withValues(alpha: 0.65),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, color: Colors.white),
        onPressed: () => _zoomBy(factor),
      ),
    );
  }
}
