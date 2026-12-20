import 'package:flutter_scene/scene.dart';

/// The images behind the texture slots of the materials of one model file: material name, then slot
/// (`base` or `normal`), then the id of the image (a short hash of its bytes). `tools/models/share_textures.py`
/// writes them into the manifest.
typedef TextureIds = Map<String, Map<String, String>>;

/// Gives all models the same GPU texture for the same image.
///
/// Every model file used to embed its own copy of the textures it uses (62 files, 374 images, 90 different), and the engine
/// inflated, mipped and uploaded each copy again: seconds of main thread work and over a gigabyte of graphics memory.
/// Now the model files have no images; the folder `textures/` has one small file per distinct image (`base_<id>.glb` for a
/// colour map, `normal_<id>.glb` for a normal map). [apply] loads the files a model needs, each one once however many models
/// ask for it, and puts the textures into the materials of the model.
class TextureSharing {
  /// [load] reads the scene file of one texture: [slot] is `base` or `normal`, [id] the image id.
  TextureSharing(this.load);

  final Future<Node> Function(String slot, String id) load;

  final Map<String, Future<TextureSource?>> _byKey = {};

  /// Textures asked for so far (loaded or loading).
  int get count => _byKey.length;

  /// The texture for [slot] and [id]; loaded on the first call, null when the file is missing or broken.
  Future<TextureSource?> texture(String slot, String id) => _byKey['$slot:$id'] ??= _read(slot, id);

  Future<TextureSource?> _read(String slot, String id) async {
    try {
      final root = await load(slot, id);
      for (final node in root.meshNodes) {
        for (final primitive in node.mesh!.primitives) {
          final m = primitive.material;
          if (m is! PhysicallyBasedMaterial) continue;
          return slot == 'base' ? m.baseColorTexture : m.normalTexture;
        }
      }
    } on Object {
      // A missing texture file leaves the model with flat colours instead of failing it.
    }
    return null;
  }

  /// Puts the shared textures into the materials of [root] listed in [ids]; returns how many slots were filled. Loads
  /// the textures the model needs first (all at once).
  Future<int> apply(Node root, TextureIds? ids) async {
    if (ids == null || ids.isEmpty) return 0;
    final needed = <(String, String)>{
      for (final named in ids.values)
        for (final slot in named.entries) (slot.key, slot.value),
    };
    await Future.wait([for (final (slot, id) in needed) texture(slot, id)]);
    var filled = 0;
    final seen = <Material>{};
    for (final node in root.meshNodes) {
      for (final primitive in node.mesh!.primitives) {
        final m = primitive.material;
        if (m is! PhysicallyBasedMaterial || !seen.add(m)) continue;
        final named = ids[m.name];
        if (named == null) continue;
        final base = named['base'] == null ? null : await texture('base', named['base']!);
        if (base != null) {
          m.baseColorTexture = base;
          filled++;
        }
        final normal = named['normal'] == null ? null : await texture('normal', named['normal']!);
        if (normal != null) {
          m.normalTexture = normal;
          filled++;
        }
      }
    }
    return filled;
  }
}
