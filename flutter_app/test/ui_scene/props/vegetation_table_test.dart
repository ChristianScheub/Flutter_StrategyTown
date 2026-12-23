import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_city_frontend/ui_scene/props/props_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_city_frontend/ui_scene/props/vegetation_table.dart';

void main() {
  test('every model file of the table exists under assets/models/vegetation', () {
    for (final v in VegetationTable.standard.variantsById.values) {
      expect(File('assets/models/vegetation/${v.file}').existsSync(), isTrue, reason: v.file);
    }
  });

  test('scale ranges are ordered and positive; ids are unique per variant', () {
    final seen = <String>{};
    for (final rule in VegetationTable.standard.rules) {
      expect(rule.minCount, lessThanOrEqualTo(rule.maxCount));
      expect(rule.chance, inInclusiveRange(0, 1));
      for (final v in rule.variants) {
        expect(v.scaleMin, greaterThan(0));
        expect(v.scaleMax, greaterThanOrEqualTo(v.scaleMin));
        expect(seen.add(v.id), isTrue, reason: 'duplicate ${v.id}');
      }
    }
  });

  test('every kind has several variants and the weights are positive', () {
    for (final name in ['forest', 'grass_bush', 'grass_tufts', 'mountain_rock']) {
      final rule = VegetationTable.standard.rules.firstWhere((r) => r.name == name);
      expect(rule.variants.length, greaterThanOrEqualTo(name == 'grass_tufts' ? 2 : 3), reason: name);
      for (final v in rule.variants) {
        expect(v.weight, greaterThan(0), reason: v.id);
      }
    }
  });

  test('variant ids are unique over the whole table', () {
    final ids = [for (final r in VegetationTable.standard.rules) for (final v in r.variants) v.id];
    expect(ids.toSet().length, ids.length);
  });

  test('model files are glb, small, and leaf materials are alpha masked', () {
    for (final f in {for (final v in VegetationTable.standard.variantsById.values) v.file}) {
      final bytes = File('assets/models/vegetation/$f').readAsBytesSync();
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'glTF', reason: f);
      expect(bytes.length, lessThan(1024 * 1024), reason: '$f is small enough to load fast');
      final jsonLength = ByteData.sublistView(bytes).getUint32(12, Endian.little);
      final doc = jsonDecode(utf8.decode(bytes.sublist(20, 20 + jsonLength))) as Map<String, dynamic>;
      for (final m in (doc['materials'] as List).cast<Map<String, dynamic>>()) {
        if ((m['name'] as String).startsWith('leaf')) {
          expect(m['alphaMode'], 'MASK', reason: '$f ${m['name']}');
          expect(m['doubleSided'], true, reason: '$f ${m['name']}');
        }
      }
    }
  });

  test('every small prop variant of the props layer exists in the table', () {
    for (final id in PropsLayer.smallVariants) {
      expect(VegetationTable.standard.variantsById.containsKey(id), isTrue, reason: id);
    }
  });

  Map<String, dynamic> doc(String f) {
    final bytes = File('assets/models/vegetation/$f').readAsBytesSync();
    final jsonLength = ByteData.sublistView(bytes).getUint32(12, Endian.little);
    return jsonDecode(utf8.decode(bytes.sublist(20, 20 + jsonLength))) as Map<String, dynamic>;
  }

  int triangles(Map<String, dynamic> d) {
    var n = 0;
    for (final m in (d['meshes'] as List).cast<Map<String, dynamic>>()) {
      for (final p in (m['primitives'] as List).cast<Map<String, dynamic>>()) {
        final accessor = (d['accessors'] as List)[p['indices'] as int] as Map;
        n += (accessor['count'] as int) ~/ 3;
      }
    }
    return n;
  }

  int primitives(Map<String, dynamic> d) =>
      (d['meshes'] as List).cast<Map<String, dynamic>>().fold(0, (a, m) => a + (m['primitives'] as List).length);

  test('far models exist, have the same parts as the near model and far fewer triangles', () {
    final files = {for (final v in VegetationTable.standard.variantsById.values) v.file};
    for (final f in PropVariant.farModels) {
      expect(files.contains(f), isTrue, reason: '$f is used by the table');
    }
    for (final v in VegetationTable.standard.variantsById.values) {
      final far = v.farFile;
      if (far == null) continue;
      final near = doc(v.file);
      final farDoc = doc(far);
      expect(primitives(farDoc), primitives(near), reason: far);
      expect(triangles(farDoc), lessThan(triangles(near) * 0.45), reason: far);
      expect(File('assets/models/vegetation/$far').lengthSync(), lessThan(200 * 1024), reason: far);
    }
  });

  test('the third level has the same parts as the near model and about a fifth of its triangles', () {
    for (final v in VegetationTable.standard.variantsById.values) {
      final far2 = v.far2File;
      if (far2 == null) continue;
      final near = doc(v.file);
      final farDoc = doc(far2);
      expect(primitives(farDoc), primitives(near), reason: far2);
      expect(triangles(farDoc), lessThan(triangles(near) * 0.25), reason: far2);
      expect(triangles(farDoc), lessThan(triangles(doc(v.farFile!)) * 0.5), reason: far2);
      expect(File('assets/models/vegetation/$far2').lengthSync(), lessThan(60 * 1024), reason: far2);
    }
  });
}
