import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/unit_places.dart';
import 'package:test/test.dart';

void main() {
  test('finds what GameState.unitById finds as units die, move, come and go out of sight', () {
    var units = <Unit>[
      for (var i = 0; i < 60; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, Position(x: i, y: 0), ownerID: 'a'),
    ];
    final ids = [for (final u in units) u.id, 'nobody'];
    void check() {
      for (final id in ids) {
        expect(UnitPlaces.find(units, id), same(GameState.unitById(units, id)), reason: id);
      }
    }

    check();
    units = [...units]..removeAt(3);
    check();
    final gone = units.sublist(10, 25);
    units = [...units]..removeRange(10, 25);
    check();
    units = [...gone, ...units];
    check();
    units = units.reversed.toList();
    check();
    units = [];
    check();
  });

  test('finds a unit far from its last place, and one asked for by an equal id that is another string', () {
    var units = <Unit>[
      for (var i = 0; i < 1500; i++)
        UnitFactory.createUnit(UnitType.soldierTroop, Position(x: i, y: 0), ownerID: 'a'),
    ];
    final last = units.last;
    expect(UnitPlaces.find(units, last.id), same(last));
    units = units.sublist(700); // further down than the first look goes
    expect(UnitPlaces.find(units, last.id), same(last));
    units = [...units.reversed]; // and far up
    expect(UnitPlaces.find(units, last.id), same(last));
    expect(UnitPlaces.find(units, String.fromCharCodes(last.id.codeUnits)), same(last));
  });
}
