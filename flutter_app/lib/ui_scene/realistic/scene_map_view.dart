import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../widgets/founding_view.dart' show FoundingNote;
import '../../ui3d/widgets/free_view.dart' show paintedRects;
import '../camera/camera_handover.dart';
import '../camera/scene_reveal.dart';
import '../camera/map_camera.dart';
import '../controls/scene_map_controls.dart';
import '../camera/view_geometry.dart';
import '../input/tap_dispatcher.dart';
import '../look/look_applier.dart';
import '../look/look_preset.dart';
import '../map_render_input.dart';
import '../models/objects/badge_plan.dart';
import '../models/objects_layer.dart';
import '../quality/frame_governor.dart';
import '../quality/map_quality.dart';
import '../quality/quality_profile.dart';
import '../quality/session_watch.dart';
import '../props/props_layer.dart';
import '../walls/walls_layer.dart';
import '../../ui3d/widgets/map_still.dart';
import '../scene_layer.dart';
import '../terrain/terrain_layer.dart';
import '../terrain/terrain_height.dart';
import 'frame_pacer.dart';
import 'scene_gate.dart';
import 'scene_debug.dart';
import 'scene_layers.dart';
import 'unit_badges_painter.dart';

/// The map in the 3D engine: the layers (terrain, plants, buildings and units)
/// seen through a camera the player moves (drag, pinch, wheel, glide), with taps
/// resolved by a ray to the ground and to the models.
class SceneMapView extends StatefulWidget {
  final MapRenderInput input;

  const SceneMapView({super.key, required this.input});

  @override
  State<SceneMapView> createState() => _SceneMapViewState();
}

class _SceneMapViewState extends State<SceneMapView> {
  final Scene _scene = Scene();
  late final SceneMapCamera _camera;
  final ValueNotifier<List<PlacedBadge>> _badges = ValueNotifier(const []);
  CameraHandover? _handover;
  List<SceneLayer> _layers = const [];
  bool _disposed = false;
  bool _attached = false;
  double _time = 0;
  final SceneViewController _viewController = SceneViewController();
  /// The quality level of this showing. A level that goes down while the map runs changes the picture's size and effects
  /// at once; what the layers were built with (textures, plants) follows at the next showing.
  final MapQualityControl _quality = MapQualityControl.instance;
  late QualityProfile _profile = _quality.profile;
  late final LookApplier _look = LookApplier(LookPreset.day, quality: _profile);
  final FrameGovernor _governor = FrameGovernor();
  double _gameChangedAt = -1e9;
  MapSessionWatch? _watch;

  // Gesture state.
  Offset _lastFocal = Offset.zero;
  double _lastScale = 1;
  bool _drawing = false;

  String? _foundingNote;
  Timer? _noteTimer;

  @override
  void initState() {
    super.initState();
    _camera = SceneMapCamera(
      start: widget.input.map.cameraPosition,
      // Water is drawn at level 0, a tap on it is a tap on the surface.
      heightAt: (x, z) => math.max(TerrainHeight.waterLevel, TerrainHeight.at(widget.input.map.map, x, z)),
    )
      // As close as the classic map starts.
      ..setControllerZoom(1);
    // The badges follow the camera at once: a map at a low frame rate draws the 3D picture along.
    _camera.addListener(() {
      if (_frameCap != null) _viewController.requestFrame(settleFrames: 1);
    });
    final controller = widget.input.map.controller;
    // A map that takes over the view of another one (the style was switched) stays where the player looked.
    // (on a change of the quality level the new map is built while the old one still holds the controller)
    final takesOver = controller?.leftView != null || controller?.jumpToPosition != null;
    if (controller != null) {
      _handover = CameraHandover(controller, _camera, onMove: _moved, reveal: _reveal, toScreen: (local) {
        final box = mounted ? context.findRenderObject() : null;
        return box is RenderBox && box.attached && box.hasSize ? box.localToGlobal(local) : null;
      });
    }
    // What is selected already (the settler of a new game, chosen before this map was built) is brought into view; on a
    // switch of the style only out from under the panels, not from where the player has taken the view.
    final map = widget.input.map;
    if (map.selectedUnitId != null || map.selectedBuildingId != null) {
      takesOver ? _reveal.queue.ask() : _reveal.selectionChanged();
    }
    widget.input.covered?.addListener(_reveal.coveredChanged);
    // A big plane far below the terrain: what shows at the edge of the world.
    _scene.add(Node(
      mesh: Mesh(PlaneGeometry(width: 4000, depth: 4000, segmentsX: 1, segmentsZ: 1), _ground()),
    )
      ..position = vm.Vector3(0, -2, 0)
      ..receivesShadows = false
      ..shadowCastingMode = ShadowCastingMode.off);
    _attachLayers().catchError((Object e, StackTrace st) {
      debugPrint('Realistic map layers failed: $e');
    });
    _look.apply(_scene);
    _watch = MapSessionWatch(_quality,
        onLighter: _lighten,
        onGiveUp: (reason) {
          if (mounted) SceneGate.fail(context, reason);
        });
  }

