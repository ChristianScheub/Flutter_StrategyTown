import 'dart:convert';

import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

/// 40 x 32 of grass with the row [first] on top.
List<String> _rows({String first = ''}) => [first.padRight(40, '.'), for (var y = 1; y < 32; y++) '.' * 40];

DrawnMap _map({String name = 'Test', String first = '.~^Ifswh', List<DrawnStart> starts = const [(-5, 0), (5, 3)]}) =>
    DrawnMap(name: name, rows: _rows(first: first), starts: starts);

void main() {
  test('is centred on the origin and says what lies where', () {
    final map = _map();
    expect(map.frame, const WorldFrame(originX: -20, originY: -16, width: 40, height: 32));
    expect([for (var x = 0; x < 8; x++) map.groundAt(-20 + x, -16)], [
      GroundKind.grass,
      GroundKind.water,
      GroundKind.mountain,
      GroundKind.iron,
      GroundKind.forest,
      GroundKind.stone,
      GroundKind.food,
      GroundKind.fish,
    ]);
    expect(map.groundAt(20, 0), GroundKind.water, reason: 'outside the frame');
  });

  test('its world has sea for water, fish and everything outside', () {
    final world = DrawnWorld(_map());
    expect(world.kindAt(-19, -16), WorldKind.sea);
    expect(world.kindAt(-13, -16), WorldKind.sea, reason: 'fish swim in water');
    expect(world.kindAt(-18, -16), WorldKind.land);
    expect(world.kindAt(0, 100), WorldKind.sea);
    expect(world.groundAt(-13, -16), GroundKind.fish);
    expect(world.groundAt(0, 100), GroundKind.water);
    expect(world.frame, world.map.frame);
  });

  test('comes back from its JSON as it was', () {
    final map = _map(name: 'Two valleys');
    final back = DrawnMap.fromJson(jsonDecode(jsonEncode(map.toJson())));
    expect(back.name, 'Two valleys');
    expect(back.rows, map.rows);
    expect(back.starts, map.starts);
    expect(back.id, map.id);
  });

  test('the id hangs on ground and starts, not on the name, and is the same everywhere', () {
    expect(_map(name: 'Other').id, _map().id);
    expect(_map(first: '~').id, isNot(_map().id));
    expect(_map(starts: const [(5, 3), (-5, 0)]).id, isNot(_map().id), reason: 'the order says who starts where');
    // Pinned: VM and web must give the same.
    expect(_map().id, matches(RegExp(r'^drawn:[0-9a-f]{16}$')));
    expect(_map().id, 'drawn:1357e51ea9899df8');
  });

  test('refuses what is not a map', () {
    final good = _map().toJson();
    Object? broken(String key, Object? value) => {...good, key: value};
    for (final json in [
      null,
      broken('v', 2),
      broken('name', 3),
      broken('w', 41),
      broken('rows', _rows(first: 'x')),
      broken('rows', ['.' * 40]),
      broken('rows', [..._rows().take(31), '.' * 39]),
      broken('rows', [for (var y = 0; y < 32; y++) '.' * 129]),
      broken('starts', [
        [1]
      ]),
      broken('starts', [
        [1, 1],
        [1, 1]
      ]),
      broken('starts', [
        [20, 0]
      ]),
      broken('starts', [
        for (var x = 0; x < 10; x++) [x, 0]
      ]),
    ]) {
      expect(() => DrawnMap.fromJson(json), throwsA(isA<MapFormatError>()), reason: '$json');
    }
  });
}
