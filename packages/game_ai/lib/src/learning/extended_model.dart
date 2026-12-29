import 'dart:math';

import 'features.dart';
import '../agents/network/mlp.dart';
import '../agents/network/observation.dart';

/// The extended network: a main network for the own empire and a second,
/// small one that is applied to every rival with the same weights.
///
/// 1. Per rival: the rival's description goes through a hidden layer to six
///    predictions (what this rival is likely to do).
/// 2. Mean and maximum of the predictions over all rivals join the inputs of
///    the main network, which sets the dials and four directives.
/// 3. Per rival again: hidden layer, description and directives give the
///    decisions about that rival.
///
/// All outputs lie between -1 and +1, and 0 means "as the rules always did".
class ExtendedModel {
  /// Inputs of the main network: what the current network sees, the empire,
  /// and mean and maximum of the predictions.
  static const int mainInputs = Observation.size + EmpireFeatures.size + 2 * predictions;

  /// The dials of the current network (`StrategyKnobs.count`).
  static const int knobOutputs = 14;

  static const int empireOutputs = 17;
  static const int directives = 4;
  static const int mainOutputs = knobOutputs + empireOutputs + directives;

  static const int predictions = 6;
  static const int decisions = 20;

  static const List<int> mainLayers = [mainInputs, 32, mainOutputs];
  static const List<int> hiddenLayers = [RivalFeatures.size, 24];
  static const List<int> predictionLayers = [24, predictions];
  static const List<int> decisionLayers = [24 + RivalFeatures.size + directives, decisions];

  final Mlp main, hidden, prediction, decision;

  ExtendedModel(this.main, this.hidden, this.prediction, this.decision);

  /// The model that plays exactly like the current network [old] (layers
  /// 54-32-14): its weights are kept, everything new has no effect yet. The
  /// rival network starts with small random weights inside and zero outputs.
  factory ExtendedModel.fromCurrent(Mlp old, {int seed = 1}) {
    final rng = Random(seed);
    final inputs = old.sizes[0], units = old.sizes[1], outputs = old.sizes[2];
    assert(inputs == Observation.size && units == mainLayers[1] && outputs == knobOutputs);
    final p = old.params;
    final main = <double>[
      // First layer: every unit keeps its weights, the new inputs get 0.
      for (var u = 0; u < units; u++) ...[
        ...p.sublist(u * inputs, (u + 1) * inputs),
        ...List.filled(mainInputs - inputs, 0.0),
      ],
      ...p.sublist(inputs * units, inputs * units + units),
    ];
    final second = inputs * units + units;
    main.addAll([
      ...p.sublist(second, second + units * outputs),
      ...List.filled(units * (mainOutputs - outputs), 0.0),
      ...p.sublist(second + units * outputs),
      ...List.filled(mainOutputs - outputs, 0.0),
    ]);
    Mlp zero(List<int> layers) => Mlp(layers, List.filled(Mlp.paramCount(layers), 0.0));
    return ExtendedModel(Mlp(mainLayers, main), Mlp.random(hiddenLayers, rng), zero(predictionLayers),
        zero(decisionLayers));
  }

  Map<String, dynamic> toJson() => {
        'format': 'extended-1',
        'main': main.params,
        'hidden': hidden.params,
        'prediction': prediction.params,
        'decision': decision.params,
      };

  factory ExtendedModel.fromJson(Map<String, dynamic> json) {
    Mlp net(String key, List<int> layers) {
      final params = [for (final v in json[key] as List) (v as num).toDouble()];
      if (params.length != Mlp.paramCount(layers)) {
        throw FormatException('"$key" has ${params.length} weights, $layers need ${Mlp.paramCount(layers)}');
      }
      return Mlp(layers, params);
    }

    return ExtendedModel(net('main', mainLayers), net('hidden', hiddenLayers),
        net('prediction', predictionLayers), net('decision', decisionLayers));
  }

  /// The weights the evolution strategy trains: the main network and the
  /// decisions. The hidden layer and the predictions are trained on their own.
  List<double> get trainable => [...main.params, ...decision.params];

  ExtendedModel withTrainable(List<double> values) {
    final n = main.params.length;
    assert(values.length == n + decision.params.length);
    return ExtendedModel(
        Mlp(mainLayers, values.sublist(0, n)), hidden, prediction, Mlp(decisionLayers, values.sublist(n)));
  }

  /// What the model says for the observation of the current network
  /// ([observation]), the empire and the rivals ([rivals] by player id).
  ModelOutput run(List<double> observation, List<double> empire, Map<String, List<double>> rivals) {
    final inner = {for (final e in rivals.entries) e.key: hidden.forward(e.value)};
    final seen = {for (final e in inner.entries) e.key: prediction.forward(e.value)};
    final summary = List<double>.filled(2 * predictions, 0);
    if (seen.isNotEmpty) {
      for (var i = 0; i < predictions; i++) {
        var sum = 0.0, top = -1.0;
        for (final p in seen.values) {
          sum += p[i];
          if (p[i] > top) top = p[i];
        }
        summary[i] = sum / seen.length;
        summary[predictions + i] = top;
      }
    }
    final out = main.forward([...observation, ...empire, ...summary]);
    final guide = out.sublist(knobOutputs + empireOutputs);
    return ModelOutput(
      out.sublist(0, knobOutputs),
      out.sublist(knobOutputs, knobOutputs + empireOutputs),
      seen,
      {
        for (final e in rivals.entries) e.key: decision.forward([...inner[e.key]!, ...e.value, ...guide]),
      },
    );
  }
}

/// What [ExtendedModel.run] gives.
class ModelOutput {
  /// The dials of `StrategyKnobs`, in its order.
  final List<double> knobs;

  /// The [ExtendedModel.empireOutputs] further dials.
  final List<double> empire;

  /// By rival: the predictions and the decisions.
  final Map<String, List<double>> predictions, decisions;

  const ModelOutput(this.knobs, this.empire, this.predictions, this.decisions);
}
