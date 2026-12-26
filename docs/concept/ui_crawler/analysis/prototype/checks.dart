// What an overflow really costs. The yellow stripes of the debug renderer look the same for 1 px and for 60 px, and
// Flutter reports an overflowing box only once. So the render tree is measured after every action instead: an overflow
// matters only when a text is hidden or a control does not react where it is drawn.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

final tappable = find.byWidgetPredicate(
    (w) => (w is InkResponse && w.onTap != null) || (w is GestureDetector && (w.onTap != null || w.onTapUp != null)));

class Loss {
  Loss(this.flex, this.pixels, this.what);
  final RenderFlex flex;
  final double pixels;
  final List<String> what;
}

Rect _global(RenderBox box) => MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);

/// The part of the window that the clips above [object] let through.
Rect _window(RenderObject object, Rect screen) {
  var window = screen;
  for (var a = object.parent; a != null; a = a.parent) {
    final type = '${a.runtimeType}';
    if (a is RenderBox && (type.contains('Clip') || type.contains('Physical')) && (a as dynamic).clipBehavior != Clip.none) {
      window = window.intersect(_global(a));
    }
  }
  return window;
}

double _visible(Rect rect, Rect window) {
  final seen = rect.intersect(window);
  if (seen.width <= 0 || seen.height <= 0 || rect.isEmpty) return 0;
  return (seen.width * seen.height) / (rect.width * rect.height);
}

/// Whether [object] lies under [box], with no scrolling view in between (what is scrolled away is not lost).
bool _fixedUnder(RenderObject object, RenderObject box) {
  for (RenderObject? a = object; a != null; a = a.parent) {
    if (identical(a, box)) return true;
    if (a is RenderAbstractViewport) return false;
  }
  return false;
}

double _excess(RenderFlex flex) {
  var excess = 0.0;
  flex.visitChildren((child) {
    final box = child as RenderBox;
    final at = (box.parentData! as FlexParentData).offset;
    final over = flex.direction == Axis.vertical ? at.dy + box.size.height - flex.size.height : at.dx + box.size.width - flex.size.width;
    if (over > excess) excess = over;
  });
  return excess;
}

/// Every overflowing row or column of the page on top, with what it costs. An empty [Loss.what] costs nothing.
///
/// Only what reaches past the edge of the box counts. (A tree or list the box squeezed smaller is not lost: it pans.)
List<Loss> overflows(WidgetTester tester, Size size) {
  final screen = Offset.zero & size;
  final found = <Loss>[];
  final controls = tappable.evaluate().toList();
  for (final element in find.byWidgetPredicate((w) => w is Flex).evaluate()) {
    final flex = element.renderObject;
    if (flex is! RenderFlex || !flex.hasSize || flex.clipBehavior != Clip.none) continue;
    final pixels = _excess(flex);
    if (pixels < 0.5 || !(ModalRoute.of(element)?.isCurrent ?? true)) continue;
    final lost = <String>[];
    final edge = _global(flex);
    bool past(Rect r) => flex.direction == Axis.vertical ? r.bottom > edge.bottom + 0.5 : r.right > edge.right + 0.5;
    final sticking = <RenderBox>[];
    flex.visitChildren((child) {
      if (past(_global(child as RenderBox))) sticking.add(child);
    });
    void texts(RenderObject o) {
      if (o is RenderParagraph && o.hasSize && past(_global(o))) {
        final words = o.text.toPlainText().replaceAll(RegExp(r'[\uE000-\uF8FF]|[\u{F0000}-\u{FFFFF}]', unicode: true), '').trim();
        final share = _visible(_global(o), _window(o, screen));
        if (words.isNotEmpty && share < 0.85) lost.add('text "$words" ${(share * 100).round()} % visible');
      }
      if (o is! RenderAbstractViewport) o.visitChildren(texts);
    }

    sticking.forEach(texts);
    for (final control in controls) {
      final box = control.renderObject;
      if (box is! RenderBox || !box.hasSize || !sticking.any((child) => _fixedUnder(box, child))) continue;
      final rect = _global(box);
      if (!past(rect)) continue;
      var dead = 0;
      for (final part in [0.25, 0.5, 0.75]) {
        final point = Offset(rect.center.dx, rect.top + rect.height * part);
        if (!screen.contains(point) || !tester.hitTestOnBinding(point).path.any((e) => identical(e.target, box))) dead++;
      }
      if (dead > 0) lost.add('control "${_label(control)}" does not react at $dead of 3 points');
    }
    found.add(Loss(flex, pixels, lost.toSet().toList()));
  }
  return found;
}

String _label(Element e) {
  String? name = e.widget.key is ValueKey ? '${(e.widget.key! as ValueKey).value}' : null;
  e.visitAncestorElements((a) {
    if (name == null && a.widget.key is ValueKey) name = '${(a.widget.key! as ValueKey).value}';
    return false;
  });
  void walk(Element c) {
    if (name == null && c.widget is Text) name = (c.widget as Text).data;
    if (name == null) c.visitChildren(walk);
  }

  walk(e);
  return name ?? e.widget.runtimeType.toString();
}
