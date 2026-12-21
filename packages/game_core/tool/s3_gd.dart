import 'dart:convert';
import 'dart:io';
import 'neural_golden.dart';

void diff(Object? a, Object? b, String path, List<String> out) {
  if (a is Map && b is Map) {
    for (final k in a.keys) {
      diff(a[k], b[k], '$path/$k', out);
    }
  } else if (a is List && b is List) {
    for (var i = 0; i < a.length; i++) {
      diff(a[i], b[i], '$path[$i]', out);
    }
  } else if (a != b) {
    out.add('$path: $a -> $b');
  }
}

void main() {
  final stored = jsonDecode(File('test/fixtures/neural_golden.json').readAsStringSync());
  final now = jsonDecode(jsonEncode(neuralGolden()));
  final out = <String>[];
  diff(stored, now, '', out);
  print('${out.length} differences');
  for (final d in out) {
    print(d);
  }
}