  /// The level went down while the map runs.
  void _lighten() {
    if (!mounted) return;
    setState(() {
      _profile = _quality.profile;
      _look.quality = _profile;
      _look.apply(_scene);
      _motionScale = _newMotionScale();
      _motionFactor = 1;
      _pacer = _newPacer();
    });
    _governor.reset();
    releaseTransientRenderTargets();
  }

  static PhysicallyBasedMaterial _ground() => PhysicallyBasedMaterial()
    ..roughnessFactor = 0.95
    ..metallicFactor = 0.0
    ..setBaseColor(const Rgba(0.38, 0.54, 0.26));

  Future<void> _attachLayers() async {
    final layers = await buildSceneLayers(badges: _badges, quality: _profile);
    if (_disposed) {
      for (final layer in layers) {
        layer.dispose();
      }
      return;
    }
    _layers = layers;
    _attached = true;
    // The ground first (it is quick and everything stands on it), then all other
    // layers at once; each one starts working as soon as it is ready, so the ground
    // shows while the models still load.
    Future<void> attach(SceneLayer layer) => layer.attach(_scene).then((_) {
          if (_disposed) return;
          _ready.add(layer);
          // ignore: avoid_print
          if (SceneDebug.showFps) print('scene-stats ready ${layer.name} after ${_wall.elapsedMilliseconds} ms');
        }).catchError((Object e, StackTrace st) {
          debugPrint('Realistic map layer ${layer.name} failed: $e');
        });
    final first = layers.whereType<TerrainLayer>().toList();
    await Future.wait([for (final l in first) attach(l)]);
    if (_disposed) return;
    await Future.wait([for (final l in layers) if (!first.contains(l)) attach(l)]);
  }

  /// Layers whose models and resources are loaded.
  final Set<SceneLayer> _ready = {};

  /// Moves the view so that what is selected stands free of the panels.
  late final SceneReveal _reveal = SceneReveal(
      camera: _camera,
      input: () => widget.input,
      wake: _wake,
      controls: () => paintedRects(_controlsKey.currentContext?.findRenderObject()));
  final GlobalKey _controlsKey = GlobalKey(debugLabel: 'sceneControls');

  /// A touch that stopped a move of the map's own does nothing else.
  bool _swallowTap = false;

  @override
  void didUpdateWidget(SceneMapView old) {
    super.didUpdateWidget(old);
    if (old.input.covered != widget.input.covered) {
      old.input.covered?.removeListener(_reveal.coveredChanged);
      widget.input.covered?.addListener(_reveal.coveredChanged);
    }
    final was = old.input.map.cameraPosition, now = widget.input.map.cameraPosition;
    if (was != now && !_reveal.queue.waitsFor(now)) {
      _reveal.sentAway();
      _camera.flyTo(now);
    }
    // The card of an attack opens or looks at another target: unit and target come out from under it.
    if (widget.input.focusTarget != null && widget.input.focusTarget != old.input.focusTarget) _reveal.attackChanged();
    final before = old.input.map, after = widget.input.map;
    if ((after.selectedUnitId != null && after.selectedUnitId != before.selectedUnitId) ||
        (after.selectedBuildingId != null && after.selectedBuildingId != before.selectedBuildingId)) {
      _reveal.selectionChanged();
    }
    if (!identical(old.input.map, widget.input.map)) {
      _pacer.noteChange(_now);
      _gameChangedAt = _now;
      // A change shows at once, also on a map that stood still; not during fast rounds, which are
      // paced on purpose. The build that follows reads the new limit.
      if (!_pacer.fastRounds(_now)) {
        _pacer.wake(_now);
        _frameCap = null;
        _syncPaceTimer();
      }
    }
  }

