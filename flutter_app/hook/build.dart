import 'package:flutter_scene/build_hooks.dart';
import 'package:hooks/hooks.dart';

/// Cooks the models and textures of the realistic map (assets/models, assets/textures)
/// for the engine; a no-op while there are none.
void main(List<String> args) async {
  await build(args, (input, output) async {
    buildScenes(buildInput: input, buildOutput: output);
    await buildMaterials(buildInput: input, buildOutput: output);
  });
}
