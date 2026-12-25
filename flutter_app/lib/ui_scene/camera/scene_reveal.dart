import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:game_core/game_core.dart';

import '../../ui3d/widgets/free_view.dart';
import '../../ui3d/widgets/reveal_queue.dart';
import '../map_render_input.dart';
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

  /// The unit or building selected is another one than before.
  void selectionChanged() {
    camera.stopGlide();
    queue.selected();
  }

  /// A panel changed its size.
  void coveredChanged() {
    final i = input();
    if (i.focusTarget != null || (i.holdView?.value ?? false)) return;
    if (i.map.selectedUnitId != null || i.map.selectedBuildingId != null) queue.ask();
  }

  /// The player moves the view.
  void playerMoved() {
    _autoFlight = false;
    queue.playerMoved();
  }

  void dispose() => queue.dispose();

  void _run(RevealAsk ask) {
    final (:jump, :focus, :newSelection) = ask;
    final i = input();
    if (gesturing || camera.gliding) return;
    // (the card of an attack shows unit and target by itself)
    if (jump == null && i.focusTarget != null) return;
    final map = i.map;
    final unit = map.units.where((u) => u.id == map.selectedUnitId).firstOrNull;
    final city =
        map.buildings.where((b) => b.id == map.selectedBuildingId && b.type == BuildingType.cityCenter).firstOrNull;
    final at = jump ?? focus ?? unit?.position ?? city?.position;
    if (at == null) return;
    final tile = Offset(at.x.toDouble(), at.y.toDouble());
    if (!camera.hasView) {
      if (jump != null) _go(tile);
      return;
    }
    final ground = camera.heightAt?.call(tile.dx, tile.dy) ?? 0;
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
      final figure = _figure(tile, ground, centre, stands, city: isCity);
      final move = moveIntoFreeView(figure, blocked, view, head: head, sheet: sheet);
      if (move == Offset.zero) break;
      centre = camera.movedBy(centre, stands, move, ground);
      stands = camera.screenOf(tile, ground, at: centre);
    }
    _go(centre);
  }

  /// The room the figure on [tile] takes on the screen: from its foot up to its badge (a city with its houses).
  Rect _figure(Offset tile, double ground, Offset centre, Offset stands, {required bool city}) {
    // (tiles +x and -y together run level across the screen)
    final half = city ? 0.6 : 0.3;
    final side = camera.screenOf(tile + Offset(half, -half), ground, at: centre);
    final head = camera.screenOf(tile, ground + (city ? 1.6 : ObjectsLayer.badgeLift), at: centre);
    final wide = side == null ? 24.0 : (side.dx - stands.dx).abs();
    // (the badge is drawn above the unit's head)
    final top = (head?.dy ?? stands.dy - 40) - (city ? 0 : 22);
    // (below the tile's middle: the ring under the figure, which reaches toward the viewer)
    return Rect.fromLTRB(stands.dx - wide, top, stands.dx + wide, stands.dy + 22);
  }

  void _go(Offset centre) {
    if ((centre - camera.destination).distance < 1e-6) return;
    wake();
    if (SemanticsBinding.instance.disableAnimations) {
      camera.stopMotion();
      camera.center = centre;
    } else if (!camera.bendTo(centre)) {
      camera.flyToPoint(centre);
    }
    _autoFlight = true;
  }
}
