import 'dart:ui' show Color;

import 'package:flutter_scene/scene.dart';

/// Gives the material named after a model's `ownerMaterial` the owner colour.
///
/// A loaded model's instances share their materials, so a primitive gets its own
/// copy of the material (cached per colour); the shared one is never changed.
/// Shared by the layers that draw models (objects, walls).
class OwnerTint {
  final Map<Material, Map<int, PhysicallyBasedMaterial>> _tinted = {};

  /// The colour of an owner, darker for a remembered opponent thing.
  static Rgba tone(Color c, bool dimmed) {
    final k = dimmed ? 0.55 : 1.0;
    final r = Rgba.fromArgb32(c.toARGB32());
    return Rgba(r.r * k, r.g * k, r.b * k);
  }

  /// Gives the material named [materialName] in the instance [root] the colour.
  void apply(Node root, String? materialName, Rgba color) {
    if (materialName == null) return;
    final key = color.toArgb32();
    void visit(Node n) {
      final mesh = n.mesh;
      if (mesh != null) {
        for (final p in mesh.primitives) {
          final m = p.material;
          if (m.name == materialName && m is PhysicallyBasedMaterial) {
            p.material = (_tinted[m] ??= {}).putIfAbsent(key, () => _copyWithColor(m, color));
          }
        }
      }
      for (final c in n.children) {
        visit(c);
      }
    }

    visit(root);
  }

  /// The concealed look of a ship of your own: darker (the owner colour stays), but opaque. A blended model on the water is drawn before the
  /// blended water surface, which then covers it, so [fade] would make a submerged boat all but vanish.
  void darken(Node node) {
    final mesh = node.mesh;
    if (mesh != null) {
      for (final p in mesh.primitives) {
        final m = p.material;
        if (m is PhysicallyBasedMaterial && m.name != 'owner_cloth') {
          final c = m.baseColorFactor;
          p.material = _copyWithColor(m, Rgba(c.x * 0.6, c.y * 0.6, c.z * 0.6, c.w));
        }
      }
    }
    for (final child in node.children) {
      darken(child);
    }
  }

  /// [darken] for a ship, [fade] for everything else.
  void conceal(Node node, {required bool naval}) => naval ? darken(node) : fade(node);

  // Models share materials. Never change the opacity of a sibling instance.
  void fade(Node node) {
    final mesh = node.mesh;
    if (mesh != null) {
      for (final p in mesh.primitives) {
        final m = p.material;
        if (m is PhysicallyBasedMaterial) {
          final c = m.baseColorFactor;
          p.material = _copyWithColor(m, Rgba(c.x, c.y, c.z, c.w * 0.55))
            ..alphaMode = AlphaMode.blend;
        }
      }
    }
    for (final child in node.children) {
      fade(child);
    }
  }

  /// Drops the cached copies.
  void clear() => _tinted.clear();

  static PhysicallyBasedMaterial _copyWithColor(PhysicallyBasedMaterial m, Rgba color) {
    final c = PhysicallyBasedMaterial(
      definition: m.definition,
      baseColorTexture: m.baseColorTexture,
      metallicRoughnessTexture: m.metallicRoughnessTexture,
      normalTexture: m.normalTexture,
      emissiveTexture: m.emissiveTexture,
      occlusionTexture: m.occlusionTexture,
      environment: m.environment,
    )
      ..name = m.name
      ..metallicFactor = m.metallicFactor
      ..roughnessFactor = m.roughnessFactor
      ..normalScale = m.normalScale
      ..emissiveFactor = m.emissiveFactor
      ..occlusionStrength = m.occlusionStrength
      ..alphaMode = m.alphaMode
      ..alphaCutoff = m.alphaCutoff
      ..doubleSided = m.doubleSided
      ..setBaseColor(color);
    return c;
  }
}
