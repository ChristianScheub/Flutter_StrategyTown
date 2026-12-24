import 'package:flutter_city_frontend/services/recording/recording_save.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cuts a recording at its start lines, with or without empty lines', () {
    const a = '{"e":"start"}\n{"e":"cmd"}\n', b = '{"e":"start","n":2}\n';
    expect(RecordingSave.splitParts('$a$b$b'), [a, b, b]);
    expect(RecordingSave.splitParts('\n$a\n\n$b'), [a, b]);
    expect(RecordingSave.splitParts(a), [a]);
    expect(RecordingSave.splitParts('{"e":"cmd"}\n$a'), ['{"e":"cmd"}\n', a]);
    expect(RecordingSave.splitParts('{"e":"cmd"}'), ['{"e":"cmd"}\n']);
    expect(RecordingSave.splitParts(''), isEmpty);
  });
}
