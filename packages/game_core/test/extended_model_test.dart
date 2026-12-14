import 'dart:convert';
import 'dart:math';

import 'package:game_core/src/agents/neural/extended_model.dart';
import 'package:game_core/src/agents/neural/features.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/observation.dart';
import 'package:test/test.dart';

void main() {
  final old = Mlp(hardLayers, hardWeights);
  final model = ExtendedModel.fromCurrent(old);
  final rng = Random(5);
  List<double> numbers(int n) => [for (var i = 0; i < n; i++) rng.nextDouble() * 2 - 1];

  test('built from the current network it sets the very same dials, and nothing else', () {
    for (var round = 0; round < 20; round++) {
      final observation = numbers(Observation.size);
      final out = model.run(observation, numbers(EmpireFeatures.size), {
        for (var i = 0; i < round % 8; i++) 'p$i': numbers(RivalFeatures.size),
      });
      expect(out.knobs, old.forward(observation));
      expect(out.empire, everyElement(0));
      expect(out.decisions.values.expand((d) => d), everyElement(0));
      expect(out.decisions.length, round % 8);
    }
  });

  test('it survives saving, and the trained weights can be exchanged', () {
    final copy = ExtendedModel.fromJson(jsonDecode(jsonEncode(model.toJson())) as Map<String, dynamic>);
    expect(copy.trainable, model.trainable);
    final changed = model.withTrainable([for (final v in model.trainable) v + 0.01]);
    expect(changed.trainable.length, model.trainable.length);
    expect(changed.hidden.params, model.hidden.params);
  });
}
