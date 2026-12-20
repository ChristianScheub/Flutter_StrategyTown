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
    expect(SceneDebug.idleFps, 10);
    expect(SceneDebug.staticFps, 3);
  });
}
