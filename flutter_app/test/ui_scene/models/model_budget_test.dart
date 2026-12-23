import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The budget of a building model (docs/realistic-map/MODELS.md, "Budget for building models").
const _ordinary = (triangles: 3500, vertices: 7000);
const _landmark = (triangles: 6000, vertices: 12500);
const _landmarks = {'cityCenter', 'fortress', 'library', 'university', 'greatLibrary', 'arena'};

/// The average over all building models, so that 180 of them stay near 50 MB of graphics memory.
const _averageVertices = 5000;

Map<String, dynamic> _json(String path) {
  final bytes = File(path).readAsBytesSync();
  final length = ByteData.sublistView(bytes).getUint32(12, Endian.little);
  return jsonDecode(utf8.decode(bytes.sublist(20, 20 + length))) as Map<String, dynamic>;
}

void main() {
  final manifest = ModelManifest.parse(File('assets/models/manifest.json').readAsStringSync());
  final kinds = {for (final t in BuildingType.values) t.name};
  final buildings = [for (final e in manifest.entries) if (kinds.contains(e.kind)) e];

  test('building models stay within their triangle, vertex, material and texture budget', () {
    expect(buildings, isNotEmpty);
    var total = 0;
    for (final e in buildings) {
      final glb = _json('assets/models/${e.file}');
      final accessors = glb['accessors'] as List;
      var vertices = 0, indices = 0;
      for (final mesh in glb['meshes'] as List) {
        for (final p in (mesh as Map)['primitives'] as List) {
          vertices += (accessors[p['attributes']['POSITION'] as int] as Map)['count'] as int;
          indices += (accessors[p['indices'] as int] as Map)['count'] as int;
        }
      }
      final budget = _landmarks.contains(e.kind) ? _landmark : _ordinary;
      expect(indices ~/ 3, lessThanOrEqualTo(budget.triangles), reason: '${e.id}: triangles');
      expect(vertices, lessThanOrEqualTo(budget.vertices), reason: '${e.id}: vertices');
      expect((glb['materials'] as List).length, lessThanOrEqualTo(2), reason: '${e.id}: materials (one draw call each)');
      // Textures are shared files (tools/models/share_textures.py): none inside a model.
      expect(glb['images'] ?? const [], isEmpty, reason: '${e.id}: embedded textures');
      total += vertices;
    }
    expect(total / buildings.length, lessThanOrEqualTo(_averageVertices), reason: 'average vertices of a building model');
  });
}
