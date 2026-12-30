import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:game_core/game_core.dart';

import '../../ui3d/widgets/free_view.dart';
import '../../ui3d/widgets/game_map_3d.dart' show GameMap3DState;
import '../../ui3d/widgets/reveal_queue.dart';
import '../../widgets/map_description.dart';
import '../map_render_input.dart';
import '../models/objects/sight_plan.dart';
import '../models/objects_layer.dart' show ObjectsLayer;
import 'map_camera.dart';

/// Keeps what is selected free of the panels on the realistic map, by the rules of the classic one (see [RevealQueue]):
/// after a selection, a jump of the engine or a changed panel the view moves once, only as far as needed, and never
/// against the player. "Free" counts the height of the ground and of the figure with its badge.
class SceneReveal {
  SceneReveal({required this.camera, required this.input, required this.wake, this.controls = _none});

  static List<Rect> _none() => const [];

  final SceneMapCamera camera;

  /// The map as it is drawn now.
  final MapRenderInput Function() input;

  /// Full frame rate from now on: the view is about to move.
  final void Function() wake;

  /// Where the map's own controls lie over it (on the screen).
  final List<Rect> Function() controls;

  late final RevealQueue queue = RevealQueue(_run);

  /// A finger or the mouse drags or zooms the map; it is not moved under it.
  bool gesturing = false;

  bool _autoFlight = false;

  /// A flight the map began by itself is under way: a touch stops it and does nothing else.
  bool get autoFlying => _autoFlight && camera.moving;

  /// A jump of the engine to [p]: what moves the view now ends, or the jump would be lost in a glide.
  void show(Position p) {
    camera.stopMotion();
    queue.show(p);
  }

  /// "Next unit" and the like.
  void reveal(Position p) {
    camera.stopGlide();
    queue.reveal(p);
  }

  /// The player has moved the view since the card of an attack opened or changed its target: a card that changes its
  /// size does not move it back.
  bool _movedSinceAttack = false;

  /// The card of an attack opened, or looks at another target: unit and target are to come out from under it.
  void attackChanged() {
    camera.stopGlide();
    _movedSinceAttack = false;
    queue.ask();
  }

  /// The view was sent somewhere by the screen: no longer a move of the map's own.
  void sentAway() => _autoFlight = false;

  /// The unit or building selected is another one than before.
  void selectionChanged() {
    camera.stopGlide();
    queue.selected();
  }

  /// A panel changed its size.
  void coveredChanged() {
    final i = input();
    if (i.holdView?.value ?? false) return;
    if (i.map.selectedUnitId != null || i.map.selectedBuildingId != null) queue.ask();
  }

  /// The player moves the view.
  void playerMoved() {
    _autoFlight = false;
    _movedSinceAttack = true;
    queue.playerMoved();
  }

  void dispose() => queue.dispose();

  void _run(RevealAsk ask) {
    final (:jump, :focus, :newSelection) = ask;
    final i = input();
    if (gesturing || camera.gliding) return;
    final map = i.map;
    final unit = map.units.where((u) => u.id == map.selectedUnitId).firstOrNull;
    final target = i.focusTarget;
    if (jump == null && target != null) {
      if (unit != null) _clearAttack(unit.position, target);
      return;
    }
    final city =
        map.buildings.where((b) => b.id == map.selectedBuildingId && b.type == BuildingType.cityCenter).firstOrNull;
    final at = jump ?? focus ?? unit?.position ?? city?.position;
    if (at == null) return;
    // (a selected city is revealed around its tile, also with units on it)
    final ofUnit = jump != null || focus != null || unit != null;
    final tile = ofUnit ? _drawnAt(map, at, i.passengers) : Offset(at.x.toDouble(), at.y.toDouble());
    if (!camera.hasView) {
      if (jump != null) _go(tile);
      return;
    }
    final ground = (camera.heightAt?.call(tile.dx, tile.dy) ?? 0) + (ofUnit ? _raisedAt(map, at, i.passengers) : 0);
    final view = Offset.zero & camera.viewSize;
    var centre = jump != null ? tile : camera.destination;
    var stands = camera.screenOf(tile, ground, at: centre);
    if (stands == null || !view.contains(stands)) {
      // What the player has moved off the screen is only brought back by a new selection.
      if (jump == null && !newSelection) return;
      centre = tile;
      stands = camera.screenOf(tile, ground, at: centre);
    }
    final blocked = [...?i.blocked?.measure(), ...controls()];
    final isCity = map.buildings.any((b) => b.position == at && b.type == BuildingType.cityCenter);
    final head = blocked
        .where((r) => r.top <= 1 && r.width > view.width / 2)
        .fold(0.0, (h, r) => math.max(h, r.bottom));
    final sheet = (i.covered?.value ?? const <Rect>[])
        .where((r) => r.width >= r.height)
        .fold(view.height, (s, r) => math.min(s, r.top));
    // A few times at most: the figure looks a little larger or smaller from where it moves to.
    for (var pass = 0; pass < 4 && stands != null && blocked.isNotEmpty; pass++) {
      final figure = _figure(tile, ground, centre, stands, city: isCity, air: _isAir(at));
      final move = moveIntoFreeView(figure, blocked, view, head: head, sheet: sheet);
      if (move == Offset.zero) break;
      centre = camera.movedBy(centre, stands, move, ground);
      stands = camera.screenOf(tile, ground, at: centre);
    }
    _go(centre);
  }

