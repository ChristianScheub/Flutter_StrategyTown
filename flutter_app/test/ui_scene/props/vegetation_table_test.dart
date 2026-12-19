import 'dart:io';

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
}
