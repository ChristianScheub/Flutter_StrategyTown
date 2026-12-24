import 'package:flutter/painting.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import 'scene.dart';

/// How the scene is shared between the two layers of the map while only its small movements go on: the still layer is kept as
/// one image, the moving layer is drawn over it on every tick of the clock. Both together give the picture one painter
/// would: whatever overlaps something moving is in the moving layer too, in the order it is always drawn in.
enum ScenePass {
  /// Everything in one go (while the camera moves or things glide).
  all,

  /// What stays as it is until the game or the view changes.
  still,

  /// What moves, and what lies over it.
  moving,
}

/// What the two painters of one build of the map share.
class SceneSplit {
  Set<SceneObject>? objects;
}

/// The part of the screen (base pixels) in which something on tile [p], standing at [height], is drawn.
Rect markBox(Position p, double height) {
  final c = IsoProjection.toBase(p.x + 0.5, p.y + 0.5, height);
  // (above the tile too: the marks of ruins float over it)
  return Rect.fromLTRB(c.dx - 34, c.dy - 36, c.dx + 34, c.dy + 18);
}

/// The objects of [scene] (in the order they are drawn) that belong to the moving layer: those that move themselves
/// ([moves]), those that stand over moving ground ([ground], see [markBox]) and those drawn over one of these.
Set<SceneObject> liveObjects(List<SceneObject> scene,
    {required bool Function(SceneObject o) moves, required Iterable<Rect> ground}) {
  const cell = 96.0;
  // (no records or shifts as keys: in a browser integers keep 53 bits)
  final grid = <int, List<Rect>>{};
  Iterable<int> cells(Rect r) sync* {
    for (var x = (r.left / cell).floor(); x <= (r.right / cell).floor(); x++) {
      for (var y = (r.top / cell).floor(); y <= (r.bottom / cell).floor(); y++) {
        yield x * 1000003 + y;
      }
    }
  }

  void add(Rect r) {
    for (final k in cells(r)) {
      (grid[k] ??= []).add(r);
    }
  }

  ground.forEach(add);
  final live = Set<SceneObject>.identity();
  for (final o in scene) {
    // (a model reaches a little beyond the box a finger hits: shadow, flag, level badge, the arrow over the selected one)
    // (a mine has no box to hit: it floats round its place on the water)
    final box = o.kind == SceneKind.mine
        ? Rect.fromCenter(center: o.ground, width: 32, height: 24)
        : Rect.fromLTRB(o.hitBox.left - 16, o.hitBox.top - 26, o.hitBox.right + 16, o.hitBox.bottom + 18);
    if (moves(o) || cells(box).any((k) => grid[k]?.any(box.overlaps) ?? false)) {
      live.add(o);
      add(box);
    }
  }
  return live;
}
