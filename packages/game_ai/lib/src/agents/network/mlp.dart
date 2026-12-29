import 'dart:math';

/// A small feedforward network: tanh in the hidden layers and tanh at the
/// output (so every output lies between -1 and +1). All weights live in one
/// flat list, which is what a trainer changes and what is saved.
class Mlp {
  /// Layer sizes, input first, output last.
  final List<int> sizes;

  /// Weights and biases, layer after layer: for each layer first the
  /// weight matrix (row = output unit), then the biases.
  final List<double> params;

  Mlp(this.sizes, List<double> params)
      : params = List<double>.from(params),
        assert(params.length == paramCount(sizes));

  /// How many numbers a network of [sizes] has.
  static int paramCount(List<int> sizes) {
    var n = 0;
    for (var i = 0; i + 1 < sizes.length; i++) {
      n += sizes[i] * sizes[i + 1] + sizes[i + 1];
    }
    return n;
  }

  /// A network with small random weights (all outputs near 0).
  factory Mlp.random(List<int> sizes, Random rng, {double scale = 0.1}) {
    final n = paramCount(sizes);
    return Mlp(sizes, [for (var i = 0; i < n; i++) (rng.nextDouble() * 2 - 1) * scale]);
  }

  int get inputSize => sizes.first;
  int get outputSize => sizes.last;

  List<double> forward(List<double> input) {
    assert(input.length == inputSize);
    var x = input;
    var offset = 0;
    for (var layer = 0; layer + 1 < sizes.length; layer++) {
      final inN = sizes[layer], outN = sizes[layer + 1];
      final y = List<double>.filled(outN, 0);
      for (var o = 0; o < outN; o++) {
        var sum = params[offset + inN * outN + o]; // bias
        final row = offset + o * inN;
        for (var i = 0; i < inN; i++) {
          sum += params[row + i] * x[i];
        }
        y[o] = _tanh(sum);
      }
      offset += inN * outN + outN;
      x = y;
    }
    return x;
  }

  static double _tanh(double v) {
    if (v > 20) return 1;
    if (v < -20) return -1;
    final e = exp(2 * v);
    return (e - 1) / (e + 1);
  }
}
