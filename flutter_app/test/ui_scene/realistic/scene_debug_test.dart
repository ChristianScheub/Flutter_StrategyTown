import 'package:flutter_city_frontend/ui_scene/realistic/scene_debug.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the fx list is split and trimmed, empty parts are dropped', () {
    expect(SceneDebug.parse(null), isEmpty);
    expect(SceneDebug.parse(''), isEmpty);
    expect(SceneDebug.parse('noshadow, nofocus,,noao'), {'noshadow', 'nofocus', 'noao'});
  });

  test('nothing is switched off without an address', () {
    expect(SceneDebug.off('noshadow'), isFalse);
    expect(SceneDebug.showFps, isFalse);
    expect(SceneDebug.staticShadows, isTrue);
    // The frame rates of a still map come from the quality level unless the address says otherwise.
    expect(SceneDebug.idleFps, isNull);
    expect(SceneDebug.staticFps, isNull);
    expect(SceneDebug.quality, isNull);
  });
}
