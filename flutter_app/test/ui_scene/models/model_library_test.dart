import 'dart:io';

import 'package:flutter_city_frontend/ui_scene/models/model_library.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:flutter_city_frontend/ui_scene/models/owner_tint.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' show Vector3;
import 'package:flutter_test/flutter_test.dart';

// Material assignment needs no vertex buffers or GPU backend.
class _Geometry extends Fake implements Geometry {}

void main() {
  group('FakeModelLibrary', () {
    test('known ids return a node named after the id', () async {
      final library = FakeModelLibrary(known: ['tower']);
      final node = await library.instantiate('tower');
      expect(node, isNotNull);
      expect(node!.name, 'tower');
    });

    test('unknown ids return null and are still recorded', () async {
      final library = FakeModelLibrary(known: ['tower']);
      expect(await library.instantiate('castle'), isNull);
      expect(library.requested, ['castle']);
    });

    test('add makes an id known; every request is recorded in order', () async {
      final library = FakeModelLibrary();
      expect(await library.instantiate('library'), isNull);
      library.add('library');
      expect(await library.instantiate('library'), isNotNull);
      expect(library.requested, ['library', 'library']);
    });
  });

  group('SceneModelLibrary with an injected loader', () {
    const manifestJson = '''
{"version": 1, "models": [
  {"id": "tower", "file": "tower.glb", "kind": "defensiveTower", "era": "*", "tier": 1,
   "scale": 2, "groundOffset": 0.5, "yawDegrees": 90, "ownerMaterial": "owner_cloth",
   "attachments": {}, "status": "draft"},
  {"id": "broken", "file": "broken.glb", "kind": "library", "era": "*", "tier": 1,
   "scale": 1, "groundOffset": 0, "yawDegrees": 0, "ownerMaterial": null,
   "attachments": {}, "status": "draft"}
]}''';

    test('loads each file once and returns a new wrapper per call', () async {
      final paths = <String>[];
      final library = SceneModelLibrary(ModelManifest.parse(manifestJson), loader: (path) async {
        paths.add(path);
        return Node(name: 'template');
      });
      final a = await library.instantiate('tower');
      final b = await library.instantiate('tower');
      expect(paths, ['assets/models/tower.glb']);
      expect(a, isNotNull);
      expect(identical(a, b), isFalse);
      expect(a!.name, 'tower');
      expect(a.children, hasLength(1));
      expect(a.children.single.name, 'template');
    });

    test('applies scale, yaw and ground offset to the wrapper', () async {
      final library = SceneModelLibrary(ModelManifest.parse(manifestJson),
          loader: (_) async => Node(name: 'template'));
      final node = (await library.instantiate('tower'))!;
      expect(node.localTransform.getTranslation().y, closeTo(0.5, 1e-9));
      // Scale 2 on the x axis, then a 90 degree yaw: x maps to -z.
      final x = node.localTransform.transformed3(Vector3(1, 0, 0));
      expect(x.x, closeTo(0, 1e-9));
      expect(x.z, closeTo(-2, 1e-9));
    });

    test('unknown id gives null without loading', () async {
      var loads = 0;
      final library = SceneModelLibrary(ModelManifest.parse(manifestJson), loader: (_) async {
        loads++;
        return Node();
      });
      expect(await library.instantiate('castle'), isNull);
      expect(loads, 0);
    });

    test('a missing or broken file gives null, is not retried, and is recorded', () async {
      var loads = 0;
      final library = SceneModelLibrary(ModelManifest.parse(manifestJson), loader: (path) async {
        loads++;
        throw Exception('no such asset: $path');
      });
      expect(await library.instantiate('broken'), isNull);
      expect(await library.instantiate('broken'), isNull);
      expect(loads, 1);
      expect(library.loadErrors.keys, ['broken']);
    });
  });

  test('concealment blends the instance without fading its shared material', () {
    final material = PhysicallyBasedMaterial()..setBaseColor(const Rgba(0.25, 0.5, 1));
    final ship = Node(mesh: Mesh(_Geometry(), material));
    OwnerTint().fade(Node()..add(ship));
    final faded = ship.mesh!.primitives.single.material as PhysicallyBasedMaterial;
    expect(faded.alphaMode, AlphaMode.blend);
    expect(faded.baseColorFactor.w, closeTo(0.55, 0.001));
    expect(material.baseColorFactor.w, 1);
    expect(material.alphaMode, isNot(AlphaMode.blend));
  });

  test('a concealed ship stays opaque and only gets darker', () {
    final material = PhysicallyBasedMaterial()..setBaseColor(const Rgba(0.2, 0.4, 1));
    final ship = Node(mesh: Mesh(_Geometry(), material));
    final before = material.baseColorFactor.clone();
    OwnerTint().conceal(Node()..add(ship), naval: true);
    final dark = ship.mesh!.primitives.single.material as PhysicallyBasedMaterial;
    expect(dark.alphaMode, isNot(AlphaMode.blend));
    expect(dark.baseColorFactor.z, lessThan(before.z));
    expect(dark.baseColorFactor.w, 1);
    expect(material.baseColorFactor, before);
  });

  group('real manifest', () {
    final manifest = ModelManifest.parse(File('assets/models/manifest.json').readAsStringSync());

    test('historical units have a fallback in every era', () {
      for (final kind in ['legionary', 'warElephant', 'catapult', 'galley', 'partisan']) {
        expect(manifest.entries.singleWhere((e) => e.kind == kind).isWildcardEra, isTrue, reason: kind);
      }
    });

    test('both stealth-era ships resolve to a model', () {
      for (final kind in ['submarine', 'destroyer']) {
        expect(manifest.entries.singleWhere((e) => e.kind == kind).id, kind);
      }
    });

    test('the later navy has its own meshes, none borrowed from another ship', () {
      for (final kind in ['carrier', 'destroyer', 'galley', 'submarine', 'nuclearSubmarine', 'missileSubmarine', 'unmannedSubmarine', 'seaDrone']) {
        final entry = manifest.entries.singleWhere((e) => e.kind == kind);
        expect(manifest.entries.where((e) => e.file == entry.file), hasLength(1), reason: kind);
      }
    });

    test('every file named in the manifest exists on disk', () {
      expect(manifest.entries, isNotEmpty);
      for (final entry in manifest.entries) {
        expect(File('assets/models/${entry.file}').existsSync(), isTrue,
            reason: 'missing model file for "${entry.id}": ${entry.file}');
      }
    });

    test('every id is unique and every entry has a known status', () {
      final ids = manifest.entries.map((e) => e.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(manifest.entries.every((e) => e.status == 'draft' || e.status == 'final'), isTrue);
    });
  });
}