  /// The frame rate readout of `?fps=1` (see [SceneDebug]).
  final ValueNotifier<String> _fps = ValueNotifier('');
  int _fpsFrames = 0;
  double _fpsStart = 0;

  /// Lowers the frame rate while nothing happens (see [FramePacer]).
  late FramePacer _pacer = _newPacer();
  FramePacer _newPacer() => FramePacer(
      idleFps: SceneDebug.idleFps ?? _profile.idleFps,
      staticFps: SceneDebug.staticFps ?? _profile.staticFps,
      fastFps: SceneDebug.fastFps);
  final Stopwatch _wall = Stopwatch()..start();
  double? _frameCap;

  double get _now => _wall.elapsedMicroseconds / 1e6;

  /// While the frame rate is limited the engine's ticker is asleep and this timer asks for each frame. The engine's own limit
  /// (`SceneView.maxFrameRate`) cannot sleep when the display delivers frames more than 25 ms apart (a loaded graphics card,
  /// a 30 Hz display), and then the map renders and composes a frame at every display frame without being asked to.
  Timer? _paceTimer;
  double? _paceTimerRate;

  void _syncPaceTimer() {
    final rate = _frameCap;
    if (rate == _paceTimerRate) return;
    _paceTimerRate = rate;
    _paceTimer?.cancel();
    _paceTimer = null;
    if (rate == null || rate <= 0) return;
    _paceTimer = Timer.periodic(Duration(microseconds: (1e6 / rate).round()), (_) {
      if (mounted && _frameCap != null) _viewController.requestFrame(settleFrames: 1);
    });
  }

  double _lastTickAt = -1;
  bool _lastTickFull = false;

  /// The player touched the map: back to the full frame rate at once.
  void _wake() {
    _pacer.wake(_now);
    if (_frameCap != null && mounted) {
      setState(() => _frameCap = null);
      _syncPaceTimer();
    }
  }

  /// The map stands still while rounds run on their own (see [MapStill]): what moves by itself is frozen, and the
  /// [FramePacer] then treats it as the still picture it is. Frames go on at that low rate: parts of the scene are built a
  /// slice per frame.
  bool _still = false;

