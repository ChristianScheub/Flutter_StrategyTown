import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/ui3d/render/building_eras.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_library.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_table.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/objects_plan.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects_layer.dart';
import 'package:flutter_city_frontend/ui_scene/walls/walls_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The buildings that have a model for every era in which they can be built: kind -> (tiers, the era of the base model).
const _withEras = {
  'cityCenter': ([1], 2),
  'housing': ([1, 2, 3], 2),
  'farm': ([1], 2),
  'barracks': ([1], 2),
  'wall': ([1], 2),
  'wallArm': ([1], 2),
  'wallPost': ([1], 2),
  'wallEnd': ([1], 2),
  'mine': ([1], 2),
  'lumberCamp': ([1], 2),
  'warehouse': ([1], 2),
  'sawmill': ([1], 2),
  'mill': ([1], 2),
  'masonsLodge': ([1], 2),
  'granary': ([1], 2),
  'market': ([1], 3),
  'defensiveTower': ([1], 2),
  'library': ([1], 3),
  'university': ([1], 3),
  'greatLibrary': ([1], 3),
  'arena': ([1], 1),
  'fortress': ([1], 2),
  'harbour': ([1], 2),
  'lighthouse': ([1], 2),
  'dam': ([1], 2),
  'airfield': ([1], 5),
  'flakTower': ([1], 5),
  'missileSilo': ([1], 5),
};

class _Lookup implements ModelLookup {
  _Lookup(this.table);
  final ModelTable table;

  @override
  ModelEntry? lookup(String kind, {int? era, int tier = 1}) => table.lookup(kind, era: era, tier: tier);
}

void main() {
  final manifest = ModelManifest.parse(File('assets/models/manifest.json').readAsStringSync());
  final table = ModelTable.fromManifest(manifest);
  final eraEntries = [for (final e in manifest.entries) if (e.era != null) e];

  test('every building with era models has its own look in each era it can be built in', () {
    final types = BuildingType.values.asNameMap();
    for (final MapEntry(key: kind, value: (tiers, baseEra)) in _withEras.entries) {
      final type = types[kind];
      final first = type == null ? 1 : BuildingEras.unlockEra(type);
      for (final tier in tiers) {
        final base = table.lookup(kind, tier: tier)!;
        expect(base.era, isNull);
        for (var era = first; era <= EraRules.eras.length; era++) {
          final entry = table.lookup(kind, era: era, tier: tier)!;
          expect(entry.era, era == baseEra ? null : era, reason: '$kind tier $tier era $era');
          expect(entry.tier, base.tier);
        }
      }
    }
  });

  test('an era model has a base model to fall back on and is of an era in which it can be built', () {
    final types = BuildingType.values.asNameMap();
    for (final e in eraEntries) {
      expect(table.lookup(e.kind, tier: e.tier)?.tier, e.tier, reason: e.id);
      final type = types[e.kind];
      if (type != null) expect(e.era, greaterThanOrEqualTo(BuildingEras.unlockEra(type)), reason: e.id);
      expect(manifest.texturesOf(e.file), isNotNull, reason: '${e.id}: textures must be shared');
    }
  });

  test('a model with owner cloth says so, so that it gets the colour of its owner', () {
    for (final e in eraEntries) {
      final cloth = latin1.decode(File('assets/models/${e.file}').readAsBytesSync()).contains('"owner_cloth"');
      expect(e.ownerMaterial, cloth ? 'owner_cloth' : null, reason: e.id);
    }
  });

  test('a building and a wall are drawn in the era of their owner', () {
    const eras = BuildingEras({'a': 4, 'b': 1});
    const home = Position(x: 0, y: 0);
    Building building(BuildingType type, String owner, Position at) =>
        Building.create(type, at, ownerID: owner);
    final sel = ObjectsSelection.select(
      buildings: [building(BuildingType.farm, 'a', home)],
      enemyBuildings: [building(BuildingType.barracks, 'b', home)],
      units: const [],
      enemyUnits: const [],
      center: home,
      radius: 5,
      eraOf: eras.styleOf,
    );
    expect([for (final v in sel.buildings) v.era], [4, 1]);
    final walls = WallPlan.select(
      buildings: [building(BuildingType.wall, 'a', home)],
      enemyBuildings: const [],
      center: home,
      radius: 5,
      eraOf: eras.styleOf,
    );
    expect(walls.single.era, 4);
  });

  test('an era model that cannot be loaded gives way to the base model', () async {
    final entry = table.lookup('farm', era: 5)!;
    final (node, used) =
        await instantiateWithBase(FakeModelLibrary(known: ['farm']), _Lookup(table), 'farm', 1, entry);
    expect(node, isNotNull);
    expect(used!.id, 'farm');
  });
}
