import 'dart:convert';
import 'dart:io';

import 'package:game_ai/internals.dart';

import 'check.dart' show weightsFile;

/// Builds a trained network into the game: writes
/// `../game_ai/lib/src/agents/network/hard_weights.dart`. The weights before stay in
/// `tool/saves/adaptive_gen100.json`. Run from the package directory.
///
///   `dart run tool/training/install.dart <training dir or weights file>`
void main(List<String> args) {
  final file = args.isEmpty ? null : weightsFile(args.first);
  if (file == null) {
    stderr.writeln('Kein trainiertes Netz gefunden.');
    exit(1);
  }
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final params = [for (final v in json['params'] as List) (v as num).toDouble()];
  if (params.length != hardWeights.length) {
    stderr.writeln('Dieses Netz hat ${params.length} Gewichte, das Spiel erwartet ${hardWeights.length}.');
    exit(1);
  }
  File('../game_ai/lib/src/agents/network/hard_weights.dart').writeAsStringSync('''/// The weights of the Adaptive AI, written by tool/training/install.dart from
/// generation ${json['generation']} of a training run. The weights before the
/// first such run are kept in tool/saves/adaptive_gen100.json.
const List<int> hardLayers = $hardLayers;
const List<double> hardWeights = <double>[${params.map((v) => v.toStringAsFixed(6)).join(', ')}];
''');
  stdout.writeln('Eingebaut: Generation ${json['generation']}.');
  stdout.writeln('Rückgängig machen: git checkout ../game_ai/lib/src/agents/network/hard_weights.dart');
}