  /// The time what moves stands at while the map is still.
  double? _stillAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MapStill.of(context);
    if (still == _still) return;
    _still = still;
    _stillAt = null;
    // (moving again, or standing from the next frame on: either way a frame is due now)
    _wake();
  }

  /// The device's pixel ratio, but at most [SceneDebug.maxPixelRatio]: a phone at 3x
  /// draws 2.25x fewer pixels at 2.25, which is hardly seen under the fog, bloom and
  /// focus blur, and the graphics card is the limit there.
  double? _pixelRatio(BuildContext context) {
    final full = _profile.pixelRatio(View.of(context).devicePixelRatio, _viewSize.width, _viewSize.height,
        cap: SceneDebug.maxPixelRatio);
    return full * _motionFactor;
  }

  Size _viewSize = Size.zero;

  late MotionScale _motionScale = _newMotionScale();
  MotionScale _newMotionScale() => MotionScale(scale: SceneDebug.moveScale ?? _profile.moveScale);
  Timer? _releaseTimer;
  double _motionFactor = 1;

  /// Names of the layers with something moving by itself, joined by "+", or "still" (for the `?fps=1` readout).
  String _movingLayers() {
    final names = [
      for (final l in _layers)
        if (l is AnimatedLayer && (l as AnimatedLayer).animating) l.name.replaceAll(' ', '-'),
    ];
    return names.isEmpty ? 'still' : names.join('+');
  }

  void _updatePace() {
    final busy = _layers.any((l) => !_ready.contains(l) || (l is BusyLayer && (l as BusyLayer).busy));
    // Fast rounds keep at least the idle rate (as far as `FramePacer` allows): a change there does not wake the map, so
    // the next frame of the rate is when a unit that set off is seen.
    final animating = !_still &&
        (_pacer.fastRounds(_now) || _layers.any((l) => l is AnimatedLayer && (l as AnimatedLayer).animating));
    final cap = _pacer.capAt(_now, moving: _camera.moving, busy: busy, animating: animating, frameSeconds: _fullFrameSeconds);
    final factor = _motionScale.factorAt(_now, flying: _camera.moving);
    if ((cap != _frameCap || factor != _motionFactor) && mounted) {
      final resized = factor != _motionFactor;
      setState(() {
        _frameCap = cap;
        _motionFactor = factor;
      });
      _syncPaceTimer();
      // The engine pools the render targets of every size (and shadow atlas shape) a frame has needed. Creating a set costs
      // a few hundred milliseconds of waiting for the graphics card, so the pools are given back only when the view has
      // been still for a while (the stall then falls where nobody moves), never in the middle of a drag or zoom, where it
      // would be paid twice: for the release and again for the set the next frame needs.
      if (resized) {
        _releaseTimer?.cancel();
        if (factor == 1 && SceneDebug.releaseDelayMs >= 0) {
          _releaseTimer = Timer(Duration(milliseconds: SceneDebug.releaseDelayMs), releaseTransientRenderTargets);
        }
      }
    }
  }

  /// How long a frame takes at full speed (smoothed), to size the fast-round rate.
  double _fullFrameSeconds = 0;

  void _tick(Duration elapsed, double dt) {
    // The engine's clock stands still while its ticker sleeps, so the time and the step come from the wall clock.
    final now = _now;
    dt = _lastTickAt < 0 ? 0 : now - _lastTickAt;
    _lastTickAt = now;
    _time = now;
    // Only frames drawn without a limit, after one that was also drawn without a limit, say what a frame costs.
    final steady = _frameCap == null && _lastTickFull;
    _lastTickFull = _frameCap == null;
    if (steady && dt > 0 && dt < 2) {
      _fullFrameSeconds = _fullFrameSeconds == 0 ? dt : _fullFrameSeconds * 0.9 + dt * 0.1;
    }
    final loading = _layers.isEmpty || _layers.any((l) => !_ready.contains(l));
    final busy = _layers.any((l) => l is BusyLayer && (l as BusyLayer).busy);
    _watch?.tick(now, loading: loading || busy);
    // Only "Auto" moves down on its own; frames of a map in a hidden tab do not count.
    final shown = WidgetsBinding.instance.lifecycleState;
    if (steady &&
        !loading &&
        !_still &&
        now - _gameChangedAt > FrameGovernor.changeSeconds &&
        !_pacer.fastRounds(now) &&
        (shown == null || shown == AppLifecycleState.resumed) &&
        _quality.setting == MapQuality.auto &&
        _profile.tier != QualityTier.low) {
      if (_governor.add(dt, busy: busy)) {
        _quality.stepDown().then((changed) {
          if (changed) _lighten();
        });
      }
    }
    if (SceneDebug.showFps) {
      _fpsFrames++;
      if (_time - _fpsStart >= 1) {
        final fps = _fpsFrames / (_time - _fpsStart);
        final props = _layers.whereType<PropsLayer>().firstOrNull;
        final objects = _layers.whereType<ObjectsLayer>().firstOrNull;
        final walls = _layers.whereType<WallsLayer>().firstOrNull;
        final terrain = _layers.whereType<TerrainLayer>().firstOrNull;
        _fps.value = '${fps.toStringAsFixed(1)} fps  ${(1000 / fps).toStringAsFixed(0)} ms'
            '${props == null ? '' : '\nprops ${props.meshCount} far ${props.farCount}'}'
            '${objects == null ? '' : '\nobjects ${objects.objectCount} parts ${objects.partCount}'}'
            '${walls == null ? '' : '\nwalls ${walls.partCount}'}'
            '${terrain == null ? '' : '\nground ${terrain.chunkCount} tex ${terrain.texturedCount} detail ${terrain.detailCount} cache ${terrain.cachedCount}'}'
            '\nratio ${(_pixelRatio(context) ?? 0).toStringAsFixed(2)}'
            '\npace ${_frameCap == null ? 'full' : _frameCap!.toStringAsFixed(1)} ${_movingLayers()}';
        // ignore: avoid_print
        print('scene-stats ${_fps.value}');
        _fpsFrames = 0;
        _fpsStart = _time;
      }
    }
    // A frame that took long (the graphics card was waited for) delays the input that came in meanwhile: a movement that was
    // going on is not over just because the clock moved on.
    if (steady && dt > MotionScale.stallSeconds) _motionScale.stalled(_now, dt);
    // A flight goes on in small steps also after a long frame (a map at rest draws few), or the view would jump.
    _camera.tick(_camera.moving ? math.min(dt, 0.05) : dt);
    _look.updateFocus(_scene, (_camera.eye - _camera.lookAt).length);
    if (!_attached) return;
    final frame = SceneFrame(
        input: widget.input,
        center: _camera.centerTile,
        viewRadius: _camera.viewRadius,
        time: _time,
        zoom: _camera.zoom,
        motionTime: _still ? _stillAt ??= _time : _time,
        still: _still,
        view: _camera.viewVolume);
    for (final layer in _layers) {
      if (_ready.contains(layer)) layer.update(frame);
    }
    _updatePace();
  }

  @override
  void dispose() {
    _disposed = true;
    _watch?.dispose();
    _noteTimer?.cancel();
    _releaseTimer?.cancel();
    _paceTimer?.cancel();
    _fps.dispose();
    _handover?.release();
    widget.input.covered?.removeListener(_reveal.coveredChanged);
    _reveal.dispose();
    for (final layer in _layers) {
      layer.dispose();
    }
    _scene.dispose();
    _camera.dispose();
    _badges.dispose();
    super.dispose();
  }

  Camera _engineCamera(Duration _) => PerspectiveCamera(
        position: _camera.eye,
        target: _camera.lookAt,
        fovRadiansY: ViewGeometry.fovY,
      );

  // Input ------------------------------------------------------------------------

  TapDispatcher get _taps => TapDispatcher(widget.input, _camera);

  void _onScaleStart(ScaleStartDetails d) {
    _wake();
    _reveal.gesturing = true;
    _reveal.playerMoved();
    _camera.stopMotion();
    _lastFocal = d.localFocalPoint;
    _lastScale = 1;
    final plan = widget.input.planInput;
    if (plan?.onDragStart != null && d.pointerCount == 1) {
      final tile = _camera.tileAt(d.localFocalPoint);
      if (tile != null) {
        _drawing = true;
        plan!.onDragStart!(tile);
      }
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    _wake();
    if (_drawing) {
      if (d.pointerCount > 1) {
        // A second finger: it was a pinch after all.
        _drawing = false;
        widget.input.planInput?.onDragEnd?.call();
      } else {
        final tile = _camera.tileAt(d.localFocalPoint);
        if (tile != null) widget.input.planInput?.onDragUpdate?.call(tile);
        _lastFocal = d.localFocalPoint;
        return;
      }
    }
    _motionScale.moved(_now);
    if (d.scale != _lastScale && d.scale > 0 && _lastScale > 0) {
      _camera.zoomAt(d.localFocalPoint, d.scale / _lastScale);
      _lastScale = d.scale;
    }
    _camera.panByScreen(d.localFocalPoint - _lastFocal, _lastFocal);
    _lastFocal = d.localFocalPoint;
  }

  void _onScaleEnd(ScaleEndDetails d) {
    _wake();
    _reveal.gesturing = false;
    if (_drawing) {
      _drawing = false;
      widget.input.planInput?.onDragEnd?.call();
      return;
    }
    // Glide only after a swipe with one finger (or the mouse), not after a pinch.
    if (_lastScale != 1 || d.pointerCount > 1 || !TickerMode.valuesOf(context).enabled) return;
    _camera.fling(d.velocity.pixelsPerSecond);
  }

  /// The mouse wheel zooms; on a touchpad two fingers move the map and a
  /// pinch zooms (in a browser these arrive as signals, not as gestures).
  void _onPointerSignal(PointerSignalEvent e) {
    _wake();
    if (e is! PointerScrollEvent && e is! PointerScaleEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (event) {
      _reveal.playerMoved();
      _moved();
      _camera.stopMotion();
      if (event is PointerScaleEvent) {
        _camera.zoomAt(event.localPosition, event.scale);
      } else if (event is PointerScrollEvent) {
        if (event.kind == PointerDeviceKind.trackpad) {
          _camera.panByScreen(-event.scrollDelta, event.localPosition);
        } else {
          _camera.zoomAt(event.localPosition, math.exp(-event.scrollDelta.dy / 400));
        }
      }
    });
  }

  /// The player moves the view by key, wheel or touchpad.
  void _moved() {
    _wake();
    _motionScale.moved(_now);
  }

  void _onTapUp(TapUpDetails d) {
    _wake();
    if (_swallowTap) {
      _swallowTap = false;
      return;
    }
    final plan = widget.input.planInput;
    if (plan != null) {
      final tile = _camera.tileAt(d.localPosition);
      if (tile != null) {
        if (_touch) HapticFeedback.selectionClick();
        plan.onTap(tile);
      }
      return;
    }
    final tap = _taps.resolve(d.localPosition);
    if (tap == null) return;
    if (_touch) HapticFeedback.selectionClick();
    _taps.dispatch(context, tap, onTile: _foundingNoteFor);
  }

  bool get _touch => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  /// A tap on a tile while a settler is selected: says what is wrong when the
  /// tile is too close to a city.
  void _foundingNoteFor(Position p) {
    final text = widget.input.map.founding?.messageAt(p);
    _noteTimer?.cancel();
    if (text != null || _foundingNote != null) setState(() => _foundingNote = text);
    if (text != null) {
      _noteTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _foundingNote = null);
      });
    }
  }

  /// The point on the ground, or on the water, in the middle of the tile [at].
  vm.Vector3 _onGround(Position at) => vm.Vector3(at.x.toDouble(),
      math.max(TerrainHeight.waterLevel, TerrainHeight.at(widget.input.map.map, at.x.toDouble(), at.y.toDouble())), at.y.toDouble());

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        _camera.setView(box.biggest, widget.input.controlsInsets);
        if (box.biggest != _viewSize) {
          // A turned device or a resized window shows other things: at the full rate until the layers have looked.
          _viewSize = box.biggest;
          _pacer.wake(_now);
          _frameCap = null;
          _syncPaceTimer();
        }
        return Listener(
          onPointerSignal: _onPointerSignal,
          onPointerDown: (e) {
            _wake();
            _swallowTap = _reveal.autoFlying;
            _reveal.queue.pointerDown(e.pointer);
            _camera.stopMotion();
          },
          onPointerUp: (e) => _reveal.queue.pointerGone(e.pointer),
          onPointerCancel: (e) => _reveal.queue.pointerGone(e.pointer),
          onPointerMove: (_) => _wake(),
          onPointerHover: (_) => _wake(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            onTapUp: _onTapUp,
            child: Stack(fit: StackFit.expand, children: [
              SceneView(
                _scene,
                controller: _viewController,
                cameraBuilder: _engineCamera,
                onTick: _tick,
                // Limited: one frame per request of the timer, then the ticker sleeps; else a frame at every display frame.
                renderMode: _frameCap == null ? SceneRenderMode.continuous : SceneRenderMode.onDemand,
                settleFrames: 1,
                pixelRatio: _pixelRatio(context),
              ),
              IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                      key: const ValueKey('unit-badges'),
                      painter: UnitBadgesPainter(
                          camera: _camera,
                          badges: _badges,
                          general: widget.input.map.eventMarks?.general,
                          places: [for (final p in widget.input.map.signs) (p, _onGround(p.at))],
                          marks: [
                            for (final a in widget.input.map.arrivals) _onGround(a.place),
                            for (final w in widget.input.map.waiting) _onGround(w.place),
                          ],
                          textScaler: MediaQuery.textScalerOf(context),
                          gather: widget.input.map.gather)),
                ),
              ),
              if (!widget.input.ending)
                KeyedSubtree(
                    key: _controlsKey,
                    child: SceneMapControls(input: widget.input, camera: _camera, onMoved: _reveal.playerMoved)),
              if (_foundingNote != null) FoundingNote(_foundingNote!),
              if (SceneDebug.showFps)
                Positioned(
                  left: 8,
                  top: 260,
                  child: IgnorePointer(
                    child: ValueListenableBuilder<String>(
                      valueListenable: _fps,
                      builder: (_, text, _) => DecoratedBox(
                        decoration: BoxDecoration(color: const Color(0xAA000000), borderRadius: BorderRadius.circular(4)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        );
      });
}
