import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:flutter_city_frontend/ui_scene/models/texture_sharing.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  sharingTests();
  const entry = '''{"id": "m", "file": "m.glb", "kind": "k", "era": "*", "tier": 1, "scale": 1.0, "groundOffset": 0,
                    "yawDegrees": 0, "ownerMaterial": null, "attachments": {}, "status": "draft"}''';

  test('the manifest reads the texture index and the name of the shared file', () {
    final m = ModelManifest.parse('''
{"version": 1, "models": [$entry], "sharedTextures": "shared_textures.glb",
 "textures": {"m.glb": {"stone": {"base": "abc", "normal": "def"}, "wood": {"base": "123"}}}}''');
    expect(m.sharedTextures, 'shared_textures.glb');
    expect(m.texturesOf('m.glb'), {
      'stone': {'base': 'abc', 'normal': 'def'},
      'wood': {'base': '123'},
    });
    expect(m.texturesOf('other.glb'), isNull);
  });

  test('a manifest without the index has none (the models carry their own textures)', () {
    final m = ModelManifest.parse('{"version": 1, "models": [$entry]}');
    expect(m.sharedTextures, isNull);
    expect(m.texturesOf('m.glb'), isNull);
  });

  test('an index without the shared file name is ignored: the textures would never arrive', () {
    final m = ModelManifest.parse('{"version": 1, "models": [$entry], "textures": {"m.glb": {"stone": {"base": "abc"}}}}');
    expect(m.texturesOf('m.glb'), isNull);
  });
}

void sharingTests() {
  test('a texture file is loaded once however many models ask for it', () async {
    final loads = <String>[];
    final sharing = TextureSharing((slot, id) async {
      loads.add('$slot:$id');
      return Node();
    });
    final ids = {
      'stone': {'base': 'abc', 'normal': 'def'},
    };
    await sharing.apply(Node(), ids);
    await sharing.apply(Node(), ids);
    await Future.wait([sharing.texture('base', 'abc'), sharing.texture('base', 'abc')]);
    expect(loads, ['base:abc', 'normal:def']);
    expect(sharing.count, 2);
  });

  test('a missing texture file leaves the model without that texture and does not fail it', () async {
    final sharing = TextureSharing((slot, id) async => throw StateError('no file'));
    expect(await sharing.apply(Node(), {'stone': {'base': 'abc'}}), 0);
    expect(await sharing.texture('base', 'abc'), isNull);
  });

  test('a model without texture ids is left alone', () async {
    var loads = 0;
    final sharing = TextureSharing((slot, id) async {
      loads++;
      return Node();
    });
    expect(await sharing.apply(Node(), null), 0);
    expect(await sharing.apply(Node(), const {}), 0);
    expect(loads, 0);
  });
}
