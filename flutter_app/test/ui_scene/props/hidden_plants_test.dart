import 'package:flutter_city_frontend/ui_scene/props/props_layer.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  bool west(int x, int y) => x < 4;

  test('plants stand on explored tiles only', () {
    final at = vm.Matrix4.translationValues(3.4, 0, 2);
    expect(PropsLayer.stands(at, null), isTrue);
    expect(PropsLayer.stands(at, west), isTrue);
    expect(PropsLayer.stands(vm.Matrix4.translationValues(3.6, 0, 2), west), isFalse);
  });

  test('the stamp of a chunk changes as its tiles are explored', () {
    const key = ChunkKey(0, 0);
    expect(PropsLayer.hiddenStamp(key, null), 0);
    expect(PropsLayer.hiddenStamp(key, (_, _) => true), 0);
    expect(PropsLayer.hiddenStamp(key, west), 12 * 16);
    expect(PropsLayer.hiddenStamp(key, (x, y) => x < 5), 11 * 16);
  });
}
