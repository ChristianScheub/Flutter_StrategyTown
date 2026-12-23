import 'package:flutter_city_frontend/ui3d/render/event_marks.dart' show RuinMark;
import 'package:flutter_city_frontend/ui_scene/models/marks_layer.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_table.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'dart:io';

void main() {
  test('mines, ruins and the sword near the view are shown with their kinds', () {
    final things = mapThings(
      mines: const [Position(x: 1, y: 2), Position(x: 40, y: 2)],
      ruins: const [RuinMark(Position(x: 3, y: 3), sword: false), RuinMark(Position(x: 4, y: 4), sword: true)],
      center: const Position(x: 0, y: 0),
      radius: 10,
    );
    expect(things.keys, ['seaMine:1,2', 'ruin:3,3', 'magicSword:4,4']);
  });

  test('every mark kind has a model in the manifest', () {
    final manifest = ModelManifest.parse(File('assets/models/manifest.json').readAsStringSync());
    final table = ModelTable.fromManifest(manifest);
    for (final kind in ['seaMine', 'ruin', 'magicSword']) {
      expect(table.lookup(kind), isNotNull, reason: kind);
    }
  });
}
