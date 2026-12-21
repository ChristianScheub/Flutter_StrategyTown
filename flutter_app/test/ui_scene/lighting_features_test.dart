import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `pubspec.yaml` compiles the lighting features the realistic map does not use out of the lit shaders
/// (build hook user-defines, one block for the engine and one for the app's own materials). With ambient
/// occlusion on the engine draws every lit fragment with the shader that carries all of them, which was
/// 30 ms of a 60 ms frame. These tests keep the two blocks in step and fail when the app starts to use a
/// feature that is compiled out, because it would silently draw nothing.
void main() {
  final pubspec = File('pubspec.yaml').readAsLinesSync();

  Map<String, bool> block(String name) {
    final start = pubspec.indexWhere((l) => l.trim() == '$name:');
    expect(start, isNonNegative, reason: 'pubspec.yaml has no $name block');
    final indent = pubspec[start].length - pubspec[start].trimLeft().length;
    final keys = <String, bool>{};
    for (var i = start + 1; i < pubspec.length; i++) {
      final line = pubspec[i];
      if (line.trim().isEmpty) continue;
      if (line.length - line.trimLeft().length <= indent) break;
      final m = RegExp(r'^\s+(\w+):\s*(true|false)\s*$').firstMatch(line);
      expect(m, isNotNull, reason: 'unexpected line in $name: $line');
      keys[m!.group(1)!] = m.group(2) == 'true';
    }
    return keys;
  }

  test('the engine and the app blocks switch the same features', () {
    final engine = block('lighting_features');
    final app = block('flutter_scene_lighting_features');
    expect(engine, isNotEmpty);
    expect(app, engine);
  });

  test('the sun with bilinear shadows and ambient occlusion are not compiled out', () {
    final engine = block('lighting_features');
    for (final kept in ['ambient_occlusion', 'bilinear_shadows']) {
      expect(engine[kept] ?? true, isTrue, reason: '$kept is used by the look');
    }
  });

  test('the app does not use a compiled-out feature', () {
    final forbidden = <String, RegExp>{
      'point lights': RegExp(r'\bPointLight'),
      'spot lights': RegExp(r'\bSpotLight'),
      'rect area lights': RegExp(r'\bRectAreaLight|\bAreaLight'),
      'irradiance field': RegExp(r'\bIrradianceField|irradianceField'),
      'reflection probes': RegExp(r'\bReflectionProbe'),
      'parallax': RegExp(r'parallax', caseSensitive: false),
      'pcss or variance shadows': RegExp(r'DirectionalShadowFilter\.(pcss|vsm|poisson)'),
      'shadow transmission': RegExp(r'shadowTransmission|\.transmission\b'),
    };
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final text = f.readAsStringSync();
      for (final e in forbidden.entries) {
        if (e.value.hasMatch(text)) hits.add('${f.path}: ${e.key}');
      }
    }
    expect(hits, isEmpty, reason: 'remove the feature from the lighting_features block in pubspec.yaml first');
  });
}
