import 'dart:math' as math;
import 'package:flutter/rendering.dart';

/// How far (screen pixels) a figure must move on the screen so that no panel of [blocked] lies over its box [figure]:
/// zero when it is free already, else the shortest way to a free place in [view]. Where there is none (a flat screen with a
/// sheet), it goes to the middle of the strip between [head] (the bottom edge of the top bar) and [sheet] (the top edge of the
/// panel at the bottom), if need be just above the sheet.
Offset moveIntoFreeView(Rect figure, List<Rect> blocked, Rect view, {required double head, required double sheet}) {
  const gap = 4.0;
  // (on a narrow screen a fifth of the width is not enough to get the foot past a pill; much further aside would read
  // as a jump somewhere else)
  const footAside = 100.0;
  bool free(Rect r) =>
      r.left >= view.left && r.right <= view.right && r.top >= view.top && r.bottom <= view.bottom && !blocked.any(r.overlaps);
  if (free(figure)) return Offset.zero;
  // Room for the whole figure first, else (a flat screen) for its foot: the tile it stands on.
  final foot = Rect.fromCenter(center: Offset(figure.center.dx, figure.bottom - 16), width: 24, height: 24);
  for (final part in [figure, foot]) {
    if (part == foot && free(foot)) return Offset.zero;
    // Up or down reads better than to the side (sheets and top rows run across): first that alone, then a short way aside.
    final down = <double>{
      0,
      view.top - part.top,
      view.bottom - part.bottom,
      for (final b in blocked) ...[b.top - gap - part.bottom, b.bottom + gap - part.top],
    };
    final across = <double>{
      view.left - part.left,
      view.right - part.right,
      for (final b in blocked) ...[b.left - gap - part.right, b.right + gap - part.left],
    }.where((dx) => dx.abs() <= math.max(view.width * 0.2, part == foot ? footAside : 0));
    for (final asides in [const [0.0], across]) {
      Offset? best;
      for (final dx in asides) {
        for (final dy in down) {
          final move = Offset(dx, dy);
          if ((best == null || move.distance < best.distance) && free(part.shift(move))) best = move;
        }
      }
      if (best != null) return best;
    }
  }
  final middle = math.min((head + sheet) / 2, sheet - figure.height / 2);
  return Offset(0, middle - figure.center.dy);
}

/// Where the boxes painted under [root] are on the screen: each panel, pill or bubble by itself, not the room of the
/// column or row that holds them (a small hint above a sheet covers only its own place).
List<Rect> paintedRects(RenderObject? root) {
  final rects = <Rect>[];
  void visit(RenderObject node) {
    if (node is RenderDecoratedBox || node is RenderPhysicalModel || node is RenderPhysicalShape) {
      final box = node as RenderBox;
      if (box.attached && box.hasSize && !box.size.isEmpty) rects.add(box.localToGlobal(Offset.zero) & box.size);
      return;
    }
    node.visitChildren(visit);
  }

  if (root != null) visit(root);
  return rects;
}

/// What the screen around the map tells it about what lies over it, measured when asked.
class BlockedAreas {
  List<Rect> Function() measure = () => const [];
}