  /// The card of an attack covers part of the map: unit and target (each with ring and badge) come out from under it,
  /// by the rule of the classic map (held sideways the card stands beside the unit).
  void _clearAttack(Position unit, Position target) {
    if (_movedSinceAttack || !camera.hasView || camera.viewSize.height < 560) return;
    final covered = input().covered?.value ?? const <Rect>[];
    var centre = camera.destination;
    // A few times at most: a figure looks a little larger or smaller from where it moves to.
    for (var pass = 0; pass < 3; pass++) {
      final points = <Offset>[];
      Offset? from;
      var ground = 0.0;
      for (final p in [unit, target]) {
        final tile = _drawnAt(input().map, p, input().passengers);
        final height = (camera.heightAt?.call(tile.dx, tile.dy) ?? 0) + _raisedAt(input().map, p, input().passengers);
        final stands = camera.screenOf(tile, height, at: centre);
        if (stands == null) return;
        if (from == null) {
          // (what the player has moved off the screen stays there)
          if (!(Offset.zero & camera.viewSize).contains(stands)) return;
          from = stands;
          ground = height;
        }
        final figure = _figure(tile, height, centre, stands, city: false, air: _isAir(p));
        points.addAll([figure.topLeft, figure.topRight, figure.bottomLeft, figure.bottomRight]);
      }
      final shift = GameMap3DState.keepClearShift(points, covered, from!, camera.viewSize);
      if (shift.distance < 1) break;
      centre = camera.movedBy(centre, from, -shift, ground);
    }
    _go(centre);
  }

  /// Whether the badge on [at] stands over an aircraft: the selected unit's if it is there, else any there is.
  bool _isAir(Position at) {
    final i = input();
    final map = i.map;
    final there = _onMap(map, i.passengers).where((u) => u.position == at);
    final lead = there.where((u) => u.id == map.selectedUnitId).firstOrNull;
    return lead != null ? lead.isAir : there.any((u) => u.isAir);
  }

  /// The units the map draws: who is on board is not among them.
  static Iterable<Unit> _onMap(MapDescription map, Set<String> passengers) =>
      [...map.units, ...?map.enemyUnits].where((u) => !passengers.contains(u.id));

  /// Where the unit on [p] is drawn: in front of a building on its tile.
  static Offset _drawnAt(MapDescription map, Position p, Set<String> passengers) {
    final hasUnit = _onMap(map, passengers).any((u) => u.position == p && !u.isAir && !u.isNaval);
    final step = hasUnit ? unitSteps([...map.buildings, ...?map.enemyBuildings])[p] ?? 0 : 0;
    return Offset(p.x + step.toDouble(), p.y + step.toDouble());
  }

  /// How far above the ground the unit on [p] is drawn: on a parapet, or an aircraft over the roof of a building
  /// (its height estimated: the models are only known to the layer).
  static double _raisedAt(MapDescription map, Position p, Set<String> passengers) {
    final units = _onMap(map, passengers).where((u) => u.position == p);
    if (units.isEmpty) return 0;
    final building = [...map.buildings, ...?map.enemyBuildings].where((b) => b.position == p).firstOrNull;
    if (building == null) return 0;
    if (units.every((u) => u.isAir)) return building.type == BuildingType.cityCenter ? 1.2 : 0.6;
    return building.type == BuildingType.wall ? parapetHeight : 0;
  }

  /// The room the figure on [tile] takes on the screen: from its foot up to its badge (a city with its houses; an
  /// aircraft wears its badge higher).
  Rect _figure(Offset tile, double ground, Offset centre, Offset stands, {required bool city, required bool air}) {
    // (tiles +x and -y together run level across the screen)
    final half = city ? 0.6 : 0.3;
    final side = camera.screenOf(tile + Offset(half, -half), ground, at: centre);
    final lift = ObjectsLayer.badgeLift + (air ? ObjectsLayer.airLift(modelled: true) : 0);
    final head = camera.screenOf(tile, ground + (city ? 1.6 : lift), at: centre);
    final wide = side == null ? 24.0 : (side.dx - stands.dx).abs();
    // (the badge is drawn above the unit's head)
    final top = (head?.dy ?? stands.dy - 40) - (city ? 0 : 22);
    // (below the tile's middle: the ring under the figure, which reaches toward the viewer)
    return Rect.fromLTRB(stands.dx - wide, top, stands.dx + wide, stands.dy + 22);
  }

  void _go(Offset centre) {
    if ((centre - camera.destination).distance < 1e-6) return;
    wake();
    if (SceneMapCamera.reducedMotion) {
      camera.stopMotion();
      camera.center = centre;
    } else if (!camera.bendTo(centre)) {
      camera.flyToPoint(centre);
    }
    _autoFlight = true;
  }
}
