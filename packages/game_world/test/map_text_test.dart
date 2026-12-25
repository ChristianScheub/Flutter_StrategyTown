import 'dart:convert';

import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

/// A map text with [json] as its content.
String _text(Object? json, {int version = 1}) => 'STMAP$version:${base64Url.encode(utf8.encode(jsonEncode(json)))}';

final _map = MapShapes.generate(const MapRecipe(shape: MapShape.lakes, seed: 3), places: 4, name: 'Lake ~ land');

Map<String, Object?> _json() => {..._map.toJson(), 'rows': [for (var y = 0; y < _map.height; y++) '${_map.width}.']};

void main() {
  test('a map comes back as it was written', () {
    for (final shape in MapShape.values) {
      for (final size in [32, 96, 128]) {
        final map = MapShapes.generate(MapRecipe(shape: shape, seed: 7, size: size), places: 9, name: 'Ä map');
        final text = MapText.write(map);
        final read = MapText.read(text).map!;
        expect((read.id, read.name), (map.id, map.name), reason: '${shape.name} $size');
        expect(text.length, lessThan(MapText.maxLength));
        expect(text, matches(RegExp(r'^STMAP1:[A-Za-z0-9_-]+$')));
      }
    }
  });

  test('a map whose every tile differs from its neighbour still fits', () {
    final rows = [for (var y = 0; y < 128; y++) [for (var x = 0; x < 128; x++) '.~'[(x + y) % 2]].join()];
    final text = MapText.write(DrawnMap(name: 'n' * 40, rows: rows));
    expect(MapText.read(text).map!.rows, rows);
  });

  test('white space a chat put in is ignored', () {
    final text = MapText.write(_map);
    final broken = '  ${text.substring(0, 3)}\n${text.substring(3, 40)} \r\n\t${text.substring(40)}\n';
    expect(MapText.read(broken).map!.id, _map.id);
  });

  test('each kind of bad text is refused with its reason, and nothing is thrown', () {
    final good = MapText.write(_map);
    MapTextProblem? problem(String text) => MapText.read(text).problem;

    expect(problem(''), MapTextProblem.notAMap);
    expect(problem('hello'), MapTextProblem.notAMap);
    expect(problem('STMAP0:abcd'), MapTextProblem.notAMap);
    expect(problem(good.substring(0, good.length ~/ 2)), MapTextProblem.incomplete);
    expect(problem('STMAP1:'), MapTextProblem.incomplete);
    expect(problem('STMAP1:!!!!'), MapTextProblem.incomplete);
    expect(problem('STMAP2:abcd'), MapTextProblem.newer);
    expect(problem(_text({..._json(), 'v': 2})), MapTextProblem.newer);
    expect(problem('STMAP1:${'A' * MapText.maxLength}'), MapTextProblem.tooLarge);
  });

  test('content that is no map is refused', () {
    final bad = <Object?>[
      null,
      7,
      'map',
      <Object?>[],
      <String, Object?>{},
      {..._json(), 'rows': 'x'},
      {..._json(), 'rows': [1, 2]},
      {..._json(), 'w': '48'},
      {..._json(), 'w': 1 << 40},
      {..._json(), 'h': 3},
      {..._json(), 'name': 5},
      {..._json(), 'starts': [[1]]},
      {..._json(), 'starts': [['a', 'b']]},
      {..._json(), 'starts': [[1000, 1000]]},
      // Run lengths that lie: too long, zero, no tile behind them, an unknown tile, a huge number.
      for (final row in ['49.', '47.', '0.48.', '48', '48Q', '99999999999999999999.', '24.24.1.']) {..._json(), 'rows': [for (var y = 0; y < 48; y++) row]},
      {..._json(), 'rows': [for (var y = 0; y < 2000; y++) '48.']},
    ];
    expect(MapText.read(_text(_json())).map, isNotNull, reason: 'the base of the cases is a map');
    for (final json in bad) {
      final read = MapText.read(_text(json));
      expect(read.problem, MapTextProblem.notAMap, reason: '$json'.substring(0, '$json'.length.clamp(0, 120)));
    }
  });

  test('deeply nested brackets are refused, not followed', () {
    String raw(String json) => 'STMAP1:${base64Url.encode(utf8.encode(json))}';
    final deep = '[' * 20000 + ']' * 20000;
    final base = jsonEncode(_json());
    for (final json in [
      deep,
      '{"v":$deep}',
      '${base.substring(0, base.length - 1)},"zz":$deep}',
      base.replaceFirst(RegExp(r'"starts":.*\}$'), '"starts":$deep}'),
    ]) {
      expect(MapText.read(raw(json)).problem, MapTextProblem.notAMap, reason: json.substring(0, 20));
    }
    // Brackets in a name are not nesting.
    expect(MapText.read(_text({..._json(), 'name': '[[[[{{{{"\\'})).map, isNotNull);
  });

  test('invisible breaks are ignored and a minus zero is a zero', () {
    final good = MapText.write(_map);
    expect(MapText.read('\uFEFF${good.substring(0, 20)}\u200B${good.substring(20)}').map!.id, _map.id);
    final json = jsonEncode(_json()).replaceFirst(RegExp(r'"starts":.*\}$'), '"starts":[[-0,1],[5,5]]}');
    final map = MapText.read('STMAP1:${base64Url.encode(utf8.encode(json))}').map!;
    expect(jsonEncode(map.toJson()['starts']), '[[0,1],[5,5]]');
  });

  test('damaged bytes never throw', () {
    final good = MapText.write(_map);
    for (var i = 7; i < good.length; i += 7) {
      for (final c in ['A', '_', '9']) {
        MapText.read(good.substring(0, i) + c + good.substring(i + 1));
      }
      MapText.read(good.substring(0, i));
    }
  });
}
