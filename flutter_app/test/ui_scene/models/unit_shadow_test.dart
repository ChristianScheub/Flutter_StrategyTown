import 'package:flutter_city_frontend/ui_scene/models/objects_layer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('units cast shadows close up, not zoomed out, with a margin', () {
    expect(ObjectsLayer.unitShadowsAt(16, was: true), isTrue);
    expect(ObjectsLayer.unitShadowsAt(40, was: true), isFalse);
    expect(ObjectsLayer.unitShadowsAt(31, was: true), isTrue); // within the margin
    expect(ObjectsLayer.unitShadowsAt(31, was: false), isFalse);
    expect(ObjectsLayer.unitShadowsAt(28, was: false), isTrue);
  });
}
