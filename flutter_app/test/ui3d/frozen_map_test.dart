// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/frozen_map.dart';
import 'package:flutter_test/flutter_test.dart';

/// When the map's layers may be kept as one image (that the image looks like the layers was compared in a browser).
void main() {
  test('the map is kept as an image only while it stands still, the camera rests and its pixels fit the screen', () {
    final frozen = FrozenMap();
    addTearDown(frozen.dispose);
    final repaint = ValueNotifier(0);
    var cleared = 0;
    frozen.controller.addListener(() => cleared++);
    bool held({bool still = true, double x = 1, Size size = const Size(400, 300), double ratio = 2}) {
      frozen.update(still: still, camera: (x, 1, 1), size: size, pixelRatio: ratio, changes: [repaint, null]);
      return frozen.controller.allowSnapshotting;
    }

    expect(held(), isFalse, reason: 'the camera has only just been seen');
    expect(held(), isTrue);
    expect(held(x: 2), isFalse, reason: 'the camera moved');
    expect(held(x: 2), isTrue);
    expect(held(x: 2, still: false), isFalse);
    expect(held(x: 2, size: const Size(400.3, 300)), isFalse, reason: 'its pixels would not fall on the screen');
    expect(held(x: 2, size: const Size(392.7272727272727, 300), ratio: 2.75), isTrue);
    // Something the layers repaint for makes the image anew.
    final before = cleared;
    repaint.value++;
    expect(cleared, greaterThan(before));
  });
}
