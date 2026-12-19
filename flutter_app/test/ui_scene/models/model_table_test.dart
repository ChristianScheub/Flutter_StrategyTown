import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_table.dart';
import 'package:flutter_test/flutter_test.dart';

ModelEntry _entry(String id, String kind, Object era, int tier) {
  return ModelEntry(
    id: id,
    file: '$id.glb',
    kind: kind,
    era: era == '*' ? null : era as int,
    tier: tier,
    scale: 1,
    groundOffset: 0,
    yawDegrees: 0,
    ownerMaterial: null,
    attachments: const {},
    status: 'draft',
  );
}

void main() {
  group('ModelTable.lookup order', () {
    test('exact era and tier wins over wildcard', () {
      final table = ModelTable([
        _entry('wild', 'library', '*', 1),
        _entry('era3', 'library', 3, 1),
      ]);
      expect(table.lookup('library', era: 3)!.id, 'era3');
      expect(table.lookup('library', era: 2)!.id, 'wild');
    });

    test('wildcard is used when the era is unknown', () {
      final table = ModelTable([
        _entry('wild', 'library', '*', 1),
        _entry('era3', 'library', 3, 1),
      ]);
      expect(table.lookup('library')!.id, 'wild');
    });

    test('an unknown era with only exact entries gives null', () {
      final table = ModelTable([_entry('era3', 'library', 3, 1)]);
      expect(table.lookup('library'), isNull);
      expect(table.lookup('library', era: 4), isNull);
    });

    test('tier falls back to the nearest lower tier, same era rules', () {
      final table = ModelTable([
        _entry('t1', 'cityCenter', '*', 1),
        _entry('t2exact', 'cityCenter', 2, 2),
        _entry('t3wild', 'cityCenter', '*', 3),
      ]);
      // tier 3, era 2: exact era at tier 3 is missing, wildcard at tier 3 wins.
      expect(table.lookup('cityCenter', era: 2, tier: 3)!.id, 't3wild');
      // tier 2, era 2: exact at tier 2 wins.
      expect(table.lookup('cityCenter', era: 2, tier: 2)!.id, 't2exact');
      // tier 2, era 5: no exact, no wildcard at tier 2, so tier 1 wildcard.
      expect(table.lookup('cityCenter', era: 5, tier: 2)!.id, 't1');
    });

    test('an exact entry at a lower tier does not beat a wildcard at a higher tier', () {
      final table = ModelTable([
        _entry('era2t1', 'farm', 2, 1),
        _entry('wildt2', 'farm', '*', 2),
      ]);
      expect(table.lookup('farm', era: 2, tier: 2)!.id, 'wildt2');
    });

    test('unknown kind and no entries give null', () {
      final table = ModelTable([_entry('lib', 'library', '*', 1)]);
      expect(table.lookup('farm'), isNull);
      expect(table.lookup('library', tier: 0), isNull);
      expect(ModelTable(const []).lookup('library'), isNull);
    });

    test('kinds lists every kind with an entry', () {
      final table = ModelTable([
        _entry('a', 'library', '*', 1),
        _entry('b', 'farm', 1, 1),
      ]);
      expect(table.kinds.toSet(), {'library', 'farm'});
    });
  });

  group('ModelTable construction', () {
    test('two entries with the same kind, era and tier are rejected', () {
      expect(
        () => ModelTable([_entry('a', 'library', '*', 1), _entry('b', 'library', '*', 1)]),
        throwsArgumentError,
      );
    });

    test('builds from a manifest', () {
      final manifest = ModelManifest.parse('''
{"version": 1, "models": [
  {"id": "library", "file": "library.glb", "kind": "library", "era": "*", "tier": 1,
   "scale": 1, "groundOffset": 0, "yawDegrees": 0, "ownerMaterial": null,
   "attachments": {}, "status": "draft"}
]}''');
      final table = ModelTable.fromManifest(manifest);
      expect(table.lookup('library')!.id, 'library');
      expect(table.entries, hasLength(1));
    });
  });
}
